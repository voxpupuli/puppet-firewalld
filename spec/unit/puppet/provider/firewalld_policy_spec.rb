# frozen_string_literal: true

require 'spec_helper'

provider_class = Puppet::Type.type(:firewalld_policy).provider(:firewall_cmd)

describe provider_class do
  let(:resource) do
    @resource = Puppet::Type.type(:firewalld_policy).new(
      ensure: :present,
      name: 'public2restricted',
      description: 'Public to restricted',
      ingress_zones: ['public'],
      egress_zones: ['restricted'],
      provider: described_class.name,
    )
  end
  let(:provider) { resource.provider }

  before do
    allow(provider).to receive(:execute_firewall_cmd_policy).and_return(double(exitstatus: 0))
    allow(provider).to receive(:execute_firewall_cmd_policy).with(['--list-ingress-zones']).and_return(double(exitstatus: 0, chomp: ''))
    allow(provider).to receive(:execute_firewall_cmd_policy).with(['--list-egress-zones']).and_return(double(exitstatus: 0, chomp: ''))
  end

  describe 'when creating policy' do
    context 'with name public2restricted' do
      it 'executes firewall_cmd with new-policy' do
        expect(resource).to receive(:[]).with(:name).and_return('public2restricted').at_least(:once)
        expect(resource).to receive(:[]).with(:target).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:ingress_zones).and_return(['public']).at_least(:once)
        expect(resource).to receive(:[]).with(:egress_zones).and_return(['restricted']).at_least(:once)
        expect(resource).to receive(:[]).with(:priority).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:icmp_blocks).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:description).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:short).and_return('public2restricted').at_least(:once)
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--list-ingress-zones'])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--list-egress-zones'])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--add-ingress-zone', 'public'])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--add-egress-zone', 'restricted'])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--new-policy', 'public2restricted'], nil)
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--set-short', 'public2restricted'], 'public2restricted', true, false)

        provider.create
      end
    end
  end

  describe 'when modifying description' do
    context 'type' do
      it 'stores updated description' do
        expect(resource).to receive(:[]).with(:name).and_return('public2restricted').at_least(:once)
        expect(resource).to receive(:[]).with(:target).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:ingress_zones).and_return(['public']).at_least(:once)
        expect(resource).to receive(:[]).with(:egress_zones).and_return(['restricted']).at_least(:once)
        expect(resource).to receive(:[]).with(:priority).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:icmp_blocks).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:description).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:short).and_return('public2restricted').at_least(:once)
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--list-ingress-zones'])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--list-egress-zones'])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--add-ingress-zone', 'public'])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--add-egress-zone', 'restricted'])
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--new-policy', 'public2restricted'], nil)
        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--set-short', 'public2restricted'], 'public2restricted', true, false)

        provider.create

        expect(provider).to receive(:execute_firewall_cmd_policy).with(['--set-description', :'Modified description'], 'public2restricted', true, false)

        provider.description = :'Modified description'
      end
    end
  end

  describe 'self.instances' do
    it 'reflects every existing policy' do
      allow(provider_class).to receive(:execute_firewall_cmd).with(['--get-policies'], nil).and_return('anytorestricted allow-host-ipv6')
      expect(provider_class.instances.map(&:name)).to contain_exactly('anytorestricted', 'allow-host-ipv6')
    end
  end

  describe 'self.prefetch' do
    it 'matches resources by name, since the policy namevar is the policy name itself' do
      allow(provider_class).to receive(:execute_firewall_cmd).with(['--get-policies'], nil).and_return('anytorestricted allow-host-ipv6')
      policy = Puppet::Type.type(:firewalld_policy).new(name: 'anytorestricted', ingress_zones: ['public'], egress_zones: ['restricted'])

      provider_class.prefetch('anytorestricted' => policy)

      expect(policy.provider.exists?).to be true
    end

    it 'does not falsely report present for an unconfigured policy' do
      allow(provider_class).to receive(:execute_firewall_cmd).with(['--get-policies'], nil).and_return('anytorestricted')
      policy = Puppet::Type.type(:firewalld_policy).new(name: 'other-policy', ingress_zones: ['public'], egress_zones: ['restricted'])

      provider_class.prefetch('other-policy' => policy)

      expect(policy.provider.exists?).to be false
    end

    it 'reports a built-in policy as absent when the catalog asks to remove it' do
      allow(provider_class).to receive(:execute_firewall_cmd).with(['--get-policies'], nil).and_return('any restricted policyx')
      policy = Puppet::Type.type(:firewalld_policy).new(name: 'restricted', ensure: :absent)

      provider_class.prefetch('restricted' => policy)

      expect(policy.provider.exists?).to be false
    end

    it 'still reports a built-in policy as present when it is managed' do
      allow(provider_class).to receive(:execute_firewall_cmd).with(['--get-policies'], nil).and_return('any restricted policyx')
      policy = Puppet::Type.type(:firewalld_policy).new(name: 'restricted', ingress_zones: ['public'], egress_zones: ['public'])

      provider_class.prefetch('restricted' => policy)

      expect(policy.provider.exists?).to be true
    end
  end

  describe '#exists?' do
    it 'relies on the prefetched property_hash rather than shelling out' do
      policy = Puppet::Type.type(:firewalld_policy).new(name: 'anytorestricted', ingress_zones: ['public'], egress_zones: ['restricted'])
      policy.provider.instance_variable_set(:@property_hash, ensure: :present)

      expect(policy.provider).not_to receive(:execute_firewall_cmd_policy)
      expect(policy.provider.exists?).to be true
    end

    it 'falls back to a live query when the resource was never prefetched' do
      policy = Puppet::Type.type(:firewalld_policy).new(name: 'anytorestricted', ingress_zones: ['public'], egress_zones: ['restricted'], ensure: :absent)

      expect(policy.provider).to receive(:execute_firewall_cmd_policy).with(['--get-policies'], nil).and_return('anytorestricted')
      expect(policy.provider.exists?).to be true
    end

    it 'returns false for a built-in policy requested as absent without shelling out' do
      policy = Puppet::Type.type(:firewalld_policy).new(name: 'any', ensure: :absent)

      expect(policy.provider).not_to receive(:execute_firewall_cmd_policy)
      expect(policy.provider.exists?).to be false
    end
  end

  it_behaves_like 'a noop-safe firewalld provider', provider_class do
    let(:noop_resource) do
      Puppet::Type.type(:firewalld_policy).new(
        name: 'noop',
        ingress_zones: ['public'],
        egress_zones: ['restricted'],
        ensure: :present,
      )
    end
  end

  describe 'property accessors' do
    let(:prov) { provider }

    before do
      allow(prov).to receive(:execute_firewall_cmd_policy).and_return(double(exitstatus: 0, chomp: '', split: []))
    end

    it 'returns the resource target when it matches firewalld, ignoring %% wrapping' do
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--get-target']).and_return("%%REJECT%%\n")
      resource[:target] = '%%REJECT%%'
      expect(prov.target).to eq('%%REJECT%%')
    end

    it 'returns the firewalld target when it differs from the resource' do
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--get-target']).and_return("ACCEPT\n")
      resource[:target] = 'DROP'
      expect(prov.target).to eq('ACCEPT')
    end

    it 'sets the target' do
      resource[:target] = 'ACCEPT'
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--set-target', 'ACCEPT'])
      prov.target = 'ACCEPT'
    end

    it 'reads ingress and egress zones' do
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--list-ingress-zones']).and_return("public\n")
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--list-egress-zones']).and_return("restricted\n")
      expect(prov.ingress_zones).to eq(['public'])
      expect(prov.egress_zones).to eq(['restricted'])
    end

    it 'returns an empty array when no ingress zones are set' do
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--list-ingress-zones']).and_return("\n")
      expect(prov.ingress_zones).to eq([])
    end

    it 'adds and removes ingress zones in separate calls' do
      allow(prov).to receive(:ingress_zones).and_return(['old'])
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--remove-ingress-zone', 'old'])
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--add-ingress-zone', 'public', '--add-ingress-zone', 'internal'])
      prov.ingress_zones = %w[public internal]
    end

    it 'makes no ingress zone changes when the zones already match' do
      allow(prov).to receive(:ingress_zones).and_return(['public'])
      expect(prov).not_to receive(:execute_firewall_cmd_policy)
      prov.ingress_zones = ['public']
    end

    it 'treats nil as an empty ingress zone list' do
      allow(prov).to receive(:ingress_zones).and_return(['public'])
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--remove-ingress-zone', 'public'])
      prov.ingress_zones = nil
    end

    it 'adds and removes egress zones in separate calls' do
      allow(prov).to receive(:egress_zones).and_return(['old'])
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--remove-egress-zone', 'old'])
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--add-egress-zone', 'restricted'])
      prov.egress_zones = ['restricted']
    end

    it 'makes no egress zone changes when the zones already match' do
      allow(prov).to receive(:egress_zones).and_return(['restricted'])
      expect(prov).not_to receive(:execute_firewall_cmd_policy)
      prov.egress_zones = ['restricted']
    end

    it 'treats nil as an empty egress zone list' do
      allow(prov).to receive(:egress_zones).and_return(['restricted'])
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--remove-egress-zone', 'restricted'])
      prov.egress_zones = nil
    end

    it 'reads and sets priority' do
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--get-priority']).and_return("100\n")
      expect(prov.priority).to eq('100')
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--set-priority', '50'])
      prov.priority = '50'
    end

    it 'reports masquerade as true when enabled' do
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--query-masquerade'], 'public2restricted', true, false).and_return("yes\n")
      expect(prov.masquerade).to eq(:true)
    end

    it 'reports masquerade as false when disabled' do
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--query-masquerade'], 'public2restricted', true, false).and_return("no\n")
      expect(prov.masquerade).to eq(:false)
    end

    it 'enables and disables masquerade' do
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--add-masquerade'])
      prov.masquerade = :true
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--remove-masquerade'])
      prov.masquerade = :false
    end

    it 'ignores an unrecognised masquerade value' do
      expect(prov).not_to receive(:execute_firewall_cmd_policy)
      prov.masquerade = :bogus
    end

    it 'reads icmp blocks sorted' do
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--list-icmp-blocks']).and_return("router-advertisement echo-request\n")
      expect(prov.icmp_blocks).to eq(%w[echo-request router-advertisement])
    end

    it 'adds and removes icmp blocks for an array' do
      allow(prov).to receive_messages(get_icmp_types: %w[echo-request redirect], get_icmp_blocks: ['redirect'])
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--remove-icmp-block', 'redirect'])
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--add-icmp-block', 'echo-request'])
      prov.icmp_blocks = ['echo-request']
    end

    it 'rejects an invalid icmp type in an array' do
      allow(prov).to receive_messages(get_icmp_types: ['echo-request'], get_icmp_blocks: [])
      expect { prov.icmp_blocks = ['bogus'] }.to raise_error(Puppet::Error, %r{not a valid icmp type})
    end

    it 'rejects a non-string element in an icmp array' do
      allow(prov).to receive_messages(get_icmp_types: ['echo-request'], get_icmp_blocks: [])
      expect { prov.icmp_blocks = [1] }.to raise_error(Puppet::Error, %r{must be a string or array})
    end

    it 'adds and removes icmp blocks for a single string' do
      allow(prov).to receive_messages(get_icmp_types: %w[echo-request redirect], get_icmp_blocks: ['redirect'])
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--remove-icmp-block', 'redirect'])
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--add-icmp-block', 'echo-request'])
      prov.icmp_blocks = 'echo-request'
    end

    it 'rejects an invalid icmp type given as a string' do
      allow(prov).to receive_messages(get_icmp_types: ['echo-request'], get_icmp_blocks: [])
      expect { prov.icmp_blocks = 'bogus' }.to raise_error(Puppet::Error, %r{not a valid icmp type})
    end

    it 'rejects an icmp_blocks value that is neither a string nor an array' do
      allow(prov).to receive(:get_icmp_types).and_return(['echo-request'])
      expect { prov.icmp_blocks = 42 }.to raise_error(Puppet::Error, %r{must be a string or array})
    end

    it 'collects rules, services and ports from permanent and runtime config' do
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--list-rich-rules']).and_return("rule a\n")
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--list-rich-rules'], 'public2restricted', false).and_return("rule a\nrule b\n")
      expect(prov.get_rules).to eq(['rule a', 'rule b'])

      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--list-services']).and_return("ssh\n")
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--list-services'], 'public2restricted', false).and_return("ssh dhcpv6\n")
      expect(prov.get_services).to eq(%w[ssh dhcpv6])

      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--list-ports']).and_return("443/tcp\n")
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--list-ports'], 'public2restricted', false).and_return("8080/udp\n")
      expect(prov.get_ports).to eq([{ 'port' => '443', 'protocol' => 'tcp' }, { 'port' => '8080', 'protocol' => 'udp' }])
    end

    it 'reads and writes description, short and icmp types' do
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--get-description'], 'public2restricted', true, false).and_return('desc')
      allow(prov).to receive(:execute_firewall_cmd_policy).with(['--get-short'], 'public2restricted', true, false).and_return('short')
      expect(prov.description).to eq('desc')
      expect(prov.short).to eq('short')

      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--set-description', 'new'], 'public2restricted', true, false)
      prov.description = 'new'
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--set-short', 'new'], 'public2restricted', true, false)
      prov.short = 'new'
    end

    it 'reloads firewall on flush' do
      expect(prov).to receive(:reload_firewall)
      prov.flush
    end
  end

  describe 'create' do
    it 'sets optional properties that are declared on the resource' do
      r = Puppet::Type.type(:firewalld_policy).new(
        name: 'full', ingress_zones: ['public'], egress_zones: ['restricted'], target: 'ACCEPT',
        priority: '10', icmp_blocks: ['echo-request'], description: 'd', short: 's', provider: described_class.name
      )
      p = r.provider
      allow(p).to receive(:execute_firewall_cmd_policy)
      expect(p).to receive(:target=).with('ACCEPT')
      expect(p).to receive(:ingress_zones=).with(['public'])
      expect(p).to receive(:egress_zones=).with(['restricted'])
      expect(p).to receive(:priority=).with('10')
      expect(p).to receive(:icmp_blocks=).with(['echo-request'])
      expect(p).to receive(:description=).with('d')
      expect(p).to receive(:short=).with('s')
      p.create
    end

    it 'skips optional properties that are not declared' do
      r = Puppet::Type.type(:firewalld_policy).new(
        name: 'bare', ingress_zones: ['public'], egress_zones: ['restricted'], provider: described_class.name,
      )
      p = r.provider
      allow(p).to receive_messages(execute_firewall_cmd_policy: double(exitstatus: 0, chomp: '', split: []), ingress_zones: [], egress_zones: [])
      expect(p).to receive(:priority=).with('-1')
      expect(p).not_to receive(:icmp_blocks=)
      expect(p).not_to receive(:description=)
      expect(p).not_to receive(:short=)
      p.create
    end
  end

  describe 'destroy' do
    it 'deletes the policy' do
      expect(provider).to receive(:execute_firewall_cmd_policy).with(['--delete-policy', 'public2restricted'], nil)
      provider.destroy
    end
  end
end
