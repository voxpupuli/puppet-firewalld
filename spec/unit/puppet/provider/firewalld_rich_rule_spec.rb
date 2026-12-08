# frozen_string_literal: true

require 'spec_helper'

provider_class = Puppet::Type.type(:firewalld_rich_rule).provider(:firewall_cmd)

describe provider_class do
  let(:resource) do
    @resource = Puppet::Type.type(:firewalld_rich_rule).new(
      ensure: :present,
      name: 'Accept ssh from barny',
      zone: 'restricted',
      service: 'ssh',
      source: '192.168.1.2/32',
      action: 'accept',
      provider: described_class.name,
    )
  end
  let(:provider) { resource.provider }

  before do
    allow(provider).to receive(:execute_firewall_cmd).and_return(double(exitstatus: 0))
    allow(provider).to receive(:execute_firewall_cmd).with(['--list-interfaces']).and_return(double(exitstatus: 0, chomp: ''))
  end

  describe 'when creating' do
    context 'with basic parameters' do
      it 'builds the rich rule' do
        expect(resource).to receive(:[]).with(:priority).and_return(nil)
        expect(resource).to receive(:[]).with(:source).and_return('192.168.1.2/32').at_least(:once)
        expect(resource).to receive(:[]).with(:service).and_return('ssh').at_least(:once)
        expect(resource).to receive(:[]).with('family').and_return('ipv4').at_least(:once)
        expect(resource).to receive(:[]).with(:dest).and_return(nil)
        expect(resource).to receive(:[]).with(:port).and_return(nil)
        expect(resource).to receive(:[]).with(:protocol).and_return(nil)
        expect(resource).to receive(:[]).with(:icmp_block).and_return(nil)
        expect(resource).to receive(:[]).with(:icmp_type).and_return(nil)
        expect(resource).to receive(:[]).with(:masquerade).and_return(nil)
        expect(resource).to receive(:[]).with(:forward_port).and_return(nil)
        expect(resource).to receive(:[]).with(:log).and_return(nil)
        expect(resource).to receive(:[]).with(:audit).and_return(nil)
        expect(resource).to receive(:[]).with(:raw_rule).and_return(nil)
        expect(resource).to receive(:[]).with(:action).and_return('accept')
        expect(provider.build_rich_rule).to eq('rule family="ipv4" source service name="ssh" accept')
      end
    end

    context 'with reject type' do
      it 'builds the rich rule' do
        expect(resource).to receive(:[]).with(:priority).and_return(nil)
        expect(resource).to receive(:[]).with(:source).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:service).and_return('ssh').at_least(:once)
        expect(resource).to receive(:[]).with('family').and_return('ipv4').at_least(:once)
        expect(resource).to receive(:[]).with(:dest).and_return('address' => '192.168.0.1/32')
        expect(resource).to receive(:[]).with(:port).and_return(nil)
        expect(resource).to receive(:[]).with(:protocol).and_return(nil)
        expect(resource).to receive(:[]).with(:icmp_block).and_return(nil)
        expect(resource).to receive(:[]).with(:icmp_type).and_return(nil)
        expect(resource).to receive(:[]).with(:masquerade).and_return(nil)
        expect(resource).to receive(:[]).with(:forward_port).and_return(nil)
        expect(resource).to receive(:[]).with(:log).and_return(nil)
        expect(resource).to receive(:[]).with(:audit).and_return(nil)
        expect(resource).to receive(:[]).with(:raw_rule).and_return(nil)
        expect(resource).to receive(:[]).with(:action).and_return('action' => 'reject', 'type' => 'icmp-admin-prohibited')
        expect(provider.build_rich_rule).to eq('rule family="ipv4" destination address="192.168.0.1/32" service name="ssh" reject type="icmp-admin-prohibited"')
      end
    end

    context 'with priority' do
      it 'builds the rich rule' do
        expect(resource).to receive(:[]).with(:priority).and_return(1200)
        expect(resource).to receive(:[]).with(:source).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:service).and_return('ssh').at_least(:once)
        expect(resource).to receive(:[]).with('family').and_return('ipv4').at_least(:once)
        expect(resource).to receive(:[]).with(:dest).and_return('address' => '192.168.0.1/32')
        expect(resource).to receive(:[]).with(:port).and_return(nil)
        expect(resource).to receive(:[]).with(:protocol).and_return(nil)
        expect(resource).to receive(:[]).with(:icmp_block).and_return(nil)
        expect(resource).to receive(:[]).with(:icmp_type).and_return(nil)
        expect(resource).to receive(:[]).with(:masquerade).and_return(nil)
        expect(resource).to receive(:[]).with(:forward_port).and_return(nil)
        expect(resource).to receive(:[]).with(:log).and_return(nil)
        expect(resource).to receive(:[]).with(:audit).and_return(nil)
        expect(resource).to receive(:[]).with(:raw_rule).and_return(nil)
        expect(resource).to receive(:[]).with(:action).and_return('action' => 'reject', 'type' => 'icmp-admin-prohibited')
        expect(provider.build_rich_rule).to eq('rule priority="1200" family="ipv4" destination address="192.168.0.1/32" service name="ssh" reject type="icmp-admin-prohibited"')
      end

      # Regression test: firewalld's own Rich_Rule.__str__ serializes fields
      # in the order rule [priority] [family] [source] [destination]
      # [element] [log] [audit] [action]. If priority is built before family
      # here, the string this module generates will never byte-for-byte
      # match what `--list-rich-rules`/`--list-all-zones` reports back,
      # silently breaking exact-string comparisons such as
      # firewalld_zone's purge_rich_rules.
      it 'places priority before family to match firewalld canonical ordering' do
        expect(resource).to receive(:[]).with(:priority).and_return(1200)
        expect(resource).to receive(:[]).with(:source).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:service).and_return('ssh').at_least(:once)
        expect(resource).to receive(:[]).with('family').and_return('ipv4').at_least(:once)
        expect(resource).to receive(:[]).with(:dest).and_return(nil)
        expect(resource).to receive(:[]).with(:port).and_return(nil)
        expect(resource).to receive(:[]).with(:protocol).and_return(nil)
        expect(resource).to receive(:[]).with(:icmp_block).and_return(nil)
        expect(resource).to receive(:[]).with(:icmp_type).and_return(nil)
        expect(resource).to receive(:[]).with(:masquerade).and_return(nil)
        expect(resource).to receive(:[]).with(:forward_port).and_return(nil)
        expect(resource).to receive(:[]).with(:log).and_return(nil)
        expect(resource).to receive(:[]).with(:audit).and_return(nil)
        expect(resource).to receive(:[]).with(:raw_rule).and_return(nil)
        expect(resource).to receive(:[]).with(:action).and_return('accept')

        rule = provider.build_rich_rule
        expect(rule.index('priority')).to be < rule.index('family')
      end
    end
  end

  describe 'rule string edge cases' do
    # Each expected string was verified against firewalld's own
    # Rich_Rule parser/serializer (firewall.core.rich). A mismatch means
    # purge_rich_rules would treat a managed rule as unmanaged.
    def rule_for(attrs)
      Puppet::Type.type(:firewalld_rich_rule).new({ name: 'edge', zone: 'public' }.merge(attrs)).provider.build_rich_rule
    end

    it 'emits NOT for an inverted source' do
      expect(rule_for(source: { 'address' => '10.1.1.0/24', 'invert' => true }, service: 'http', action: 'drop'))
        .to eq('rule family="ipv4" source NOT address="10.1.1.0/24" service name="http" drop')
    end

    it 'emits a bare log element when log is true' do
      expect(rule_for(source: '10.2.0.0/16', service: 'ssh', log: true, action: 'accept'))
        .to eq('rule family="ipv4" source address="10.2.0.0/16" service name="ssh" log accept')
    end

    it 'emits prefix and level for a log hash' do
      expect(rule_for(source: '10.2.0.0/16', service: 'ssh', log: { 'prefix' => 'ssh', 'level' => 'info' }, action: 'accept'))
        .to eq('rule family="ipv4" source address="10.2.0.0/16" service name="ssh" log prefix="ssh" level="info" accept')
    end

    it 'emits audit before the action' do
      expect(rule_for(source: '10.5.0.0/16', service: 'ssh', audit: true, action: 'accept'))
        .to eq('rule family="ipv4" source address="10.5.0.0/16" service name="ssh" audit accept')
    end

    it 'emits icmp-type elements' do
      expect(rule_for(source: '10.3.0.0/16', icmp_type: 'echo-request', action: 'accept'))
        .to eq('rule family="ipv4" source address="10.3.0.0/16" icmp-type name="echo-request" accept')
    end

    it 'emits protocol elements' do
      expect(rule_for(protocol: 'esp', action: 'accept'))
        .to eq('rule family="ipv4" protocol value="esp" accept')
    end

    it 'emits a negative priority on an ipv6 rule' do
      expect(rule_for(family: 'ipv6', priority: '-5', source: '2001:db8::/32', service: 'https', action: 'accept'))
        .to eq('rule priority="-5" family="ipv6" source address="2001:db8::/32" service name="https" accept')
    end

    it 'emits an ipset source with a port element and priority' do
      expect(rule_for(source: { 'ipset' => 'fnal_4' }, port: { 'port' => '22', 'protocol' => 'tcp' }, priority: '111', action: 'accept'))
        .to eq('rule priority="111" family="ipv4" source ipset="fnal_4" port port="22" protocol="tcp" accept')
    end

    it 'returns raw_rule unchanged' do
      raw = 'rule family="ipv4" source address="10.0.0.1/32" accept'
      expect(rule_for(raw_rule: raw)).to eq(raw)
    end
  end

  describe 'create, destroy and exists? dispatch' do
    let(:zone_resource) { Puppet::Type.type(:firewalld_rich_rule).new(name: 'z', zone: 'public', service: 'ssh', action: 'accept', provider: 'firewall_cmd') }
    let(:policy_resource) { Puppet::Type.type(:firewalld_rich_rule).new(name: 'p', policy: 'anytorestricted', service: 'ssh', action: 'accept', provider: 'firewall_cmd') }

    it 'adds a rule to a zone' do
      prov = zone_resource.provider
      expect(prov).to receive(:execute_firewall_cmd).with(['--add-rich-rule', 'rule family="ipv4" service name="ssh" accept'])
      prov.create
    end

    it 'adds a rule to a policy' do
      prov = policy_resource.provider
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--add-rich-rule', 'rule family="ipv4" service name="ssh" accept'])
      prov.create
    end

    it 'removes a rule from a zone' do
      prov = zone_resource.provider
      expect(prov).to receive(:execute_firewall_cmd).with(['--remove-rich-rule', 'rule family="ipv4" service name="ssh" accept'])
      prov.destroy
    end

    it 'removes a rule from a policy' do
      prov = policy_resource.provider
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--remove-rich-rule', 'rule family="ipv4" service name="ssh" accept'])
      prov.destroy
    end

    it 'queries a policy-bound rule through the policy' do
      prov = policy_resource.provider
      allow(prov).to receive(:available?).and_return(true)
      expect(prov).to receive(:execute_firewall_cmd_policy).with(['--query-rich-rule', 'rule family="ipv4" service name="ssh" accept'], 'anytorestricted', true, false).and_return(double(exitstatus: 1))
      expect(prov.exists?).to be false
    end

    it 'skips the query when firewalld is unavailable' do
      prov = zone_resource.provider
      allow(prov).to receive(:available?).and_return(false)
      expect(prov).not_to receive(:execute_firewall_cmd)
      expect(prov.exists?).to be false
    end
  end

  describe 'rule element and priority rendering' do
    def rule_for(attrs)
      Puppet::Type.type(:firewalld_rich_rule).new({ name: 'edge', zone: 'public' }.merge(attrs)).provider.build_rich_rule
    end

    it 'renders an icmp-block element' do
      expect(rule_for(icmp_block: 'echo-request', source: '10.0.0.0/8'))
        .to eq('rule family="ipv4" source address="10.0.0.0/8" icmp-block name="echo-request"')
    end

    it 'renders priority only when it is set' do
      expect(rule_for(source: '10.0.0.0/8', service: 'ssh', action: 'accept')).not_to include('priority')
    end
  end
end
