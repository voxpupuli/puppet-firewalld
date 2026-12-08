# frozen_string_literal: true

require 'spec_helper'

describe Puppet::Type.type(:firewalld_direct_purge) do
  describe 'type' do
    it 'has a name parameter' do
      expect(described_class.attrtype(:name)).to eq(:param)
    end

    it 'has a purge parameter' do
      expect(described_class.attrtype(:purge)).to eq(:param)
    end

    it 'has an ensure property' do
      expect(described_class.attrtype(:ensure)).to eq(:property)
    end
  end

  describe 'validation' do
    %w[chain passthrough rule].each do |kind|
      it "accepts #{kind} as a name" do
        expect { described_class.new(name: kind) }.not_to raise_error
      end
    end

    it 'rejects an unknown name' do
      expect { described_class.new(name: 'bogus') }.to raise_error(Puppet::Error)
    end

    it 'defaults purge to true' do
      expect(described_class.new(name: 'chain')[:purge]).to eq(:true)
    end

    it 'accepts purge set to false' do
      expect(described_class.new(name: 'chain', purge: false)[:purge]).to eq(:false)
    end
  end

  describe 'purge selection' do
    let(:catalog) { Puppet::Resource::Catalog.new }
    let(:chain) { described_class.new(name: 'chain') }
    let(:provider) { chain.provider }

    before do
      allow(Puppet::Provider::Firewalld).to receive(:available?).and_return(true)
      catalog.add_resource(chain)
    end

    it 'purges every direct chain when no direct chain is managed' do
      allow(provider).to receive(:get_instances_of).with(:chain).and_return(['ipv4 filter OLD'])
      expect(provider).to receive(:purge_resources).with(:chain, %w[ipv4 filter OLD])
      chain.generate
    end

    it 'does not purge a direct chain that is managed by Puppet' do
      managed = Puppet::Type.type(:firewalld_direct_chain).new(name: 'MANAGED', inet_protocol: 'ipv4', table: 'filter')
      catalog.add_resource(managed)
      allow(provider).to receive(:get_instances_of).with(:chain).and_return(['ipv4 filter MANAGED'])
      expect(provider).not_to receive(:purge_resources)
      chain.generate
    end

    it 'does not purge anything when firewalld is not available' do
      allow(Puppet::Provider::Firewalld).to receive(:available?).and_return(false)
      expect(provider).not_to receive(:get_instances_of)
      chain.generate
    end

    it 'records purgable instances but does not call provider in noop mode' do
      noop = described_class.new(name: 'chain', noop: true)
      Puppet::Resource::Catalog.new.add_resource(noop)
      allow(noop.provider).to receive(:get_instances_of).with(:chain).and_return(['ipv4 filter OLD'])
      expect(noop.provider).not_to receive(:purge_resources)
      noop.generate
      expect(noop.purge?).to be true
    end
  end

  describe 'retrieve' do
    it 'reports purgable when the purge list is non-empty' do
      resource = described_class.new(name: 'chain')
      resource.instance_variable_set(:@purge_resources, ['x'])
      expect(resource.property(:ensure).retrieve).to eq(:purgable)
    end

    it 'reports purged when generate found nothing to purge' do
      resource = described_class.new(name: 'chain')
      allow(Puppet::Provider::Firewalld).to receive(:available?).and_return(false)
      resource.generate
      expect(resource.property(:ensure).retrieve).to eq(:purged)
    end
  end

  describe 'generate_raw matching' do
    let(:catalog) { Puppet::Resource::Catalog.new }

    before do
      allow(Puppet::Provider::Firewalld).to receive(:available?).and_return(true)
    end

    it 'does not purge a passthrough that matches a managed passthrough' do
      passthrough = Puppet::Type.type(:firewalld_direct_passthrough).new(name: 'pt', inet_protocol: 'ipv4', args: ['-t', 'nat'])
      allow(passthrough.provider).to receive(:generate_raw).and_return(['ipv4', '-t', 'nat'])
      catalog.add_resource(passthrough)
      purge = described_class.new(name: 'passthrough')
      catalog.add_resource(purge)
      allow(purge.provider).to receive(:get_instances_of).with(:passthrough).and_return(['ipv4 -t nat'])
      expect(purge.provider).not_to receive(:purge_resources)
      purge.generate
    end

    it 'purges a rule when no managed rule matches it' do
      purge = described_class.new(name: 'rule')
      catalog.add_resource(purge)
      allow(purge.provider).to receive(:get_instances_of).with(:rule).and_return(['ipv4 filter INPUT 0 -j ACCEPT'])
      expect(purge.provider).to receive(:purge_resources).with(:rule, ['ipv4', 'filter', 'INPUT', '0', '-j', 'ACCEPT'])
      purge.generate
    end

    it 'raises when a managed resource cannot generate its raw form' do
      chain = Puppet::Type.type(:firewalld_direct_chain).new(name: 'c', inet_protocol: 'ipv4', table: 'filter')
      allow(chain.provider).to receive(:respond_to?).and_call_original
      allow(chain.provider).to receive(:respond_to?).with(:generate_raw).and_return(false)
      catalog.add_resource(chain)
      purge = described_class.new(name: 'chain')
      catalog.add_resource(purge)
      expect { purge.generate }.to raise_error(Puppet::Error, %r{doesn't support generate_raw})
    end
  end
end
