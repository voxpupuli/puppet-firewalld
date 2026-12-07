# frozen_string_literal: true

require 'spec_helper'
require 'rspec/mocks'
RSpec.configure { |c| c.mock_with :rspec }

describe Puppet::Type.type(:firewalld_policy) do
  describe 'type' do
    context 'with no params' do
      describe 'when validating attributes' do
        %i[name policy description short].each do |param|
          it "has a #{param} parameter" do
            expect(described_class.attrtype(param)).to eq(:param)
          end
        end

        %i[target ingress_zones egress_zones
           priority masquerade icmp_blocks
           purge_rich_rules purge_services purge_ports].each do |prop|
          it "has a #{prop} property" do
            expect(described_class.attrtype(prop)).to eq(:property)
          end
        end
      end
    end

    context 'validation' do
      it 'rejects empty ingress_zones' do
        expect do
          described_class.new(name: 'empty iz',
                              ingress_zones: [],
                              egress_zones: ['restricted'])
        end.to raise_error(
          %r{parameter ingress_zones must contain at least one zone},
        )
      end

      it 'rejects empty egress_zones' do
        expect do
          described_class.new(name: 'empty ez',
                              ingress_zones: ['public'],
                              egress_zones: [])
        end.to raise_error(
          %r{parameter egress_zones must contain at least one zone},
        )
      end

      it 'rejects unset ingress_zones when ensure is not absent' do
        expect do
          described_class.new(name: 'unset iz',
                              egress_zones: ['restricted'])
        end.to raise_error(
          %r{parameter ingress_zones must be an array of strings},
        )
      end

      it 'rejects unset egress_zones when ensure is not absent' do
        expect do
          described_class.new(name: 'unset ez',
                              ingress_zones: ['public'])
        end.to raise_error(
          %r{parameter egress_zones must be an array of strings},
        )
      end

      it 'does not complain about unset iz/ez when ensure is absent' do
        nozones = described_class.new(name: 'unset iz/ez',
                                      ensure: :absent)
        expect(nozones[:ingress_zones]).to eq([])
        expect(nozones[:egress_zones]).to eq([])
      end

      it 'rejects bad ingress_zones combinations' do
        expect do
          %w[ANY HOST].each do |symbolic_zone|
            described_class.new(name: 'bad ingress_zones',
                                ingress_zones: [symbolic_zone, 'public'],
                                egress_zones: ['restricted'])
          end
        end.to raise_error(%r{parameter ingress_zones must contain a single symbolic zone or one or more regular zones})
      end

      it 'rejects bad egress_zones combinations' do
        expect do
          %w[ANY HOST].each do |symbolic_zone|
            described_class.new(name: 'bad egress_zones',
                                ingress_zones: ['public'],
                                egress_zones: [symbolic_zone, 'restricted'])
          end
        end.to raise_error(%r{parameter egress_zones must contain a single symbolic zone or one or more regular zones})
      end

      it 'accepts lone symbolic ingress_zones' do
        %w[ANY HOST].each do |symbolic_zone|
          izresource = described_class.new(name: 'symbolic iz',
                                           ingress_zones: [symbolic_zone],
                                           egress_zones: ['restricted'])
          expect(izresource[:ingress_zones]).to eq([symbolic_zone])
        end
      end

      it 'accepts lone symbolic egress_zones' do
        %w[ANY HOST].each do |symbolic_zone|
          izresource = described_class.new(name: 'symbolic iz',
                                           ingress_zones: ['public'],
                                           egress_zones: [symbolic_zone])
          expect(izresource[:egress_zones]).to eq([symbolic_zone])
        end
      end

      it 'munges priority to string' do
        [-17, -1, 1, 17].each do |prio|
          presource = described_class.new(name: 'prio as numeric',
                                          ingress_zones: ['public'],
                                          egress_zones: ['restricted'],
                                          priority: prio)
          expect(presource[:priority]).to eq(prio.to_s)
        end
      end
    end
  end

  ## Provider tests for the firewalld_policy type
  #
  describe 'provider' do
    context 'with standard parameters' do
      let(:resource) do
        described_class.new(
          name: 'public2restricted',
          target: '%%REJECT%%',
          ingress_zones: ['public'],
          egress_zones: ['restricted'],
          icmp_blocks: %w[redirect router-advertisment],
        )
      end
      let(:provider) do
        resource.provider
      end

      before do
        allow(provider).to receive(:state).and_return(true)
      end

      it 'checks if it exists' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--get-policies'], nil).and_return('public2restricted other')
        expect(provider).to be_exists
      end

      it 'checks if it doesnt exist' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--get-policies'], nil).and_return('wrong other')
        expect(provider).not_to be_exists
      end

      it 'evalulates target' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--get-target']).and_return('%%REJECT%%')
        expect(provider.target).to eq('%%REJECT%%')
      end

      it 'evalulates target correctly when not surrounded with %%' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--get-target']).and_return('REJECT')
        expect(provider.target).to eq('%%REJECT%%')
      end

      it 'adds policy when created' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--new-policy', 'public2restricted'], nil)
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--set-target', '%%REJECT%%'])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--set-priority', '-1'])

        expect(provider).to receive(:icmp_blocks=).with(%w[redirect router-advertisment])

        expect(provider).to receive(:ingress_zones).and_return([])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--add-ingress-zone', 'public'])

        expect(provider).to receive(:egress_zones).and_return([])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--add-egress-zone', 'restricted'])
        provider.create
      end

      it 'deletes policy when destroyed' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--delete-policy', 'public2restricted'], nil)
        provider.destroy
      end

      it 'sets target' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--set-target', '%%REJECT%%'])
        provider.target = '%%REJECT%%'
      end

      it 'gets ingress zones' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--list-ingress-zones']).and_return('public')
        expect(provider.ingress_zones).to eq(['public'])
      end

      it 'gets egress zones' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--list-egress-zones']).and_return('restricted')
        expect(provider.egress_zones).to eq(['restricted'])
      end

      it 'gets icmp_blocks' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--list-icmp-blocks']).and_return('val')
        expect(provider.icmp_blocks).to eq(['val'])
      end

      it 'lists icmp types' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--get-icmptypes'], nil).and_return('echo-reply echo-request')
        expect(provider.get_icmp_types).to eq(%w[echo-reply echo-request])
      end
    end

    context 'when specifiying masquerade' do
      let(:resource) do
        described_class.new(
          name: 'public2restricted',
          ensure: :present,
          masquerade: true,
          ingress_zones: ['public'],
          egress_zones: ['restricted'],
        )
      end
      let(:provider) do
        resource.provider
      end

      before do
        allow(provider).to receive(:state).and_return(true)
      end

      it 'sets masquerading' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--add-masquerade'])
        provider.masquerade = :true
      end

      it 'disables masquerading' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--remove-masquerade'])
        provider.masquerade = :false
      end

      it 'gets masquerading state as false when not set' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--query-masquerade'], 'public2restricted', true, false).and_return("no\n")
        expect(provider.masquerade).to eq(:false)
      end

      it 'gets masquerading state as true when set' do
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--query-masquerade'], 'public2restricted', true, false).and_return("yes\n")
        expect(provider.masquerade).to eq(:true)
      end
    end
  end

  context 'autorequires' do
    # rubocop:disable RSpec/InstanceVariable
    before do
      firewalld_service = Puppet::Type.type(:service).new(name: 'firewalld')
      @catalog = Puppet::Resource::Catalog.new
      @catalog.add_resource(firewalld_service)
    end

    it 'autorequires the firewalld service' do
      resource = described_class.new(
        name: 'public2restricted',
        ingress_zones: ['public'],
        egress_zones: ['restricted'],
      )
      @catalog.add_resource(resource)

      expect(resource.autorequire.map { |rp| rp.source.to_s }).to include('Service[firewalld]')
    end
    # rubocop:enable RSpec/InstanceVariable
  end

  context 'purging unmanaged rules, services and ports' do
    let(:managed_rule) { 'rule priority="111" family="ipv4" source ipset="fnal_4" port port="22" protocol="tcp" accept' }
    let(:unmanaged_rule) { 'rule family="ipv4" source address="10.9.9.9/32" accept' }
    let(:purged) { [] }
    let(:catalog) { Puppet::Resource::Catalog.new }
    let(:policy) do
      described_class.new(name: 'anytorestricted', ingress_zones: ['ANY'], egress_zones: ['restricted'],
                          purge_rich_rules: true, purge_services: true, purge_ports: true)
    end

    before do
      allow(Puppet::Provider::Firewalld).to receive(:available?).and_return(true)
      catalog.add_resource(policy)
      allow(policy.provider).to receive_messages(exists?: true, get_rules: [managed_rule, unmanaged_rule], get_services: [], get_ports: [])
      allow(policy).to receive(:purge_resource) { |res| purged << res.name }
    end

    it 'does not purge a managed rule bound to the policy' do
      catalog.add_resource(Puppet::Type.type(:firewalld_rich_rule).new(
                             name: 'ssh_fnal_4', policy: 'anytorestricted', priority: '111', source: { 'ipset' => 'fnal_4' },
                             port: { 'port' => '22', 'protocol' => 'tcp' }, action: 'accept'
                           ))
      policy.generate
      expect(purged).to eq([unmanaged_rule])
    end

    it 'purges every rule when no rich rule is managed' do
      policy.generate
      expect(purged).to contain_exactly(managed_rule, unmanaged_rule)
    end

    it 'does not protect a rule managed against a zone of the same name' do
      catalog.add_resource(Puppet::Type.type(:firewalld_rich_rule).new(
                             name: 'zone_rule', zone: 'anytorestricted', priority: '111', source: { 'ipset' => 'fnal_4' },
                             port: { 'port' => '22', 'protocol' => 'tcp' }, action: 'accept'
                           ))
      policy.generate
      expect(purged).to contain_exactly(managed_rule, unmanaged_rule)
    end

    it 'marks purge_rich_rules purgable only when a rule is purged' do
      policy.generate
      expect(policy.rich_rules_purgable).to be true
    end

    it 'does not mark purge_rich_rules purgable when there is nothing to purge' do
      allow(policy.provider).to receive(:get_rules).and_return([])
      policy.generate
      expect(policy.rich_rules_purgable).to be_nil
    end

    it 'purges nothing when the policy does not exist yet' do
      allow(policy.provider).to receive(:exists?).and_return(false)
      policy.generate
      expect(purged).to eq([])
    end

    it 'purges exactly the unmanaged services and keeps the managed one' do
      allow(policy.provider).to receive(:get_services).and_return(%w[ssh cockpit])
      catalog.add_resource(Puppet::Type.type(:firewalld_service).new(name: 'anytorestricted-ssh', service: 'ssh', policy: 'anytorestricted'))
      policy.generate
      expect(purged.grep(%r{\Aanytorestricted-})).to eq(['anytorestricted-cockpit'])
      expect(purged).to include('anytorestricted-cockpit')
      expect(purged).not_to include('anytorestricted-ssh')
      expect(policy.services_purgable).to be true
    end

    it 'does not flag services purgable when all services are managed' do
      allow(policy.provider).to receive(:get_services).and_return(['ssh'])
      catalog.add_resource(Puppet::Type.type(:firewalld_service).new(name: 'anytorestricted-ssh', service: 'ssh', policy: 'anytorestricted'))
      policy.generate
      expect(policy.services_purgable).to be_nil
    end

    it 'purges unmanaged ports and flags ports purgable' do
      allow(policy.provider).to receive(:get_ports).and_return([{ 'port' => '443', 'protocol' => 'tcp' }])
      policy.generate
      expect(purged).to include('anytorestricted-443-tcp-purge')
      expect(policy.ports_purgable).to be true
    end

    it 'keeps a managed port and purges only the unmanaged one on the same policy' do
      allow(policy.provider).to receive(:get_ports).and_return([
                                                                 { 'port' => '443', 'protocol' => 'tcp' },
                                                                 { 'port' => '8443', 'protocol' => 'tcp' },
                                                               ])
      catalog.add_resource(Puppet::Type.type(:firewalld_port).new(name: 'anytorestricted-443-tcp', port: '443', protocol: 'tcp', policy: 'anytorestricted'))
      policy.generate
      expect(purged.grep(%r{\Aanytorestricted-.*-purge\z})).to eq(['anytorestricted-8443-tcp-purge'])
      expect(policy.ports_purgable).to be true
    end

    it 'does not flag ports purgable when all ports are managed' do
      allow(policy.provider).to receive(:get_ports).and_return([{ 'port' => '443', 'protocol' => 'tcp' }])
      catalog.add_resource(Puppet::Type.type(:firewalld_port).new(name: 'anytorestricted-443-tcp', port: '443', protocol: 'tcp', policy: 'anytorestricted'))
      policy.generate
      expect(policy.ports_purgable).to be_nil
    end

    it 'does nothing when the firewalld package is not available' do
      allow(Puppet::Provider::Firewalld).to receive(:available?).and_return(false)
      expect(policy).not_to receive(:purge_rich_rules)
      policy.generate
    end

    it 'does not purge when purge_rich_rules is false' do
      off = described_class.new(name: 'anytorestricted', ingress_zones: ['ANY'], egress_zones: ['restricted'], purge_rich_rules: false)
      expect(off).not_to receive(:purge_rich_rules)
      off.generate
    end
  end

  context 'zone list and priority validation' do
    it 'rejects a zone list that mixes ANY with regular zones' do
      expect do
        described_class.new(name: 'p', ingress_zones: %w[ANY public], egress_zones: ['restricted'])
      end.to raise_error(Puppet::Error, %r{must contain a single symbolic zone})
    end

    it 'rejects a non-zero-integer priority' do
      expect do
        described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: ['restricted'], priority: 'high')
      end.to raise_error(Puppet::Error, %r{priority must be a non zero integer})
    end

    it 'rejects a zero priority' do
      expect do
        described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: ['restricted'], priority: 0)
      end.to raise_error(Puppet::Error, %r{priority must be non zero})
    end

    it 'rejects a policy identifier longer than 17 characters' do
      expect do
        described_class.new(name: 'a' * 18, ingress_zones: ['public'], egress_zones: ['restricted'])
      end.to raise_error(Puppet::Error, %r{less than 18 characters})
    end

    it 'accepts a policy identifier of 17 characters' do
      expect do
        described_class.new(name: 'a' * 17, ingress_zones: ['public'], egress_zones: ['restricted'])
      end.not_to raise_error
    end

    it 'sets ingress_zones to an empty list on absent when they are not given' do
      resource = described_class.new(name: 'gone', ensure: :absent)
      expect(resource[:ingress_zones]).to eq([])
    end
  end

  context 'zone insync' do
    it 'treats unset ingress zones as in sync when none are applied' do
      resource = described_class.new(name: 'p', ensure: :absent)
      expect(resource.property(:ingress_zones).insync?([])).to be true
    end

    it 'compares ingress zones sorted' do
      resource = described_class.new(name: 'p', ingress_zones: %w[public internal], egress_zones: ['restricted'])
      expect(resource.property(:ingress_zones).insync?(%w[internal public])).to be true
      expect(resource.property(:ingress_zones).insync?(%w[public])).to be false
    end

    it 'compares egress zones sorted' do
      resource = described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: %w[restricted work])
      expect(resource.property(:egress_zones).insync?(%w[work restricted])).to be true
    end
  end

  context 'purge helpers' do
    it 'purge_resource logs without destroying when in noop' do
      resource = described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: ['restricted'], noop: true)
      rule = Puppet::Type.type(:firewalld_rich_rule).new(name: 'r', policy: 'p', raw_rule: 'rule accept')
      expect(rule.provider).not_to receive(:destroy)
      resource.send(:purge_resource, rule)
    end

    it 'purge_resource destroys existing resources when not in noop' do
      resource = described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: ['restricted'])
      rule = Puppet::Type.type(:firewalld_rich_rule).new(name: 'r', policy: 'p', raw_rule: 'rule accept')
      allow(rule.provider).to receive(:exists?).and_return(true)
      expect(rule.provider).to receive(:destroy)
      resource.send(:purge_resource, rule)
    end

    it 'purge_resource skips resources that do not exist' do
      resource = described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: ['restricted'])
      rule = Puppet::Type.type(:firewalld_rich_rule).new(name: 'r', policy: 'p', raw_rule: 'rule accept')
      allow(rule.provider).to receive(:exists?).and_return(false)
      expect(rule.provider).not_to receive(:destroy)
      resource.send(:purge_resource, rule)
    end

    it 'autorequires the ingress and egress zones' do
      resource = described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: ['restricted'])
      catalog = Puppet::Resource::Catalog.new
      catalog.add_resource(Puppet::Type.type(:firewalld_zone).new(name: 'public'))
      catalog.add_resource(Puppet::Type.type(:firewalld_zone).new(name: 'restricted'))
      catalog.add_resource(resource)
      expect(resource.autorequire.map { |r| r.source.to_s }).to contain_exactly('Firewalld_zone[public]', 'Firewalld_zone[restricted]')
    end
  end

  context 'purge property retrieve' do
    %i[purge_rich_rules purge_services purge_ports].each do |prop|
      it "#{prop} reports :false when explicitly disabled" do
        resource = described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: ['restricted'], prop => false)
        expect(resource.property(prop).retrieve).to eq(:false)
      end

      it "#{prop} reports :true when enabled and nothing was purged" do
        resource = described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: ['restricted'], prop => true)
        Puppet::Resource::Catalog.new.add_resource(resource)
        expect(resource.property(prop).retrieve).to eq(:true)
      end

      it "#{prop} reports :purgable when the purge flagged changes" do
        resource = described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: ['restricted'], prop => true)
        Puppet::Resource::Catalog.new.add_resource(resource)
        flag = { purge_rich_rules: :rich_rules_purgable, purge_services: :services_purgable, purge_ports: :ports_purgable }[prop]
        resource.instance_variable_set(:"@#{flag}", true)
        expect(resource.property(prop).retrieve).to eq(:purgable)
      end
    end
  end

  context 'zone element validation' do
    it 'rejects a symbolic zone mixed with regular zones in egress_zones' do
      expect do
        described_class.new(name: 'p', ingress_zones: ['public'], egress_zones: %w[restricted HOST])
      end.to raise_error(Puppet::Error, %r{egress_zones must contain a single symbolic zone})
    end

    it 'rejects a non-string element in ingress_zones' do
      expect do
        described_class.new(name: 'p', ingress_zones: [1], egress_zones: ['restricted'])
      end.to raise_error(Puppet::Error, %r{ingress_zones must be an array of strings})
    end
  end

  context 'symbolic zone and priority edges' do
    it 'rejects HOST and ANY together in ingress_zones' do
      expect do
        described_class.new(name: 'p', ingress_zones: %w[ANY HOST], egress_zones: ['restricted'])
      end.to raise_error(Puppet::Error, %r{ingress_zones must contain a single symbolic zone})
    end

    it 'accepts a lone HOST symbolic zone in egress_zones' do
      expect(described_class.new(name: 'p', ingress_zones: ['ANY'], egress_zones: ['HOST'])[:egress_zones]).to eq(['HOST'])
    end

    it 'accepts a priority of 1' do
      expect(described_class.new(name: 'p', ingress_zones: ['ANY'], egress_zones: ['HOST'], priority: 1)[:priority]).to eq('1')
    end

    it 'accepts a priority of -1' do
      expect(described_class.new(name: 'p', ingress_zones: ['ANY'], egress_zones: ['HOST'], priority: -1)[:priority]).to eq('-1')
    end

    it 'defaults the priority to -1' do
      expect(described_class.new(name: 'p', ingress_zones: ['ANY'], egress_zones: ['HOST'])[:priority]).to eq('-1')
    end
  end
end
