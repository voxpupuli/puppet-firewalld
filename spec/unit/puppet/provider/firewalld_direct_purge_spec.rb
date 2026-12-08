# frozen_string_literal: true

require 'spec_helper'

provider_class = Puppet::Type.type(:firewalld_direct_purge).provider(:firewall_cmd)

describe provider_class do
  describe '#get_instances_of' do
    it 'returns an empty array without calling firewall-cmd when firewalld is not available' do
      resource = Puppet::Type.type(:firewalld_direct_purge).new(name: 'chain')
      provider = resource.provider

      allow(provider).to receive(:available?).and_return(false)
      expect(provider).not_to receive(:execute_firewall_cmd)
      expect(provider.get_instances_of(:chain)).to eq([])
    end
  end

  describe 'get_instances_of' do
    let(:resource) { Puppet::Type.type(:firewalld_direct_purge).new(name: 'chain') }
    let(:prov) { resource.provider }

    before do
      allow(prov).to receive(:available?).and_return(true)
    end

    it 'rejects an unknown instance type' do
      expect { prov.get_instances_of(:bogus) }.to raise_error(Puppet::Error, %r{Unknown type bogus})
    end

    it 'merges permanent and runtime direct instances without duplicates' do
      allow(prov).to receive(:execute_firewall_cmd).with(['--direct', '--get-all-chains'], nil).and_return("ipv4 filter A\n")
      allow(prov).to receive(:execute_firewall_cmd).with(['--direct', '--get-all-chains'], nil, false).and_return("ipv4 filter A\nipv4 filter B\n")
      expect(prov.get_instances_of(:chain)).to eq(['ipv4 filter A', 'ipv4 filter B'])
    end
  end

  describe 'purge_resources' do
    let(:resource) { Puppet::Type.type(:firewalld_direct_purge).new(name: 'rule') }
    let(:prov) { resource.provider }

    it 'removes a direct rule with its arguments' do
      expect(prov).to receive(:execute_firewall_cmd).with(['--direct', '--remove-rule', %w[ipv4 filter INPUT 0 -j ACCEPT]], nil)
      prov.purge_resources(:rule, ['ipv4', 'filter', 'INPUT', '0', '-j', 'ACCEPT'])
    end

    it 'rejects an unknown instance type' do
      expect { prov.purge_resources(:bogus, []) }.to raise_error(Puppet::Error, %r{Unknown type bogus})
    end
  end
end
