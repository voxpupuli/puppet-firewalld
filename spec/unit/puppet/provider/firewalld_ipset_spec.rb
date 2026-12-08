# frozen_string_literal: true

require 'spec_helper'

provider_class = Puppet::Type.type(:firewalld_ipset).provider(:firewall_cmd)

describe provider_class do
  let(:resource) do
    @resource = Puppet::Type.type(:firewalld_ipset).new(
      ensure: :present,
      name: 'white',
      type: 'hash:net',
      entries: ['8.8.8.8'],
      provider: described_class.name,
    )
  end
  let(:provider) { resource.provider }

  before do
    allow(provider_class).to receive(:execute_firewall_cmd).with(['--get-ipsets'], nil).and_return('white black')
    allow(provider_class).to receive(:execute_firewall_cmd).with(['--state'], nil, false, false, false).and_return(double(exitstatus: 0))
    allow(provider_class).to receive(:execute_firewall_cmd).with(['--info-ipset=white'], nil).and_return(<<~DATA.chomp)
      white
        type: hash:ip
        options: maxelem=200 family=inet6
        entries:
    DATA
    allow(provider_class).to receive(:execute_firewall_cmd).with(['--info-ipset=black'], nil).and_return(<<~DATA.chomp)
      black
        type: hash:ip
        options: maxelem=400 family=inet hashsize=2048
        entries:
    DATA
    allow(provider_class).to receive(:execute_firewall_cmd).with(['--ipset=white', '--get-entries'], nil).and_return('')
  end

  describe 'self.instances' do
    describe 'returns an array of ip sets' do
      it 'with correct names' do
        ipsets_names = provider.class.instances.map(&:name)
        expect(ipsets_names).to include('black', 'white')
      end

      it 'with correct families' do
        ipsets_families = provider.class.instances.map(&:family)
        expect(ipsets_families).to include('inet', 'inet6')
      end

      it 'with correct hashsizes' do
        ipsets_hashsize = provider.class.instances.map(&:hashsize)
        expect(ipsets_hashsize).to include('2048')
      end

      it 'with correct maxelems' do
        ipsets_maxelem = provider.class.instances.map(&:maxelem)
        expect(ipsets_maxelem).to include('200', '400')
      end
    end
  end

  describe 'when creating' do
    context 'basic ipset' do
      it 'creates a new ipset with entries' do
        expect(resource).to receive(:[]).with(:name).and_return('white').at_least(:once)
        expect(resource).to receive(:[]).with(:type).and_return('hash:net').at_least(:once)
        expect(resource).to receive(:[]).with(:family).and_return('inet').at_least(:once)
        expect(resource).to receive(:[]).with(:hashsize).and_return(1024).at_least(:once)
        expect(resource).to receive(:[]).with(:maxelem).and_return(65_536).at_least(:once)
        expect(resource).to receive(:[]).with(:timeout).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:options).and_return({}).at_least(:once)
        expect(resource).to receive(:[]).with(:manage_entries).and_return(true)
        expect(resource).to receive(:[]).with(:entries).and_return(['192.168.0/24', '10.0.0/8'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--new-ipset=white', '--type=hash:net', '--option=family=inet', '--option=hashsize=1024', '--option=maxelem=65536'], nil)
        expect(provider).to receive(:execute_firewall_cmd).with(['--ipset=white', '--add-entry', '192.168.0/24', '--add-entry', '10.0.0/8'], nil)
        provider.create
      end
    end
  end

  describe 'when modifying' do
    context 'hashsize' do
      it 'removes and create a new ipset' do
        expect(resource).to receive(:[]).with(:name).and_return('white').at_least(:once)
        expect(resource).to receive(:[]).with(:type).and_return('hash:net').at_least(:once)
        expect(resource).to receive(:[]).with(:family).and_return('inet').at_least(:once)
        expect(resource).to receive(:[]).with(:hashsize).and_return(nil)
        expect(resource).to receive(:[]).with(:hashsize).and_return(2048)
        expect(resource).to receive(:[]).with(:maxelem).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:timeout).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:options).and_return({}).at_least(:once)
        expect(resource).to receive(:[]).with(:manage_entries).and_return(true).at_least(:once)
        expect(resource).to receive(:[]).with(:entries).and_return(['192.168.0/24', '10.0.0/8']).at_least(:once)
        expect(provider).to receive(:execute_firewall_cmd).with(['--new-ipset=white', '--type=hash:net', '--option=family=inet'], nil)
        expect(provider).to receive(:execute_firewall_cmd).with(['--new-ipset=white', '--type=hash:net', '--option=family=inet', '--option=hashsize=2048'], nil)
        expect(provider).to receive(:execute_firewall_cmd).with(['--ipset=white', '--add-entry', '192.168.0/24', '--add-entry', '10.0.0/8'], nil).at_least(:once)
        expect(provider).to receive(:execute_firewall_cmd).with(['--delete-ipset=white'], nil)
        provider.create
        provider.hashsize = 2048
      end
    end

    context 'entries' do
      it 'removes and add entries' do
        expect(resource).to receive(:[]).with(:name).and_return('white').at_least(:once)
        expect(resource).to receive(:[]).with(:type).and_return('hash:net').at_least(:once)
        expect(resource).to receive(:[]).with(:family).and_return('inet').at_least(:once)
        expect(resource).to receive(:[]).with(:hashsize).and_return(nil)
        expect(resource).to receive(:[]).with(:maxelem).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:timeout).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:options).and_return({}).at_least(:once)
        expect(resource).to receive(:[]).with(:manage_entries).and_return(true).at_least(:once)
        expect(resource).to receive(:[]).with(:entries).and_return(['192.168.0.0/24', '10.0.0.0/8']).at_least(:once)
        expect(provider).to receive(:entries).and_return(['192.168.0.0/24', '10.0.0.0/8'])
        expect(provider).to receive(:execute_firewall_cmd).with(['--new-ipset=white', '--type=hash:net', '--option=family=inet'], nil)
        expect(provider).to receive(:execute_firewall_cmd).with(['--ipset=white', '--add-entry', '192.168.0.0/24', '--add-entry', '10.0.0.0/8'], nil).at_least(:once)
        expect(provider).to receive(:execute_firewall_cmd).with(['--ipset=white', '--remove-entry', '192.168.0.0/24'], nil)
        expect(provider).to receive(:execute_firewall_cmd).with(['--ipset=white', '--add-entry', '192.168.14.0/24'], nil)
        provider.create
        provider.entries = ['192.168.14.0/24', '10.0.0.0/8']
      end

      it 'ignores entries when manage_entries is false' do
        expect(resource).to receive(:[]).with(:name).and_return('white').at_least(:once)
        expect(resource).to receive(:[]).with(:type).and_return('hash:net').at_least(:once)
        expect(resource).to receive(:[]).with(:family).and_return('inet').at_least(:once)
        expect(resource).to receive(:[]).with(:hashsize).and_return(nil)
        expect(resource).to receive(:[]).with(:maxelem).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:timeout).and_return(nil).at_least(:once)
        expect(resource).to receive(:[]).with(:options).and_return({}).at_least(:once)
        expect(resource).to receive(:[]).with(:manage_entries).and_return(false).at_least(:once)
        expect(provider).to receive(:execute_firewall_cmd).with(['--new-ipset=white', '--type=hash:net', '--option=family=inet'], nil)
        provider.create
        provider.entries = ['192.168.14.0/24', '10.0.0.0/8']
      end
    end
  end

  it_behaves_like 'a noop-safe firewalld provider', provider_class do
    let(:noop_resource) { Puppet::Type.type(:firewalld_ipset).new(name: 'noop', type: 'hash:ip', ensure: :present) }
  end
  describe 'create, options and entries' do
    let(:resource) do
      Puppet::Type.type(:firewalld_ipset).new(
        name: 'fnal_4', type: 'hash:ip', family: 'inet', hashsize: 1024, maxelem: 65_536, timeout: 0, manage_entries: true,
        entries: ['10.0.0.1'], provider: 'firewall_cmd'
      )
    end
    let(:prov) { resource.provider }

    before do
      allow(prov).to receive(:execute_firewall_cmd).and_return('')
    end

    it 'creates the ipset with its options and adds the declared entries' do
      expect(prov).to receive(:execute_firewall_cmd).with(['--new-ipset=fnal_4', '--type=hash:ip', '--option=family=inet', '--option=hashsize=1024', '--option=maxelem=65536', '--option=timeout=0'], nil)
      expect(prov).to receive(:add_entries).with(['10.0.0.1'])
      prov.create
    end

    it 'skips options that are not set' do
      r = Puppet::Type.type(:firewalld_ipset).new(name: 'bare', manage_entries: false, provider: 'firewall_cmd')
      p = r.provider
      allow(p).to receive(:execute_firewall_cmd)
      expect(p).to receive(:execute_firewall_cmd).with(['--new-ipset=bare', '--type=hash:ip'], nil)
      p.create
    end

    it 'merges custom options into the create call' do
      r = Puppet::Type.type(:firewalld_ipset).new(name: 'custom', options: { 'family' => 'inet6' }, manage_entries: false, provider: 'firewall_cmd')
      p = r.provider
      allow(p).to receive(:execute_firewall_cmd)
      expect(p).to receive(:execute_firewall_cmd).with(array_including('--option=family=inet6'), nil)
      p.create
    end

    it 'does not add entries on create when entries are not managed' do
      r = Puppet::Type.type(:firewalld_ipset).new(name: 'unmanaged', manage_entries: false, provider: 'firewall_cmd')
      p = r.provider
      allow(p).to receive(:execute_firewall_cmd)
      expect(p).not_to receive(:add_entries)
      p.create
    end

    it 'destroys and recreates the ipset when a creation-time property changes' do
      expect(prov).to receive(:destroy).ordered
      expect(prov).to receive(:create).ordered
      prov.type = 'hash:net'
      expect(prov.instance_variable_get(:@property_hash)[:type]).to eq('hash:net')
    end

    it 'reads the live entries when they are managed' do
      allow(prov).to receive(:execute_firewall_cmd).with(['--ipset=fnal_4', '--get-entries'], nil).and_return("10.0.0.2\n10.0.0.1\n")
      expect(prov.entries).to eq(%w[10.0.0.1 10.0.0.2])
    end

    it 'returns the declared entries when they are not managed' do
      r = Puppet::Type.type(:firewalld_ipset).new(name: 'unmanaged', manage_entries: false, provider: 'firewall_cmd')
      expect(r.provider).not_to receive(:execute_firewall_cmd)
      expect(r.provider.entries).to be_nil
    end

    it 'adds and removes single entries' do
      expect(prov).to receive(:execute_firewall_cmd).with(['--ipset=fnal_4', '--add-entry=10.0.0.9'], nil)
      prov.add_entry('10.0.0.9')
      expect(prov).to receive(:execute_firewall_cmd).with(['--ipset=fnal_4', '--remove-entry=10.0.0.9'], nil)
      prov.remove_entry('10.0.0.9')
    end

    it 'does nothing when there are no entries to add or remove' do
      expect(prov).not_to receive(:execute_firewall_cmd)
      prov.add_entries([])
      prov.remove_entries([])
    end

    it 'applies entry changes as separate add and remove calls' do
      allow(prov).to receive(:entries).and_return(['10.0.0.1', '10.0.0.2'])
      expect(prov).to receive(:remove_entries).with(['10.0.0.2'])
      expect(prov).to receive(:add_entries).with(['10.0.0.3'])
      prov.entries = ['10.0.0.1', '10.0.0.3']
    end

    it 'does not change entries when they are not managed' do
      r = Puppet::Type.type(:firewalld_ipset).new(name: 'unmanaged', manage_entries: false, provider: 'firewall_cmd')
      p = r.provider
      expect(p).not_to receive(:execute_firewall_cmd)
      p.entries = ['10.0.0.1']
    end

    it 'deletes the ipset on destroy' do
      expect(prov).to receive(:execute_firewall_cmd).with(['--delete-ipset=fnal_4'], nil)
      prov.destroy
    end

    it 'reports existence from the prefetched state' do
      prov.instance_variable_set(:@property_hash, ensure: :present)
      expect(prov.exists?).to be true
      prov.instance_variable_set(:@property_hash, ensure: :absent)
      expect(prov.exists?).to be false
    end
  end

  describe 'instances' do
    before do
      allow(described_class).to receive(:available?).and_return(true)
    end

    it 'parses options and the set type from --info-ipset' do
      allow(described_class).to receive(:execute_firewall_cmd).with(['--get-ipsets'], nil).and_return("fnal_4\n")
      allow(described_class).to receive(:execute_firewall_cmd).with(['--info-ipset=fnal_4'], nil).and_return(
        "fnal_4\n  type: hash:ip\n  options: family=inet hashsize=1024\n  entries: 10.0.0.1\n",
      )
      found = described_class.instances.first
      expect(found.get(:name)).to eq('fnal_4')
      expect(found.get(:type)).to eq('hash:ip')
      expect(found.get(:family)).to eq('inet')
      expect(found.get(:hashsize)).to eq('1024')
    end

    it 'reports an ipset without options' do
      allow(described_class).to receive(:execute_firewall_cmd).with(['--get-ipsets'], nil).and_return("bare\n")
      allow(described_class).to receive(:execute_firewall_cmd).with(['--info-ipset=bare'], nil).and_return("bare\n  type: hash:net\n")
      found = described_class.instances.first
      expect(found.get(:type)).to eq('hash:net')
    end

    it 'returns no instances when firewalld is unavailable' do
      allow(described_class).to receive(:available?).and_return(false)
      expect(described_class.instances).to eq([])
    end
  end
end
