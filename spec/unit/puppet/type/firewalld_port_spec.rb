# frozen_string_literal: true

require 'spec_helper'
require 'rspec/mocks'
RSpec.configure { |c| c.mock_with :rspec }

describe Puppet::Type.type(:firewalld_port) do
  before do
    allow_any_instance_of(Puppet::Provider::Firewalld).to receive(:state).and_return(true)
  end

  context 'with no params' do
    describe 'when validating attributes' do
      %i[name zone port protocol].each do |param|
        it "has a #{param} parameter" do
          expect(described_class.attrtype(param)).to eq(:param)
        end
      end
    end

    describe 'namevar validation' do
      it 'has :name as its namevar' do
        expect(described_class.key_attributes).to eq([:name])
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
      resource = described_class.new(name: 'test', port: 1234, zone: 'test')
      @catalog.add_resource(resource)

      expect(resource.autorequire.map { |rp| rp.source.to_s }).to include('Service[firewalld]')
    end
    # rubocop:enable RSpec/InstanceVariable
  end

  context 'ensure transitions' do
    let(:catalog) { Puppet::Resource::Catalog.new }
    let(:resource) { described_class.new(name: 'z-8080', port: '8080', protocol: 'tcp', zone: 'public') }

    before do
      catalog.add_resource(resource)
    end

    it 'calls create when ensure moves to present' do
      expect(resource.provider).to receive(:create)
      resource.property(:ensure).set(:present)
    end

    it 'calls destroy when ensure moves to absent' do
      expect(resource.provider).to receive(:destroy)
      resource.property(:ensure).set(:absent)
    end
  end
end
