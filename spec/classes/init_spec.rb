# frozen_string_literal: true

require 'spec_helper'
require 'puppet/provider/firewalld'

describe 'firewalld' do
  include RSpec::Mocks::ExampleMethods

  before do
    allow_any_instance_of(Puppet::Provider::Firewalld).to receive(:running).and_return(true)
  end

  let(:facts) do
    {
      firewalld_version: '0.5.0',
    }
  end

  # it { pp catalogue.resources }

  context 'with defaults for all parameters' do
    context 'supported operating systems' do
      on_supported_os.each do |os, facts|
        context "on #{os}" do
          let(:facts) { facts.merge({ firewalld_version: '0.5.0' }) }

          it { is_expected.to contain_class('firewalld') }

          it {
            is_expected.to contain_package('firewalld')
              .with_ensure('installed')
          }

          it {
            is_expected.to contain_service('firewalld')
              .with_ensure('running')
              .with_enable(true)
          }

          it { is_expected.not_to contain_augeas('firewalld::firewallbackend') }
        end
      end
    end
  end

  context 'with private package, service and config classes' do
    # firewalld::package, firewalld::service and firewalld::config are all
    # always included, giving stable Class[Firewalld::Package] /
    # Class[Firewalld::Service] / Class[Firewalld::Config] dependencies under
    # every code path.
    context 'with defaults for all parameters' do
      it { is_expected.to contain_class('firewalld::package') }

      it { is_expected.to contain_class('firewalld::service') }

      it { is_expected.to contain_class('firewalld::config') }

      it {
        is_expected.to contain_service('firewalld')
          .with_ensure('running')
          .with_enable(true)
          .with_require('Class[Firewalld::Package]')
      }

      it { is_expected.to contain_package('firewalld').with_ensure('installed') }
    end

    context 'when manage_package is false' do
      let(:params) do
        {
          manage_package: false,
        }
      end

      # the package-management class is still present; only the package
      # resource itself is suppressed
      it { is_expected.to contain_class('firewalld::package') }

      it { is_expected.not_to contain_package('firewalld') }

      it {
        is_expected.to contain_service('firewalld')
          .with_require('Class[Firewalld::Package]')
      }
    end

    context 'when manage_service is false' do
      let(:params) do
        {
          manage_service: false,
        }
      end

      # the service-management class is still present; only the service
      # resource itself is suppressed
      it { is_expected.to contain_class('firewalld::service') }

      it { is_expected.not_to contain_service('firewalld') }

      # the package is unaffected and still present
      it { is_expected.to contain_package('firewalld') }
    end

    context 'when both package and service are unmanaged' do
      let(:params) do
        {
          manage_package: false,
          manage_service: false,
        }
      end

      it { is_expected.to contain_class('firewalld::package') }

      it { is_expected.to contain_class('firewalld::service') }

      it { is_expected.not_to contain_package('firewalld') }

      it { is_expected.not_to contain_service('firewalld') }
    end

    context 'when manage_package is false but other resources are managed' do
      let(:params) do
        {
          manage_package: false,
          services:
            {
              'mysql' =>
                {
                  'ensure' => 'present',
                  'zone'   => 'public',
                },
            },
          ports:
            {
              'my_port' =>
                {
                  'ensure'   => 'present',
                  'port'     => '9999',
                  'protocol' => 'tcp',
                  'zone'     => 'public',
                },
            },
        }
      end

      it { is_expected.to contain_class('firewalld::package') }

      it { is_expected.not_to contain_package('firewalld') }

      it { is_expected.to contain_service('firewalld') }

      # the firewalld types still build even with no Package resource
      it { is_expected.to contain_firewalld_service('mysql') }

      it {
        is_expected.to contain_firewalld_port('my_port')
          .with_ensure('present')
          .with_port('9999')
          .with_protocol('tcp')
          .with_zone('public')
      }
    end
  end

  context 'when defining a default zone' do
    let(:params) do
      {
        default_zone: 'restricted',
      }
    end

    it do
      is_expected.to contain_exec('firewalld::set_default_zone').that_requires('Service[firewalld]')
      is_expected.to contain_exec('firewalld::set_default_zone_active').with(
        provider: 'shell',
        command: 'firewall-cmd --set-default-zone restricted',
        unless: 'command -v firewall-cmd >/dev/null && [ $(firewall-cmd --get-default-zone) = restricted ]',
        onlyif: ['command -v firewall-cmd >/dev/null', 'firewall-cmd --state'],
      ).that_requires('Service[firewalld]')
      is_expected.to contain_exec('firewalld::set_default_zone_offline').with(
        provider: 'shell',
        command: 'firewall-offline-cmd --set-default-zone restricted',
        onlyif: ['command -v firewall-offline-cmd >/dev/null'],
        unless: ['command -v firewall-offline-cmd >/dev/null && [ $(firewall-offline-cmd --get-default-zone) = restricted ]', 'command -v firewall-cmd >/dev/null && firewall-cmd --state'],
      )
    end
  end

  context 'with purge options' do
    let(:params) do
      {
        purge_direct_rules: true,
        purge_direct_chains: true,
        purge_direct_passthroughs: true,
        purge_unknown_ipsets: true,
        purge_policies: true,
      }
    end

    it do
      is_expected.to contain_firewalld_direct_purge('rule')
    end

    it do
      is_expected.to contain_firewalld_direct_purge('passthrough')
    end

    it do
      is_expected.to contain_firewalld_direct_purge('chain')
    end

    it do
      is_expected.to contain_resources('firewalld_ipset')
        .with_purge(true)
    end

    it do
      is_expected.to contain_resources('firewalld_policy')
        .with_purge(true)
    end
  end

  context 'with parameter ports' do
    let(:params) do
      {
        ports:
          {
            'my_port' =>
              {
                'ensure'   => 'present',
                'port'     => '9999',
                'zone'     => 'public',
                'protocol' => 'tcp',
              },

          },
      }
    end

    it do
      is_expected.to contain_firewalld_port('my_port')
        .with_ensure('present')
        .with_port('9999')
        .with_protocol('tcp')
        .with_zone('public')
        .that_notifies('Class[firewalld::reload]')
        .that_requires('Service[firewalld]')
    end
  end

  context 'with parameter zones' do
    let(:params) do
      {
        zones:
        {
          'restricted' =>
                      {
                        'ensure' => 'present',
                        'target' => '%%REJECT%%',
                      },
        },
      }
    end

    it do
      is_expected.to contain_firewalld_zone('restricted')
        .with_ensure('present')
        .with_target('%%REJECT%%')
        .that_notifies('Class[firewalld::reload]')
        .that_requires('Service[firewalld]')
    end
  end

  context 'when a firewalld_zone is declared in another scope' do
    # A profile class (separate scope) declares its own zone; firewalld is the
    # subject and is pulled in by the zone's implicit requirement.
    let(:pre_condition) do
      <<-PUPPET
      class profile {
        firewalld_zone { 'profile_zone':
          ensure => present,
          target => '%%REJECT%%',
        }
      }
      include profile
      PUPPET
    end

    # Regression: the reload relationship must reach types declared outside
    # this class's scope. A <||> collector is catalog-wide; a per-type resource
    # default (Firewalld_zone { notify => ... }) is scope-local and would miss
    # these, so the collector is what guarantees the reload fires.
    it {
      is_expected.to contain_firewalld_zone('profile_zone')
        .that_notifies('Class[firewalld::reload]')
    }
  end

  context 'with parameter policies' do
    let(:params) do
      {
        policies:
        {
          'public_restr' =>
                      {
                        'ensure'        => 'present',
                        'description'   => 'Public to restricted',
                        'ingress_zones' => ['public'],
                        'egress_zones'  => ['restricted'],
                      },
        },
      }
    end

    it do
      is_expected.to contain_firewalld_policy('public_restr')
        .with_ensure('present')
        .that_notifies('Class[firewalld::reload]')
        .that_requires('Service[firewalld]')
    end
  end

  context 'with parameter services' do
    let(:params) do
      {
        services:
        {
          'mysql' =>
            {
              'ensure' => 'present',
              'zone'   => 'public',
            },
        },
      }
    end

    it do
      is_expected.to contain_firewalld_service('mysql')
        .with_ensure('present')
        .with_zone('public')
        .that_notifies('Class[firewalld::reload]')
        .that_requires('Service[firewalld]')
    end
  end

  context 'with parameter rich_rules' do
    let(:params) do
      {
        rich_rules:
        {
          'Accept SSH from Gondor' =>
            {
              'ensure' => 'present',
              'zone' => 'restricted',
              'source' => '192.162.1.0/22',
              'service' => 'ssh',
              'action' => 'accept',
            },
        },
      }
    end

    it do
      is_expected.to contain_firewalld_rich_rule('Accept SSH from Gondor')
        .with_ensure('present')
        .with_zone('restricted')
        .that_notifies('Class[firewalld::reload]')
        .that_requires('Service[firewalld]')
    end
  end

  context 'with parameter custom_service' do
    let(:params) do
      {
        'custom_services' =>
        {
          'MyService' =>
            {
              'ensure' => 'present',
              'short' => 'MyService',
              'description' => 'My Custom service',
              'ports' => [
                { 'port' => '1234', 'protocol' => 'tcp' },
                { 'port' => '1234', 'protocol' => 'udp' },
              ],
            },
        },
      }
    end

    it do
      is_expected.not_to contain_file('/etc/firewalld/services/MyService.xml')

      is_expected.to contain_firewalld_custom_service('MyService')
        .with_ensure('present')
        .with_short('MyService')
        .with_ports([{ 'port' => '1234', 'protocol' => 'tcp' }, { 'port' => '1234', 'protocol' => 'udp' }])
    end

    context 'with an invalid filename' do
      let(:params) do
        {
          'custom_services' =>
          {
            'MyService' =>
              {
                'ensure' => 'present',
                'short' => 'My Service',
                'description' => 'My Custom service',
                'ports' => [
                  { 'port' => '1234', 'protocol' => 'tcp' },
                  { 'port' => '1234', 'protocol' => 'udp' },
                ],
              },
          },
        }
      end

      it do
        is_expected.not_to contain_file('/etc/firewalld/services/My Service.xml')

        is_expected.to contain_firewalld_custom_service('MyService')
          .with_short('My Service')
          .with_ensure('present')
          .with_ports([{ 'port' => '1234', 'protocol' => 'tcp' }, { 'port' => '1234', 'protocol' => 'udp' }])
      end
    end
  end

  context 'with default_zone' do
    let(:params) do
      {
        default_zone: 'public',
      }
    end

    it do
      is_expected.to contain_exec('firewalld::set_default_zone').that_requires('Service[firewalld]')
      is_expected.to contain_exec('firewalld::set_default_zone_active').with(
        provider: 'shell',
        command: 'firewall-cmd --set-default-zone public',
        unless: 'command -v firewall-cmd >/dev/null && [ $(firewall-cmd --get-default-zone) = public ]',
        onlyif: ['command -v firewall-cmd >/dev/null', 'firewall-cmd --state'],
      ).that_requires('Service[firewalld]')
      is_expected.to contain_exec('firewalld::set_default_zone_offline').with(
        provider: 'shell',
        command: 'firewall-offline-cmd --set-default-zone public',
        onlyif: ['command -v firewall-offline-cmd >/dev/null'],
        unless: ['command -v firewall-offline-cmd >/dev/null && [ $(firewall-offline-cmd --get-default-zone) = public ]', 'command -v firewall-cmd >/dev/null && firewall-cmd --state'],
      )
    end
  end

  %w[unicast broadcast multicast all off].each do |cond|
    context "with log_denied set to #{cond}" do
      let(:params) do
        {
          log_denied: cond,
        }
      end

      it do
        is_expected.to contain_exec('firewalld::set_log_denied').that_requires('Service[firewalld]')
        is_expected.to contain_exec('firewalld::set_log_denied_active').with(
          provider: 'shell',
          command: "firewall-cmd --set-log-denied #{cond}",
          unless: "command -v firewall-cmd >/dev/null && [ $(firewall-cmd --get-log-denied) = #{cond} ]",
          onlyif: ['command -v firewall-cmd >/dev/null', 'firewall-cmd --state'],
        ).that_requires('Service[firewalld]')
        is_expected.to contain_exec('firewalld::set_log_denied_offline').with(
          provider: 'shell',
          command: "firewall-offline-cmd --set-log-denied #{cond}",
          onlyif: ['command -v firewall-offline-cmd >/dev/null'],
          unless: ["command -v firewall-offline-cmd >/dev/null && [ $(firewall-offline-cmd --get-log-denied) = #{cond} ]", 'command -v firewall-cmd >/dev/null && firewall-cmd --state'],
        )
      end
    end
  end

  context 'with parameter cleanup_on_exit' do
    let(:params) do
      {
        cleanup_on_exit: 'yes',
      }
    end

    it do
      is_expected.to contain_augeas('firewalld::cleanup_on_exit').with(
        changes: ['set CleanupOnExit "yes"'],
      )
    end
  end

  context 'with parameter zone_drifting' do
    let(:params) do
      {
        zone_drifting: 'yes',
      }
    end

    it do
      is_expected.to contain_augeas('firewalld::zone_drifting').with(
        changes: ['set AllowZoneDrifting "yes"'],
      )
    end
  end

  context 'with parameter minimal_mark' do
    let(:params) do
      {
        minimal_mark: 10,
      }
    end

    it do
      is_expected.to contain_augeas('firewalld::minimal_mark').with(
        changes: ['set MinimalMark "10"'],
      )
    end
  end

  context 'with parameter lockdown' do
    let(:params) do
      {
        lockdown: 'yes',
      }
    end

    it do
      is_expected.to contain_augeas('firewalld::lockdown').with(
        changes: ['set Lockdown "yes"'],
      )
    end
  end

  context 'with parameter individual_calls' do
    let(:params) do
      {
        individual_calls: 'yes',
      }
    end

    it do
      is_expected.to contain_augeas('firewalld::individual_calls').with(
        changes: ['set IndividualCalls "yes"'],
      )
    end
  end

  context 'with parameter firewall_backend' do
    context 'with firewalld version' do
      let(:params) do
        {
          firewall_backend: 'nftables',
        }
      end

      ['0.6.0', '1.0.0'].each do |version|
        let(:facts) do
          {
            firewalld_version: version,
          }
        end

        context version do
          it do
            is_expected.to contain_augeas('firewalld::firewall_backend').with(
              changes: ['set FirewallBackend "nftables"'],
            )
          end
        end
      end

      context '0.5.0' do
        let(:facts) do
          {
            firewalld_version: '0.5.0',
          }
        end

        it do
          is_expected.not_to contain_augeas('firewalld::firewall_backend')
        end
      end
    end
  end

  context 'with parameter ipv6_rpfilter' do
    let(:params) do
      {
        ipv6_rpfilter: 'yes',
      }
    end

    it do
      is_expected.to contain_augeas('firewalld::ipv6_rpfilter').with(
        changes: ['set IPv6_rpfilter "yes"'],
      )
    end
  end
end
