# frozen_string_literal: true

require 'spec_helper'

describe Puppet::Type.type(:firewalld_custom_service) do
  let(:catalog) { Puppet::Resource::Catalog.new }

  before do
    allow_any_instance_of(described_class).to receive(:catalog).and_return(catalog)
    allow_any_instance_of(Puppet::Provider::Firewalld).to receive(:state).and_return(true)
  end

  context ':name validation' do
    it 'has :name as its namevar' do
      expect(described_class.key_attributes).to eq([:name])
    end

    it 'accepts valid names' do
      resource = described_class.new(name: 'test_test')
      expect(resource[:name]).to eq('test_test')
    end
  end

  context ':short validation' do
    it 'accepts a valid short name' do
      short = 'Short Name'

      resource = described_class.new(
        name: 'test',
        short: short,
      )

      expect(resource[:short]).to eq(short)
    end

    it 'rejects an invalid short name' do
      short = ''

      expect do
        described_class.new(
          name: 'test',
          short: short,
        )
      end.to raise_error(%r{Valid values match})
    end
  end

  context ':description validation' do
    it 'accepts a valid description' do
      description = 'This is a description'

      resource = described_class.new(
        name: 'test',
        description: description,
      )

      expect(resource[:description]).to eq(description)
    end

    it 'rejects an invalid description' do
      description = ''

      expect do
        described_class.new(
          name: 'test',
          description: description,
        )
      end.to raise_error(%r{Valid values match})
    end
  end

  context ':ports validation' do
    valid_ports = [
      '1234-4567/tcp',
      '1234:4567/tcp',
      '1234/udp',
      '1234/sctp',
      '1234/dccp',
      '9169/tcp',
      '1/tcp',
      '65535/tcp',
      'tcp',
      { 'protocol' => 'tcp' },
      { 'port' => '1234:4567', 'protocol' => 'tcp' },
      { 'port' => 1234, 'protocol' => 'tcp' },
      { 'port' => 1234, 'protocol' => 'udp' },
      { 'port' => 1234, 'protocol' => 'sctp' },
      { 'port' => 1234, 'protocol' => 'dccp' },
      [
        '1234/tcp',
        { 'port' => 1234, 'protocol' => 'udp' },
        { 'port' => '1234', 'protocol' => 'sctp' },
        { 'port' => 1234, 'protocol' => 'dccp' },
      ],
    ]

    invalid_ports = [
      'bob/tcp',
      '/tcp',
      { 'port' => 1234 },
      [
        '1234/tcp',
        { 'port' => 1234, 'protocol' => 'udp' },
        { 'port' => '1234', 'protocol' => 'sctp' },
        { 'port' => 'bob', 'protocol' => 'dccp' },
      ],
    ]

    out_of_range_ports = [
      '0-100/tcp',
      '1-65536/tcp',
      '0/tcp',
      '96758/tcp',
    ]

    invalid_protocols = [
      '1234/bob',
      { 'port' => 1234, 'protocol' => 'bob' },
    ]

    valid_ports.each do |port|
      it "accepts port '#{port}'" do
        expect do
          described_class.new(
            name: 'test',
            ports: port,
          )
        end.not_to raise_error
      end
    end

    invalid_ports.each do |port|
      it "rejects port '#{port}'" do
        expect do
          described_class.new(
            name: 'test',
            ports: port,
          )
        end.to raise_error(%r{(Ports must match|must specify a protocol)})
      end
    end

    out_of_range_ports.each do |port|
      it "rejects port '#{port}'" do
        expect do
          described_class.new(
            name: 'test',
            ports: port,
          )
        end.to raise_error(%r{Ports must be between})
      end
    end

    invalid_protocols.each do |protocol|
      it "rejects protocol'#{protocol}'" do
        expect do
          described_class.new(
            name: 'test',
            ports: protocol,
          )
        end.to raise_error(%r{protocol must be one of})
      end
    end
  end

  context ':protocols validation' do
    it 'accepts valid protocols' do
      protocols = ['thing', 'other-thing', 'stuff', '@@bob']

      resource = described_class.new(
        name: 'test',
        protocols: protocols,
      )

      expect(resource[:protocols]).to eq(protocols)
    end

    context 'invalid protocols' do
      protocols = [
        '',
        '#foo',
        'foo bar',
      ]

      protocols.each do |protocol|
        it "rejects #{protocol}" do
          expect do
            described_class.new(
              name: 'test',
              protocols: protocol,
            )
          end.to raise_error(%r{Valid values match})
        end
      end
    end
  end

  context ':modules validation' do
    it 'accepts valid modules' do
      modules = %w[nf_conntrack_ftp thing other_thing new-thing]
      expected_modules = %w[ftp thing other_thing new-thing]

      resource = described_class.new(
        name: 'test',
        modules: modules,
      )

      expect(resource[:modules]).to eq(expected_modules)
    end

    context 'invalid modules' do
      modules = [
        '',
        '#foo',
        'foo bar',
      ]

      modules.each do |mod|
        it "rejects #{mod}" do
          expect do
            described_class.new(
              name: 'test',
              modules: mod,
            )
          end.to raise_error(%r{Valid values match})
        end
      end
    end
  end

  context ':ipv4_destination validation' do
    context 'valid destinations' do
      valid_destinations = [
        '1.2.3.4/5',
        '2.3.4.5',
      ]

      valid_destinations.each do |destination|
        it "accepts #{destination}" do
          resource = described_class.new(
            name: 'test',
            ipv4_destination: destination,
          )

          expect(resource[:ipv4_destination]).to eq(destination)
        end
      end
    end

    context 'invalid destinations' do
      invalid_destinations = [
        '',
        '1.2.3.4/bob',
        '::1/alice',
        'stuff/24',
        '::1/128',
      ]

      invalid_destinations.each do |destination|
        it "rejects #{destination}" do
          expect do
            described_class.new(
              name: 'test',
              ipv4_destination: destination,
            )
          end.to raise_error(%r{(invalid address|not an IPv4)})
        end
      end
    end
  end

  context ':ipv6_destination validation' do
    context 'valid destinations' do
      valid_destinations = [
        '::1/128',
        '::1',
      ]

      valid_destinations.each do |destination|
        it "accepts #{destination}" do
          resource = described_class.new(
            name: 'test',
            ipv6_destination: destination,
          )

          expect(resource[:ipv6_destination]).to eq(destination)
        end
      end
    end

    context 'invalid destinations' do
      invalid_destinations = [
        '',
        '1.2.3.4/bob',
        '::1/alice',
        'stuff/24',
        '1.2.3.4/5',
        '2.3.4.5',
      ]

      invalid_destinations.each do |destination|
        it "rejects #{destination}" do
          expect do
            described_class.new(
              name: 'test',
              ipv6_destination: destination,
            )
          end.to raise_error(%r{(invalid address|not an IPv6)})
        end
      end
    end
  end

  context 'autorequires' do
    before do
      firewalld_service = Puppet::Type.type(:service).new(name: 'firewalld')
      catalog.add_resource(firewalld_service)
    end

    it 'autorequires the firewalld service' do
      resource = described_class.new(name: 'test')
      catalog.add_resource(resource)

      expect(resource.autorequire.map { |rp| rp.source.to_s }).to include('Service[firewalld]')
    end
  end

  context 'munging' do
    it 'converts a legacy colon port range to a dash in a hash' do
      resource = described_class.new(name: 'test', ports: [{ 'port' => '1000:2000', 'protocol' => 'tcp' }])
      expect(resource[:ports]).to eq([{ 'port' => '1000-2000', 'protocol' => 'tcp' }])
    end

    it 'converts a port/protocol string into a hash' do
      resource = described_class.new(name: 'test', ports: ['1234/tcp'])
      expect(resource[:ports]).to eq([{ 'port' => '1234', 'protocol' => 'tcp' }])
    end

    it 'rejects a bare protocol string as a port entry' do
      expect { described_class.new(name: 'test', ports: ['esp']) }.to raise_error(Puppet::Error, %r{must be one of})
    end

    it 'converts a colon range string into a dash range' do
      resource = described_class.new(name: 'test', ports: ['1000:2000/udp'])
      expect(resource[:ports]).to eq([{ 'port' => '1000-2000', 'protocol' => 'udp' }])
    end

    it 'stores the unset placeholder as a single-element array' do
      resource = described_class.new(name: 'test')
      expect(resource[:ports]).to eq([:unset])
    end

    it 'munges modules by stripping the nf_conntrack_ prefix' do
      resource = described_class.new(name: 'test', modules: ['nf_conntrack_ftp'])
      expect(resource[:modules]).to eq(['ftp'])
    end

    it 'leaves module names without the prefix unchanged' do
      resource = described_class.new(name: 'test', modules: ['ftp'])
      expect(resource[:modules]).to eq(['ftp'])
    end

    it 'munges the name by replacing unsafe characters' do
      expect(described_class.new(name: 'my svc.1')[:name]).to eq('my_svc_1')
    end
  end

  context 'ports insync' do
    it 'is in sync with unset ports when none are applied' do
      resource = described_class.new(name: 'test')
      expect(resource.property(:ports).insync?([])).to be true
    end

    it 'is not in sync with unset ports when ports are applied' do
      resource = described_class.new(name: 'test')
      expect(resource.property(:ports).insync?([{ 'port' => '1', 'protocol' => 'tcp' }])).to be false
    end

    it 'compares port hashes in any order' do
      resource = described_class.new(name: 'test', ports: [{ 'port' => '2', 'protocol' => 'tcp' }, { 'port' => '1', 'protocol' => 'udp' }])
      expect(resource.property(:ports).insync?([{ 'port' => '1', 'protocol' => 'udp' }, { 'port' => '2', 'protocol' => 'tcp' }])).to be true
    end

    it 'ignores protocol-only entries when comparing ports' do
      resource = described_class.new(name: 'test', ports: [{ 'port' => '1', 'protocol' => 'tcp' }])
      expect(resource.property(:ports).insync?([{ 'port' => '1', 'protocol' => 'tcp' }, { 'protocol' => 'esp' }])).to be true
    end
  end

  context 'protocols insync' do
    it 'is in sync with unset protocols when none are applied' do
      resource = described_class.new(name: 'test')
      expect(resource.property(:protocols).insync?([])).to be true
    end

    it 'is not in sync with unset protocols when protocols are applied' do
      resource = described_class.new(name: 'test')
      expect(resource.property(:protocols).insync?(['esp'])).to be false
    end

    it 'merges protocol-only ports into the expected protocols' do
      resource = described_class.new(name: 'test', protocols: ['igmp'], ports: [{ 'port' => '1', 'protocol' => 'tcp' }])
      expect(resource.property(:protocols).insync?(%w[igmp])).to be true
    end

    it 'compares protocols directly when no ports are declared' do
      resource = described_class.new(name: 'test', protocols: %w[igmp esp])
      expect(resource.property(:protocols).insync?(%w[esp igmp])).to be true
      expect(resource.property(:protocols).insync?(%w[esp])).to be false
    end
  end

  context 'modules insync' do
    it 'is in sync with unset modules when none are applied' do
      resource = described_class.new(name: 'test')
      expect(resource.property(:modules).insync?([])).to be true
    end

    it 'is not in sync with unset modules when modules are applied' do
      resource = described_class.new(name: 'test')
      expect(resource.property(:modules).insync?(['ftp'])).to be false
    end

    it 'compares modules sorted' do
      resource = described_class.new(name: 'test', modules: %w[ftp sip])
      expect(resource.property(:modules).insync?(%w[sip ftp])).to be true
    end
  end

  context 'destination insync' do
    it 'treats an unset ipv4 destination as in sync when nothing is applied' do
      resource = described_class.new(name: 'test')
      expect(resource.property(:ipv4_destination).insync?([])).to be true
    end

    it 'compares an ipv4 destination against the applied value' do
      resource = described_class.new(name: 'test', ipv4_destination: '10.0.0.1')
      expect(resource.property(:ipv4_destination).insync?('10.0.0.1')).to be true
      expect(resource.property(:ipv4_destination).insync?('10.0.0.2')).to be false
    end

    it 'treats an unset ipv6 destination as in sync when nothing is applied' do
      resource = described_class.new(name: 'test')
      expect(resource.property(:ipv6_destination).insync?([])).to be true
    end

    it 'compares an ipv6 destination against the applied value' do
      resource = described_class.new(name: 'test', ipv6_destination: '2001:db8::1')
      expect(resource.property(:ipv6_destination).insync?('2001:db8::1')).to be true
      expect(resource.property(:ipv6_destination).insync?('2001:db8::2')).to be false
    end
  end
end
