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

  describe 'empty optional attributes' do
    def rule_for(attrs)
      Puppet::Type.type(:firewalld_rich_rule).new({ name: 'edge', zone: 'public' }.merge(attrs)).provider.build_rich_rule
    end

    # Regression: an empty to_addr used to render as to-addr="", which
    # firewalld rejects with INVALID_RULE. Empty optional attributes must be
    # omitted, matching firewalld's own serializer.
    it 'omits an empty to-addr on a forward-port' do
      expect(rule_for(source: '10.4.0.0/16', forward_port: { 'port' => '80', 'protocol' => 'tcp', 'to_port' => '8080', 'to_addr' => '' }))
        .to eq('rule family="ipv4" source address="10.4.0.0/16" forward-port port="80" protocol="tcp" to-port="8080"')
    end

    it 'omits an empty to-port on a forward-port' do
      expect(rule_for(source: '10.4.0.0/16', forward_port: { 'port' => '80', 'protocol' => 'tcp', 'to_port' => '', 'to_addr' => '192.0.2.10' }))
        .to eq('rule family="ipv4" source address="10.4.0.0/16" forward-port port="80" protocol="tcp" to-addr="192.0.2.10"')
    end

    it 'omits an empty log prefix' do
      expect(rule_for(source: '10.2.0.0/16', service: 'ssh', log: { 'prefix' => '', 'level' => 'info' }, action: 'accept'))
        .to eq('rule family="ipv4" source address="10.2.0.0/16" service name="ssh" log level="info" accept')
    end
  end
end
