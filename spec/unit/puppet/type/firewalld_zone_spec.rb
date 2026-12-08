# frozen_string_literal: true

require 'spec_helper'
require 'rspec/mocks'
RSpec.configure { |c| c.mock_with :rspec }

describe Puppet::Type.type(:firewalld_zone) do
  before do
    allow_any_instance_of(Puppet::Provider::Firewalld).to receive(:state).and_return(true)
  end

  let(:icmptypes) do
    %w[
      address-unreachable
      bad-header
      beyond-scope
      communication-prohibited
      destination-unreachable
      echo-reply
      echo-request
      failed-policy
      fragmentation-needed
      host-precedence-violation
      host-prohibited
      host-redirect
      host-unknown
      host-unreachable
      ip-header-bad
      neighbour-advertisement
      neighbour-solicitation
      network-prohibited
      network-redirect
      network-unknown
      network-unreachable
      no-route
      packet-too-big
      parameter-problem
      port-unreachable
      precedence-cutoff
      protocol-unreachable
      redirect
      reject-route
      required-option-missing
      router-advertisement
      router-solicitation
      source-quench
      source-route-failed
      time-exceeded
      timestamp-reply
      timestamp-request
      tos-host-redirect
      tos-host-unreachable
      tos-network-redirect
      tos-network-unreachable
      ttl-zero-during-reassembly
      ttl-zero-during-transit
      unknown-header-type
      unknown-option
    ]
  end

  describe 'type' do
    context 'with no params' do
      describe 'when validating attributes' do
        [
          :name,
        ].each do |param|
          it "has a #{param} parameter" do
            expect(described_class.attrtype(param)).to eq(:param)
          end
        end

        %i[target icmp_blocks icmp_block_inversion sources protocols purge_rich_rules purge_services purge_ports].each do |param|
          it "has a #{param} parameter" do
            expect(described_class.attrtype(param)).to eq(:property)
          end
        end
      end
    end
  end

  ## Provider tests for the firewalld_zone type
  #
  describe 'provider' do
    context 'with minimal parameters' do
      let(:resource) do
        described_class.new(
          name: 'restricted',
          target: '%%REJECT%%',
          interfaces: ['eth0'],
        )
      end
      let(:provider) do
        resource.provider
      end

      it 'checks if it exists' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--get-zones'], nil).and_return('public restricted')
        expect(provider).to be_exists
      end

      it 'evalulates target' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--get-target']).and_return('%%REJECT%%')
        expect(provider.target).to eq('%%REJECT%%')
      end

      it 'gets masquerading state as false when not set' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--query-masquerade'], 'restricted', true, false).and_return("no\n")
        expect(provider.masquerade).to eq(:false)
      end

      it 'sets target' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--set-target', '%%REJECT%%'])
        provider.target = '%%REJECT%%'
      end

      it 'gets interfaces' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--list-interfaces']).and_return('')
        provider.interfaces
      end

      it 'sets interfaces' do
        expect(provider).to receive(:interfaces).and_return(['eth1'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-interface', 'eth0'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--remove-interface', 'eth1'])
        provider.interfaces = ['eth0']
      end

      it 'creates' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--new-zone', 'restricted'], nil)
        expect(provider).to receive(:execute_firewall_cmd).with(['--set-target', '%%REJECT%%'])
        expect(provider).not_to receive(:execute_firewall_cmd).with(['--remove-icmp-block-inversion'], 'restricted')

        expect(provider).to receive(:interfaces).and_return([])
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-interface', 'eth0'])
        provider.create
      end
    end

    context 'with standard parameters' do
      let(:resource) do
        described_class.new(
          name: 'restricted',
          target: '%%REJECT%%',
          interfaces: ['eth0'],
          icmp_blocks: %w[redirect router-advertisment],
          icmp_block_inversion: true,
          protocols: %w[icmp igmp],
          sources: ['192.168.2.2', '10.72.1.100'],
        )
      end
      let(:provider) do
        resource.provider
      end

      it 'checks if it exists' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--get-zones'], nil).and_return('public restricted')
        expect(provider).to be_exists
      end

      it 'checks if it doesnt exist' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--get-zones'], nil).and_return('public private')
        expect(provider).not_to be_exists
      end

      it 'evalulates target' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--get-target']).and_return('%%REJECT%%')
        expect(provider.target).to eq('%%REJECT%%')
      end

      it 'evalulates target correctly when not surrounded with %%' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--get-target']).and_return('REJECT')
        expect(provider.target).to eq('%%REJECT%%')
      end

      it 'gets masquerading state as false when not set' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--query-masquerade'], 'restricted', true, false).and_return("no\n")
        expect(provider.masquerade).to eq(:false)
      end

      it 'creates' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--new-zone', 'restricted'], nil)
        expect(provider).to receive(:execute_firewall_cmd).with(['--set-target', '%%REJECT%%'])

        expect(provider).to receive(:icmp_blocks=).with(%w[redirect router-advertisment])
        expect(provider).to receive(:icmp_block_inversion=).with(:true)

        # Multiple added sources/protocols/interfaces are batched into a
        # single firewall-cmd call per property, instead of one call per
        # value, since --add-X accepts being repeated in one invocation.
        expect(provider).to receive(:sources).and_return([])
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-source', '192.168.2.2', '--add-source', '10.72.1.100'])

        expect(provider).to receive(:protocols).and_return([])
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-protocol', 'icmp', '--add-protocol', 'igmp'])

        expect(provider).to receive(:interfaces).and_return([])
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-interface', 'eth0'])
        provider.create
      end

      it 'removes' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--delete-zone', 'restricted'], nil)
        provider.destroy
      end

      it 'sets target' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--set-target', '%%REJECT%%'])
        provider.target = '%%REJECT%%'
      end

      it 'gets interfaces' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--list-interfaces']).and_return('')
        provider.interfaces
      end

      it 'sets interfaces' do
        expect(provider).to receive(:interfaces).and_return(['eth1'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-interface', 'eth0'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--remove-interface', 'eth1'])
        provider.interfaces = ['eth0']
      end

      it 'gets sources' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--list-sources']).and_return('val val')
        expect(provider.sources).to eq(%w[val val])
      end

      it 'sources should always return in alphanumerical order' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--list-sources']).and_return('4.4.4.4/32 2.2.2.2/32 3.3.3.3/32')
        expect(provider.sources).to eq(['2.2.2.2/32', '3.3.3.3/32', '4.4.4.4/32'])
      end

      it 'sets sources' do
        expect(provider).to receive(:sources).and_return(['valx'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-source', 'valy'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--remove-source', 'valx'])
        provider.sources = ['valy']
      end

      it 'gets icmp_block_inversion' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--query-icmp-block-inversion'], 'restricted', true, false).and_return("no\n")
        expect(provider.icmp_block_inversion).to eq(:false)
      end

      it 'lists icmp types' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--get-icmptypes'], nil).and_return('echo-reply echo-request')
        expect(provider.get_icmp_types).to eq(%w[echo-reply echo-request])
      end

      it 'gets protocols' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--list-protocols']).and_return('val val')
        expect(provider.protocols).to eq(%w[val val])
      end

      it 'sets protocols' do
        expect(provider).to receive(:protocols).and_return(['valx'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-protocol', 'valy'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--remove-protocol', 'valx'])
        provider.protocols = ['valy']
      end

      it 'gets icmp_blocks' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--list-icmp-blocks'], 'restricted').and_return('redirect router-advertisement')
        expect(provider.icmp_blocks).to eq(%w[redirect router-advertisement])
      end

      it 'sets icmp_blocks' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--list-icmp-blocks'], 'restricted').and_return('redirect router-advertisement')
        expect(provider).to receive(:execute_firewall_cmd).with(['--get-icmptypes'], nil).and_return(icmptypes.join(' '))
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-icmp-block', 'bad-header'], 'restricted')
        expect(provider).to receive(:execute_firewall_cmd).with(['--remove-icmp-block', 'router-advertisement'], 'restricted')
        provider.icmp_blocks = %w[redirect bad-header]
      end
    end

    context 'when specifiying masquerade' do
      let(:resource) do
        described_class.new(
          name: 'public',
          ensure: :present,
          masquerade: true,
        )
      end
      let(:provider) do
        resource.provider
      end

      it 'sets masquerading' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-masquerade'], 'public')
        provider.masquerade = :true
      end

      it 'disables masquerading' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--remove-masquerade'], 'public')
        provider.masquerade = :false
      end

      it 'gets masquerading state as false when not set' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--query-masquerade'], 'public', true, false).and_return("no\n")
        expect(provider.masquerade).to eq(:false)
      end

      it 'gets masquerading state as true when set' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--query-masquerade'], 'public', true, false).and_return("yes\n")
        expect(provider.masquerade).to eq(:true)
      end
    end

    context 'when specifiying a single icmp block' do
      let(:resource) do
        described_class.new(
          name: 'public',
          ensure: :present,
          sources: '192.168.2.2',
          icmp_blocks: 'echo-request',
        )
      end
      let(:provider) do
        resource.provider
      end

      it 'sets icmp_block_inversion' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-icmp-block-inversion'], 'public')
        provider.icmp_block_inversion = :true
      end

      it 'disables icmp_block_inversion' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--remove-icmp-block-inversion'], 'public')
        provider.icmp_block_inversion = :false
      end

      it 'gets icmp_block_inversion state as false when not set' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--query-icmp-block-inversion'], 'public', true, false).and_return("no\n")
        expect(provider.icmp_block_inversion).to eq(:false)
      end

      it 'gets icmp_block_inversion state as true when set' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--query-icmp-block-inversion'], 'public', true, false).and_return("yes\n")
        expect(provider.icmp_block_inversion).to eq(:true)
      end

      it 'sets icmp_blocks' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--list-icmp-blocks'], 'public').and_return('')
        expect(provider).to receive(:execute_firewall_cmd).with(['--get-icmptypes'], nil).and_return(icmptypes.join(' '))
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-icmp-block', 'echo-request'], 'public')
        provider.icmp_blocks = %w[echo-request]
      end
    end

    context 'when specifiying a bad icmp block' do
      let(:resource) do
        described_class.new(
          name: 'public',
          ensure: :present,
          sources: '192.168.2.2',
          icmp_blocks: 'invalid-request',
        )
      end
      let(:provider) do
        resource.provider
      end

      it 'errors out' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--get-icmptypes'], nil).and_return(icmptypes.join(' '))
        expect { provider.icmp_blocks = 'banana' }.to raise_error(Puppet::Error, %r{Invalid ICMP types})
      end
    end
  end

  context 'purging unmanaged rules, services and ports' do
    # Regression coverage for https://github.com/voxpupuli/puppet-firewalld/issues/338
    # Managed rich rules must never be purged; only unmanaged entries are.
    let(:rules) do
      {
        managed: 'rule priority="111" family="ipv4" source ipset="fnal_4" port port="22" protocol="tcp" accept',
        unmanaged: 'rule family="ipv4" source address="10.9.9.9/32" accept',
      }
    end
    let(:purged) { [] }
    let(:catalog) { Puppet::Resource::Catalog.new }
    let(:zone) do
      described_class.new(name: '99_public', purge_rich_rules: true, purge_services: true, purge_ports: true)
    end

    before do
      allow(Puppet::Provider::Firewalld).to receive(:available?).and_return(true)
      catalog.add_resource(zone)
      allow(zone.provider).to receive_messages(exists?: true, get_rules: [rules[:managed], rules[:unmanaged]], get_services: [], get_ports: [])
      allow(zone).to receive(:purge_resource) { |res| purged << res.name }
    end

    def add_rich_rule(attrs)
      catalog.add_resource(Puppet::Type.type(:firewalld_rich_rule).new(attrs))
    end

    it 'does not purge a managed rule whose generated string matches firewalld output' do
      add_rich_rule(name: 'ssh_fnal_4', zone: '99_public', priority: '111', source: { 'ipset' => 'fnal_4' },
                    port: { 'port' => '22', 'protocol' => 'tcp' }, action: 'accept')
      zone.generate
      expect(purged).to eq([rules[:unmanaged]])
    end

    it 'purges every rule when no rich rule is managed' do
      zone.generate
      expect(purged).to contain_exactly(rules[:managed], rules[:unmanaged])
    end

    it 'does not purge a managed ipv6 rule with a negative priority' do
      allow(zone.provider).to receive(:get_rules).and_return(['rule priority="-5" family="ipv6" source address="2001:db8::/32" service name="https" accept'])
      add_rich_rule(name: 'https_v6', zone: '99_public', priority: '-5', family: 'ipv6',
                    source: { 'address' => '2001:db8::/32' }, service: 'https', action: 'accept')
      zone.generate
      expect(purged).to eq([])
    end

    it 'does not treat a managed rule in a different zone as protecting this zone' do
      add_rich_rule(name: 'elsewhere', zone: 'other', priority: '111', source: { 'ipset' => 'fnal_4' },
                    port: { 'port' => '22', 'protocol' => 'tcp' }, action: 'accept')
      zone.generate
      expect(purged).to contain_exactly(rules[:managed], rules[:unmanaged])
    end

    it 'marks purge_rich_rules as purgable only when a rule is purged' do
      zone.generate
      expect(zone.rich_rules_purgable).to be true
    end

    it 'does not mark purge_rich_rules purgable when there is nothing to purge' do
      allow(zone.provider).to receive(:get_rules).and_return([])
      zone.generate
      expect(zone.rich_rules_purgable).to be_nil
    end

    it 'purges nothing when the zone does not exist yet' do
      allow(zone.provider).to receive(:exists?).and_return(false)
      zone.generate
      expect(purged).to eq([])
    end

    it 'purges exactly the unmanaged services and keeps the managed one' do
      allow(zone.provider).to receive(:get_services).and_return(%w[ssh cockpit])
      catalog.add_resource(Puppet::Type.type(:firewalld_service).new(name: '99_public-ssh', service: 'ssh', zone: '99_public'))
      zone.generate
      expect(purged.grep(%r{\A99_public-})).to eq(['99_public-cockpit'])
      expect(purged).to include('99_public-cockpit')
      expect(purged).not_to include('99_public-ssh')
      expect(zone.services_purgable).to be true
    end

    it 'does not flag services purgable when all services are managed' do
      allow(zone.provider).to receive(:get_services).and_return(['ssh'])
      catalog.add_resource(Puppet::Type.type(:firewalld_service).new(name: '99_public-ssh', service: 'ssh', zone: '99_public'))
      zone.generate
      expect(zone.services_purgable).to be_nil
    end

    it 'does not flag ports purgable when all ports are managed' do
      allow(zone.provider).to receive(:get_ports).and_return([{ 'port' => '22', 'protocol' => 'tcp' }])
      catalog.add_resource(Puppet::Type.type(:firewalld_port).new(name: '99_public-22-tcp', port: '22', protocol: 'tcp', zone: '99_public'))
      zone.generate
      expect(zone.ports_purgable).to be_nil
    end

    it 'flags ports purgable when an unmanaged port exists' do
      allow(zone.provider).to receive(:get_ports).and_return([{ 'port' => '8080', 'protocol' => 'tcp' }])
      zone.generate
      expect(zone.ports_purgable).to be true
    end

    it 'keeps a managed port and purges only the unmanaged one on the same zone' do
      allow(zone.provider).to receive(:get_ports).and_return([
                                                               { 'port' => '22', 'protocol' => 'tcp' },
                                                               { 'port' => '8080', 'protocol' => 'tcp' },
                                                             ])
      catalog.add_resource(Puppet::Type.type(:firewalld_port).new(name: '99_public-22-tcp', port: '22', protocol: 'tcp', zone: '99_public'))
      zone.generate
      expect(purged.grep(%r{\A99_public-.*-purge\z})).to eq(['99_public-8080-tcp-purge'])
      expect(zone.ports_purgable).to be true
    end

    it 'keeps a managed udp port and does not purge it' do
      allow(zone.provider).to receive(:get_ports).and_return([{ 'port' => '53', 'protocol' => 'udp' }])
      catalog.add_resource(Puppet::Type.type(:firewalld_port).new(name: '99_public-53-udp', port: '53', protocol: 'udp', zone: '99_public'))
      zone.generate
      expect(purged.grep(%r{\A99_public-.*-purge\z})).to eq([])
      expect(zone.ports_purgable).to be_nil
    end

    it 'does not purge a managed port that matches a different protocol on the same number' do
      allow(zone.provider).to receive(:get_ports).and_return([{ 'port' => '53', 'protocol' => 'udp' }])
      catalog.add_resource(Puppet::Type.type(:firewalld_port).new(name: '99_public-53-tcp', port: '53', protocol: 'tcp', zone: '99_public'))
      zone.generate
      expect(purged.grep(%r{\A99_public-.*-purge\z})).to eq(['99_public-53-udp-purge'])
    end

    it 'does not destroy purged rules in noop mode' do
      noop_zone = described_class.new(name: '99_public', purge_rich_rules: true, noop: true)
      Puppet::Resource::Catalog.new.add_resource(noop_zone)
      allow(noop_zone.provider).to receive_messages(exists?: true, get_rules: [rules[:unmanaged]])
      rule_provider = Puppet::Type.type(:firewalld_rich_rule).provider(:firewall_cmd)
      expect(rule_provider).not_to receive(:destroy)
      noop_zone.generate
    end

    it 'does nothing when the firewalld package is not available' do
      allow(Puppet::Provider::Firewalld).to receive(:available?).and_return(false)
      expect(zone).not_to receive(:purge_rich_rules)
      zone.generate
    end

    it 'does not purge when purge_rich_rules is false' do
      off = described_class.new(name: '99_public', purge_rich_rules: false)
      expect(off).not_to receive(:purge_rich_rules)
      off.generate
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
      resource = described_class.new(name: 'test')
      @catalog.add_resource(resource)

      expect(resource.autorequire.map { |rp| rp.source.to_s }).to include('Service[firewalld]')
    end
    # rubocop:enable RSpec/InstanceVariable
  end

  describe 'property insync and formatting' do
    %i[interfaces sources protocols icmp_blocks].each do |prop|
      it "#{prop} compares an array value sorted" do
        resource = described_class.new(name: 'z', prop => %w[b a])
        expect(resource.property(prop).insync?(%w[a b])).to be true
        expect(resource.property(prop).insync?(%w[a])).to be false
      end
    end

    %i[sources protocols].each do |prop|
      it "#{prop} formats is and should values as bracketed lists" do
        property = described_class.new(name: 'z', prop => ['a']).property(prop)
        expect(property.is_to_s(%w[x y])).to eq('[x, y]')
        expect(property.should_to_s(%w[x y])).to eq('[x, y]')
      end
    end

    it 'formats empty is and should values with default arguments' do
      property = described_class.new(name: 'z', sources: ['a']).property(:sources)
      expect(property.is_to_s).to eq('[]')
      expect(property.should_to_s).to eq('[]')
    end
  end

  describe 'purge property retrieve' do
    it 'reports purge_rich_rules as :false when explicitly disabled' do
      resource = described_class.new(name: 'z', purge_rich_rules: false)
      expect(resource.property(:purge_rich_rules).retrieve).to eq(:false)
    end

    it 'reports purge_services as :false when explicitly disabled' do
      resource = described_class.new(name: 'z', purge_services: false)
      expect(resource.property(:purge_services).retrieve).to eq(:false)
    end

    it 'reports purge_ports as :false when explicitly disabled' do
      resource = described_class.new(name: 'z', purge_ports: false)
      expect(resource.property(:purge_ports).retrieve).to eq(:false)
    end

    it 'reports purge_rich_rules as :purgable when rules were purged' do
      resource = described_class.new(name: 'z', purge_rich_rules: true)
      resource.instance_variable_set(:@rich_rules_purgable, true)
      expect(resource.property(:purge_rich_rules).retrieve).to eq(:purgable)
    end

    it 'reports purge_services as :purgable when services were purged' do
      resource = described_class.new(name: 'z', purge_services: true)
      resource.instance_variable_set(:@services_purgable, true)
      expect(resource.property(:purge_services).retrieve).to eq(:purgable)
    end

    it 'reports purge_ports as :purgable when ports were purged' do
      resource = described_class.new(name: 'z', purge_ports: true)
      resource.instance_variable_set(:@ports_purgable, true)
      expect(resource.property(:purge_ports).retrieve).to eq(:purgable)
    end
  end

  describe 'validation' do
    it 'rejects a zone identifier longer than 17 characters' do
      expect { described_class.new(name: 'a' * 18) }.to raise_error(Puppet::Error, %r{less than 18 characters})
    end

    it 'accepts a zone identifier of 17 characters' do
      expect { described_class.new(name: 'a' * 17) }.not_to raise_error
    end
  end

  describe 'ipset autorequire' do
    it 'autorequires ipsets referenced as sources' do
      resource = described_class.new(name: 'z', sources: ['ipset:fnal_4', '10.0.0.1'])
      catalog = Puppet::Resource::Catalog.new
      catalog.add_resource(Puppet::Type.type(:firewalld_ipset).new(name: 'fnal_4'))
      catalog.add_resource(resource)
      expect(resource.autorequire.map { |rp| rp.source.to_s }).to include('Firewalld_ipset[fnal_4]')
    end
  end

  describe 'purge helpers' do
    it 'purge_resource logs without destroying when in noop' do
      resource = described_class.new(name: 'z', noop: true)
      rule = Puppet::Type.type(:firewalld_rich_rule).new(name: 'r', zone: 'z', raw_rule: 'rule accept')
      expect(rule.provider).not_to receive(:destroy)
      resource.send(:purge_resource, rule)
    end

    it 'purge_resource destroys existing resources when not in noop' do
      resource = described_class.new(name: 'z')
      rule = Puppet::Type.type(:firewalld_rich_rule).new(name: 'r', zone: 'z', raw_rule: 'rule accept')
      allow(rule.provider).to receive(:exists?).and_return(true)
      expect(rule.provider).to receive(:destroy)
      resource.send(:purge_resource, rule)
    end

    it 'purge_resource skips resources that do not exist' do
      resource = described_class.new(name: 'z')
      rule = Puppet::Type.type(:firewalld_rich_rule).new(name: 'r', zone: 'z', raw_rule: 'rule accept')
      allow(rule.provider).to receive(:exists?).and_return(false)
      expect(rule.provider).not_to receive(:destroy)
      resource.send(:purge_resource, rule)
    end
  end

  context 'purge property retrieve (reachable branches)' do
    %i[purge_rich_rules purge_services purge_ports].each do |prop|
      it "#{prop} reports :false when explicitly disabled" do
        resource = described_class.new(name: 'z', prop => false)
        expect(resource.property(prop).retrieve).to eq(:false)
      end

      it "#{prop} reports :true when enabled and nothing was purged" do
        resource = described_class.new(name: 'z', prop => true)
        Puppet::Resource::Catalog.new.add_resource(resource)
        expect(resource.property(prop).retrieve).to eq(:true)
      end

      it "#{prop} reports :purgable when the purge flagged changes" do
        resource = described_class.new(name: 'z', prop => true)
        Puppet::Resource::Catalog.new.add_resource(resource)
        flag = { purge_rich_rules: :rich_rules_purgable, purge_services: :services_purgable, purge_ports: :ports_purgable }[prop]
        resource.instance_variable_set(:"@#{flag}", true)
        expect(resource.property(prop).retrieve).to eq(:purgable)
      end
    end
  end

  context 'invalid enumerated values and pass-through edges' do
    it 'rejects an invalid icmp_block_inversion value' do
      expect { described_class.new(name: 'z', icmp_block_inversion: 'maybe') }.to raise_error(Puppet::Error, %r{Invalid value "maybe"})
    end

    it 'rejects an invalid masquerade value' do
      expect { described_class.new(name: 'z', masquerade: 'maybe') }.to raise_error(Puppet::Error, %r{Invalid value "maybe"})
    end

    it 'passes an empty target through unchanged' do
      expect(described_class.new(name: 'z', target: '')[:target]).to eq('')
    end
  end
end
