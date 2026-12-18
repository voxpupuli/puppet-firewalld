# frozen_string_literal: true

require 'spec_helper'
require 'puppet/provider/firewalld'

describe 'firewalld::config' do
  # The config class notifies Class['firewalld::reload'] and requires or
  # notifies Class['firewalld::service'], so declare the supporting classes with
  # explicit params (an empty body would read the scope-inherited defaults
  # and fail in isolation). assert_private is stubbed like in the reload
  # specs because the reload class is included from the main scope here.
  let(:pre_condition) do
    <<-PUPPET
      function assert_private() {}
      class firewalld {
        $default_zone = undef
        $log_denied = undef
        $cleanup_on_exit = undef
        $zone_drifting = undef
        $minimal_mark = undef
        $lockdown = undef
        $individual_calls = undef
        $ipv6_rpfilter = undef
        $firewall_backend = undef
      }
      include firewalld
      class { 'firewalld::package': manage_package => false, package_ensure => 'installed', package => 'firewalld', install_gui => false, config_package => 'firewall-config' }
      class { 'firewalld::service': manage_service => true, service_ensure => 'running', service_enable => true }
      include firewalld::reload
    PUPPET
  end

  let(:facts) do
    {
      firewalld_version: '0.5.0',
    }
  end

  # The config class inherits its defaults from the firewalld parent scope.
  # Stub that scope with the same undef defaults as init.pp so the class is
  # tested in isolation. Contexts below override individual settings through
  # super().merge.
  let(:params) { {} }

  context 'with no settings given' do
    it { is_expected.to contain_class('firewalld::config') }

    it { is_expected.not_to contain_exec('firewalld::set_default_zone') }

    it { is_expected.not_to contain_exec('firewalld::set_log_denied') }

    it { is_expected.not_to contain_augeas('firewalld::cleanup_on_exit') }

    it { is_expected.not_to contain_augeas('firewalld::zone_drifting') }

    it { is_expected.not_to contain_augeas('firewalld::minimal_mark') }

    it { is_expected.not_to contain_augeas('firewalld::lockdown') }

    it { is_expected.not_to contain_augeas('firewalld::individual_calls') }

    it { is_expected.not_to contain_augeas('firewalld::ipv6_rpfilter') }

    it { is_expected.not_to contain_augeas('firewalld::firewall_backend') }
  end

  context 'with default_zone set' do
    let(:params) { super().merge(default_zone: 'restricted') }

    it {
      is_expected.to contain_exec('firewalld::set_default_zone')
        .with(path: '/usr/bin:/bin')
        .that_requires(['Exec[firewalld::set_default_zone_active]', 'Exec[firewalld::set_default_zone_offline]'])
    }

    it {
      is_expected.to contain_exec('firewalld::set_default_zone_active')
        .with(path: '/usr/bin:/bin')
        .that_requires('Class[firewalld::service]')
    }

    it {
      is_expected.to contain_exec('firewalld::set_default_zone_offline')
        .with(path: '/usr/bin:/bin')
        .that_requires('Class[firewalld::service]')
    }
  end

  context 'with log_denied set' do
    let(:params) { super().merge(log_denied: 'unicast') }

    it {
      is_expected.to contain_exec('firewalld::set_log_denied')
        .with(path: '/usr/bin:/bin')
        .that_requires(['Exec[firewalld::set_log_denied_active]', 'Exec[firewalld::set_log_denied_offline]'])
    }

    it {
      is_expected.to contain_exec('firewalld::set_log_denied_active')
        .with(path: '/usr/bin:/bin')
        .that_requires('Class[firewalld::service]')
    }

    it {
      is_expected.to contain_exec('firewalld::set_log_denied_offline')
        .with(path: '/usr/bin:/bin')
        .that_requires('Class[firewalld::service]')
    }
  end

  context 'with augeas settings given' do
    let(:params) do
      super().merge(
        cleanup_on_exit: 'yes',
        zone_drifting: 'no',
        minimal_mark: 10,
        lockdown: 'yes',
        individual_calls: 'yes',
        ipv6_rpfilter: 'yes',
      )
    end

    # The class-level Augeas defaults are what bind the resources to
    # firewalld.conf and to the reload/service refresh targets.
    it {
      is_expected.to contain_augeas('firewalld::cleanup_on_exit')
        .with_lens('Shellvars.lns')
        .with_incl('/etc/firewalld/firewalld.conf')
        .with_changes(['set CleanupOnExit "yes"'])
        .that_notifies(['Class[firewalld::reload]', 'Class[firewalld::service]'])
    }

    it { is_expected.to contain_augeas('firewalld::zone_drifting').with_changes(['set AllowZoneDrifting "no"']) }

    it { is_expected.to contain_augeas('firewalld::minimal_mark').with_changes(['set MinimalMark "10"']) }

    it { is_expected.to contain_augeas('firewalld::lockdown').with_changes(['set Lockdown "yes"']) }

    it { is_expected.to contain_augeas('firewalld::individual_calls').with_changes(['set IndividualCalls "yes"']) }

    it { is_expected.to contain_augeas('firewalld::ipv6_rpfilter').with_changes(['set IPv6_rpfilter "yes"']) }
  end

  context 'with firewall_backend set' do
    let(:params) { super().merge(firewall_backend: 'nftables') }

    context 'on firewalld 0.6.0 or newer' do
      ['0.6.0', '1.0.0'].each do |version|
        context version do
          let(:facts) { { firewalld_version: version } }

          it {
            is_expected.to contain_augeas('firewalld::firewall_backend')
              .with_changes(['set FirewallBackend "nftables"'])
          }
        end
      end
    end

    context 'on firewalld 0.5.0' do
      it { is_expected.not_to contain_augeas('firewalld::firewall_backend') }
    end
  end
end
