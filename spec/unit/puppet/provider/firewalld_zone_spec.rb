# frozen_string_literal: true

require 'spec_helper'

provider_class = Puppet::Type.type(:firewalld_zone).provider(:firewall_cmd)

describe provider_class do
  let(:resource) do
    @resource = Puppet::Type.type(:firewalld_zone).new(
      ensure: :present,
      name: 'internal',
      description: 'Interface for management',
      interfaces: ['eth0'],
      provider: described_class.name,
    )
  end
  let(:provider) { resource.provider }

  before do
    allow(provider).to receive(:execute_firewall_cmd).and_return(double(exitstatus: 0))
    allow(provider).to receive(:execute_firewall_cmd).with(['--list-interfaces']).and_return(double(exitstatus: 0, chomp: ''))
  end

  describe 'when creating' do
    context 'with name white' do
      it 'executes firewall_cmd with new-zone' do
        expect(resource).to receive(:[]).with(:name).and_return('white').at_least(:once)
        expect(resource).to receive(:[]).with(:target).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:sources).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:protocols).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:interfaces).and_return(['eth0']).at_least(:once)
        expect(resource).to receive(:[]).with(:icmp_blocks).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:icmp_block_inversion).and_return(:false).at_least(:once)
        expect(resource).to receive(:[]).with(:description).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:short).and_return('little description').at_least(:once)
        expect(provider).to receive(:execute_firewall_cmd).with(['--list-interfaces'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-interface', 'eth0'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--new-zone', 'white'], nil)
        expect(provider).to receive(:execute_firewall_cmd).with(['--set-short', 'little description'], 'white', true, false)
        provider.create
      end
    end

    # icmp_block_inversion defaults to the symbol :false, which is truthy, so
    # create must not treat "set" as "enabled". firewall-offline-cmd exits 12
    # (NOT_ENABLED) on --remove-icmp-block-inversion for a zone without it.
    context 'with the default icmp_block_inversion' do
      it 'does not remove icmp block inversion from the new zone' do
        expect(resource[:icmp_block_inversion]).to eq(:false)
        expect(provider).not_to receive(:execute_firewall_cmd).with(['--remove-icmp-block-inversion'], anything)
        provider.create
      end
    end

    context 'with icmp_block_inversion enabled' do
      let(:resource) do
        Puppet::Type.type(:firewalld_zone).new(
          ensure: :present,
          name: 'internal',
          icmp_block_inversion: true,
          provider: described_class.name,
        )
      end

      it 'adds icmp block inversion to the new zone' do
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-icmp-block-inversion'], 'internal')
        provider.create
      end
    end
  end

  describe 'when modifying' do
    context 'type' do
      it 'removes and create a new ipset' do
        expect(resource).to receive(:[]).with(:name).and_return('white').at_least(:once)
        expect(resource).to receive(:[]).with(:target).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:sources).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:protocols).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:interfaces).and_return(['eth0']).at_least(:once)
        expect(resource).to receive(:[]).with(:icmp_blocks).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:icmp_block_inversion).and_return(false).at_least(:once)
        expect(resource).to receive(:[]).with(:description).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:short).and_return('little description').at_least(:once)
        expect(provider).to receive(:execute_firewall_cmd).with(['--list-interfaces'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--add-interface', 'eth0'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--new-zone', 'white'], nil)
        expect(provider).to receive(:execute_firewall_cmd).with(['--set-short', 'little description'], 'white', true, false)
        expect(provider).to receive(:execute_firewall_cmd).with(['--set-description', :'Better description'], 'white', true, false)
        provider.create

        provider.description = :'Better description'
      end
    end
  end

  describe 'self.instances' do
    it 'reflects every existing zone' do
      allow(provider_class).to receive(:execute_firewall_cmd).with(['--get-zones'], nil).and_return('public work internal')
      expect(provider_class.instances.map(&:name)).to contain_exactly('public', 'work', 'internal')
    end
  end

  describe 'self.prefetch' do
    it 'matches resources by name, since the zone namevar is the zone name itself' do
      allow(provider_class).to receive(:execute_firewall_cmd).with(['--get-zones'], nil).and_return('public work')
      zone = Puppet::Type.type(:firewalld_zone).new(name: 'public')

      provider_class.prefetch('public' => zone)

      expect(zone.provider.exists?).to be true
    end

    it 'does not falsely report present for an unconfigured zone' do
      allow(provider_class).to receive(:execute_firewall_cmd).with(['--get-zones'], nil).and_return('public work')
      zone = Puppet::Type.type(:firewalld_zone).new(name: 'restricted')

      provider_class.prefetch('restricted' => zone)

      expect(zone.provider.exists?).to be false
    end
  end

  describe '#exists?' do
    it 'relies on the prefetched property_hash rather than shelling out' do
      zone = Puppet::Type.type(:firewalld_zone).new(name: 'public')
      zone.provider.instance_variable_set(:@property_hash, ensure: :present)

      expect(zone.provider).not_to receive(:execute_firewall_cmd)
      expect(zone.provider.exists?).to be true
    end

    it 'falls back to a live query when the resource was never prefetched' do
      zone = Puppet::Type.type(:firewalld_zone).new(name: 'public', ensure: :absent)

      expect(zone.provider).to receive(:execute_firewall_cmd).with(['--get-zones'], nil).and_return('public work')
      expect(zone.provider.exists?).to be true
    end
  end

  it_behaves_like 'a noop-safe firewalld provider', provider_class do
    let(:noop_resource) { Puppet::Type.type(:firewalld_zone).new(name: 'noop', ensure: :present) }
  end

  describe 'property accessors and helpers' do
    let(:resource) do
      Puppet::Type.type(:firewalld_zone).new(name: 'restricted', target: '%%REJECT%%', provider: described_class.name)
    end
    let(:provider) { resource.provider }

    before do
      allow(provider).to receive(:execute_firewall_cmd).and_return(double(exitstatus: 0, chomp: '', split: []))
    end

    it 'returns the resource target when it matches firewalld, ignoring %% wrapping' do
      allow(provider).to receive(:execute_firewall_cmd).with(['--get-target']).and_return("%%REJECT%%\n")
      expect(provider.target).to eq('%%REJECT%%')
    end

    it 'returns the firewalld target when it differs from the resource' do
      allow(provider).to receive(:execute_firewall_cmd).with(['--get-target']).and_return("ACCEPT\n")
      resource[:target] = 'DROP'
      expect(provider.target).to eq('ACCEPT')
    end

    it 'sets the target' do
      expect(provider).to receive(:execute_firewall_cmd).with(['--set-target', '%%REJECT%%'])
      provider.target = '%%REJECT%%'
    end

    it 'reads and writes masquerade' do
      allow(provider).to receive(:execute_firewall_cmd).with(['--query-masquerade'], 'restricted', true, false).and_return("yes\n")
      expect(provider.masquerade).to eq(:true)
      expect(provider).to receive(:execute_firewall_cmd).with(['--add-masquerade'], 'restricted')
      provider.masquerade = :true
      expect(provider).to receive(:execute_firewall_cmd).with(['--remove-masquerade'], 'restricted')
      provider.masquerade = :false
    end

    it 'ignores an unrecognised masquerade value' do
      expect(provider).not_to receive(:execute_firewall_cmd)
      provider.masquerade = :bogus
    end

    it 'reads and writes icmp_block_inversion' do
      allow(provider).to receive(:execute_firewall_cmd).with(['--query-icmp-block-inversion'], 'restricted', true, false).and_return("yes\n")
      expect(provider.icmp_block_inversion).to eq(:true)
      expect(provider).to receive(:execute_firewall_cmd).with(['--remove-icmp-block-inversion'], 'restricted')
      provider.icmp_block_inversion = :false
    end

    it 'ignores an unrecognised icmp_block_inversion value' do
      expect(provider).not_to receive(:execute_firewall_cmd)
      provider.icmp_block_inversion = :bogus
    end

    it 'reads and writes the description' do
      allow(provider).to receive(:execute_firewall_cmd).with(['--get-description'], 'restricted', true, false).and_return('desc')
      expect(provider.description).to eq('desc')
      expect(provider).to receive(:execute_firewall_cmd).with(['--set-description', 'new'], 'restricted', true, false)
      provider.description = 'new'
    end

    it 'reads and writes the short description' do
      allow(provider).to receive(:execute_firewall_cmd).with(['--get-short'], 'restricted', true, false).and_return('short')
      expect(provider.short).to eq('short')
      expect(provider).to receive(:execute_firewall_cmd).with(['--set-short', 'new'], 'restricted', true, false)
      provider.short = 'new'
    end

    it 'collects rules, services and ports from permanent and runtime config' do
      allow(provider).to receive(:execute_firewall_cmd).with(['--list-rich-rules']).and_return("rule a\n")
      allow(provider).to receive(:execute_firewall_cmd).with(['--list-rich-rules'], 'restricted', false).and_return("rule a\nrule b\n")
      expect(provider.get_rules).to eq(['rule a', 'rule b'])

      allow(provider).to receive(:execute_firewall_cmd).with(['--list-services']).and_return("ssh\n")
      allow(provider).to receive(:execute_firewall_cmd).with(['--list-services'], 'restricted', false).and_return("ssh dhcpv6\n")
      expect(provider.get_services).to eq(%w[ssh dhcpv6])

      allow(provider).to receive(:execute_firewall_cmd).with(['--list-ports']).and_return("443/tcp\n")
      allow(provider).to receive(:execute_firewall_cmd).with(['--list-ports'], 'restricted', false).and_return("8080/udp\n")
      expect(provider.get_ports).to eq([{ 'port' => '443', 'protocol' => 'tcp' }, { 'port' => '8080', 'protocol' => 'udp' }])
    end

    it 'lists icmp types' do
      allow(provider).to receive(:execute_firewall_cmd).with(['--get-icmptypes'], nil).and_return("echo-reply echo-request\n")
      expect(provider.get_icmp_types).to eq(%w[echo-reply echo-request])
    end

    it 'reloads firewall on flush' do
      expect(provider).to receive(:reload_firewall)
      provider.flush
    end
  end
end
