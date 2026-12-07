# frozen_string_literal: true

require 'spec_helper'
require 'rspec/mocks'
RSpec.configure { |c| c.mock_with :rspec }

describe Puppet::Type.type(:firewalld_ipset) do
  before do
    allow_any_instance_of(Puppet::Provider::Firewalld).to receive(:state).and_return(true)
  end

  describe 'type' do
    describe 'when validating attributes' do
      %i[name type options manage_entries].each do |param|
        it "has a #{param} parameter" do
          expect(described_class.attrtype(param)).to eq(:param)
        end
      end

      %i[entries family hashsize maxelem timeout].each do |prop|
        it "has a #{prop} property" do
          expect(described_class.attrtype(prop)).to eq(:property)
        end
      end
    end

    describe 'when validating attribute values' do
      describe 'hashsize' do
        [128, 256, 512, 1024, '1024'].each do |value|
          it "supports #{value} as a value to hashsize" do
            expect { described_class.new(name: 'test', hashsize: value) }.not_to raise_error
          end
        end
        ['foo', '3.5'].each do |value|
          it "does not support #{value} as a value to hashsize" do
            expect { described_class.new(name: 'test', hashsize: value) }.to raise_error(Puppet::Error, %r{hashsize must be an integer})
          end
        end
        [0, '0', -1, '-1'].each do |value|
          it "does not support #{value} as a value to hashsize" do
            expect { described_class.new(name: 'test', hashsize: value) }.to raise_error(Puppet::Error, %r{hashsize must be a positive integer})
          end
        end
        [5, 41, '99'].each do |value|
          it "does not support #{value} as a value to hashsize" do
            expect { described_class.new(name: 'test', hashsize: value) }.to raise_error(Puppet::Error, %r{hashsize must be a power of 2})
          end
        end
      end

      describe 'maxelem' do
        [2048, '3000', 65_536].each do |value|
          it "supports #{value} as a value to maxelem" do
            expect { described_class.new(name: 'test', maxelem: value) }.not_to raise_error
          end
        end
        [0, 'foo', '3.5', -1, 0.6, '-1000.3'].each do |value|
          it "does not support #{value} as a value to maxelem" do
            expect { described_class.new(name: 'test', maxelem: value) }.to raise_error(Puppet::Error, %r{Invalid value})
          end
        end
      end

      describe 'timeout' do
        [0, '0', 60, 3600, '2147483'].each do |value|
          it "supports #{value} as a value to timeout" do
            expect { described_class.new(name: 'test', timeout: value) }.not_to raise_error
          end
        end
        ['foo', '3.5', -1, 0.6, '-1000.3'].each do |value|
          it "does not support #{value} as a value to timeout" do
            expect { described_class.new(name: 'test', timeout: value) }.to raise_error(Puppet::Error, %r{Invalid value})
          end
        end
      end
    end

    it 'raises an error if wrong name' do
      expect do
        described_class.new(
          name: 'white black',
          type: 'hash:net',
        )
      end.to raise_error(%r{IPset name must be a word with no spaces})
    end

    it 'accept - in name' do
      expect do
        described_class.new(
          name: 'white-blue',
          type: 'hash:net',
        )
      end.not_to raise_error
    end

    it 'accept . in name' do
      expect do
        described_class.new(
          name: 'white.blue',
          type: 'hash:net',
        )
      end.not_to raise_error
    end
  end

  ## Provider tests for the firewalld_zone type
  #
  describe 'provider' do
    let(:resource) do
      described_class.new(
        name: 'whitelist',
        entries: ['192.168.2.2', '10.72.1.100'],
      )
    end
    let(:provider) do
      resource.provider
    end

    it 'creates' do
      expect(provider).to receive(:execute_firewall_cmd).with(['--new-ipset=whitelist', '--type=hash:ip'], nil)
      expect(provider).to receive(:execute_firewall_cmd).with(['--ipset=whitelist', '--add-entry', '192.168.2.2', '--add-entry', '10.72.1.100'], nil)
      provider.create
    end

    it 'removes' do
      expect(provider).to receive(:execute_firewall_cmd).with(['--delete-ipset=whitelist'], nil)
      provider.destroy
    end

    it 'sets entries' do
      expect(provider).to receive(:entries).and_return([])
      expect(provider).to receive(:execute_firewall_cmd).with(['--ipset=whitelist', '--add-entry', '192.168.2.2', '--add-entry', '10.72.1.100'], nil)
      provider.entries = ['192.168.2.2', '10.72.1.100']
    end

    it 'removes unconfigured entries' do
      expect(provider).to receive(:entries).and_return(['10.9.9.9', '10.8.8.8', '10.72.1.100'])
      expect(provider).to receive(:execute_firewall_cmd).with(['--ipset=whitelist', '--remove-entry', '10.9.9.9', '--remove-entry', '10.8.8.8'], nil)
      expect(provider).to receive(:execute_firewall_cmd).with(['--ipset=whitelist', '--add-entry', '192.168.2.2'], nil)
      provider.entries = ['192.168.2.2', '10.72.1.100']
    end
  end

  context 'change in ipset members' do
    let(:resource) do
      Puppet::Type.type(:firewalld_ipset).new(
        name: 'white',
        type: 'hash:net',
        entries: ['8.8.8.8/32', '9.9.9.9'],
      )
    end

    it 'removes /32 in set members' do
      expect(resource[:entries]).to eq ['8.8.8.8', '9.9.9.9']
    end
  end

  context 'validation when not managing ipset entries' do
    it 'raises an error if wrong type' do
      expect do
        Puppet::Type.type(:firewalld_ipset).new(
          name: 'white',
          type: 'hash:net',
          manage_entries: false,
          entries: ['8.8.8.8/32', '9.9.9.9'],
        )
      end.to raise_error(%r{Ipset should not declare entries if it doesn't manage entries})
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
      resource = described_class.new(name: 'test', hashsize: 128)
      @catalog.add_resource(resource)

      expect(resource.autorequire.map { |rp| rp.source.to_s }).to include('Service[firewalld]')
    end
    # rubocop:enable RSpec/InstanceVariable
  end

  context 'options and entries' do
    it 'rejects options that are not a hash' do
      expect { described_class.new(name: 'test', options: 'family=inet') }.to raise_error(Puppet::Error, %r{options must be a hash})
    end

    it 'accepts options given as a hash' do
      expect(described_class.new(name: 'test', options: { 'family' => 'inet6' })[:options]).to eq('family' => 'inet6')
    end

    it 'strips the /32 suffix from ipv4 entries' do
      resource = described_class.new(name: 'test', entries: ['10.0.0.1/32', '10.0.0.2'])
      expect(resource[:entries]).to eq(['10.0.0.1', '10.0.0.2'])
    end

    it 'strips the /128 suffix from ipv6 entries' do
      resource = described_class.new(name: 'test', entries: ['2001:db8::1/128'])
      expect(resource[:entries]).to eq(['2001:db8::1'])
    end

    it 'leaves other network entries unchanged' do
      resource = described_class.new(name: 'test', entries: ['10.0.0.0/24'])
      expect(resource[:entries]).to eq(['10.0.0.0/24'])
    end

    it 'treats entries as in sync when the sets match regardless of order' do
      resource = described_class.new(name: 'test', entries: %w[b a])
      expect(resource.property(:entries).insync?(%w[a b])).to be true
    end

    it 'treats entries as out of sync when the sets differ' do
      resource = described_class.new(name: 'test', entries: %w[a b])
      expect(resource.property(:entries).insync?(%w[a])).to be false
    end

    it 'describes only additions when keep_in_sync is not set' do
      resource = described_class.new(name: 'test', entries: ['a'])
      message = resource.property(:entries).change_to_s(%w[old], %w[a])
      expect(message).to include('adding in ipset entries')
      expect(message).not_to include('removing entries')
    end
  end
end
