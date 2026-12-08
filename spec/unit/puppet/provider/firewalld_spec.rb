# frozen_string_literal: true

require 'spec_helper'

# Trigger autoloading of the shared base provider class.
Puppet::Type.type(:firewalld_zone).provider(:firewall_cmd)

describe Puppet::Provider::Firewalld do
  describe '.parse_list_all' do
    it 'parses services, ports and rich rules per zone' do
      output = <<~DATA
        public (default, active)
          target: default
          icmp-block-inversion: no
          interfaces: eth0
          sources:
          services: ssh dhcpv6-client
          ports: 8080/tcp 53/udp
          protocols:
          forward: no
          masquerade: no
          forward-ports:
          source-ports:
          icmp-blocks:
          rich rules:
        \trule family="ipv4" source address="10.0.0.0/24" accept

        work (active)
          target: default
          icmp-block-inversion: no
          interfaces:
          sources:
          services:
          ports:
          protocols:
          forward: no
          masquerade: no
          forward-ports:
          source-ports:
          icmp-blocks:
          rich rules:

      DATA

      result = described_class.parse_list_all(output)

      expect(result['public']['services']).to eq(%w[ssh dhcpv6-client])
      expect(result['public']['ports']).to eq([{ 'port' => '8080', 'protocol' => 'tcp' }, { 'port' => '53', 'protocol' => 'udp' }])
      expect(result['public']['rich_rules']).to eq(['rule family="ipv4" source address="10.0.0.0/24" accept'])
      expect(result['work']['services']).to eq([])
      expect(result['work']['rich_rules']).to eq([])
    end

    it 'does not treat forward-ports continuation lines as rich rules' do
      output = <<~DATA
        mixed (active)
          target: default
          icmp-block-inversion: no
          interfaces: eth0
          sources:
          services:
          ports:
          protocols:
          forward: yes
          masquerade: no
          forward-ports:
        \tport=8080:proto=tcp:toport=80:toaddr=10.0.0.5
          source-ports:
          icmp-blocks:
          rich rules:
        \trule family="ipv4" source address="10.0.0.0/24" accept

      DATA

      result = described_class.parse_list_all(output)

      expect(result['mixed']['rich_rules']).to eq(['rule family="ipv4" source address="10.0.0.0/24" accept'])
    end

    it 'parses policy output, which has no interfaces/sources fields' do
      output = <<~DATA
        anytorestricted (active)
          disable: no
          priority: -1
          target: CONTINUE
          ingress-zones: ANY
          egress-zones: restricted
          services: nfs
          ports:
          protocols:
          masquerade: no
          forward-ports:
          source-ports:
          icmp-blocks:
          rich rules:

      DATA

      result = described_class.parse_list_all(output)

      expect(result['anytorestricted']['services']).to eq(['nfs'])
    end

    it 'returns an empty hash for empty output' do
      expect(described_class.parse_list_all('')).to eq({})
    end
  end

  describe '.check_running_state' do
    # --state is always invoked as:
    #   execute_firewall_cmd(['--state'], nil, nil, false, false, false)
    def state_args
      [['--state'], nil, nil, false, false, false]
    end

    it 'treats a running daemon as online' do
      output = double(stdout: "running\n", stderr: '', exitstatus: 0)
      allow(described_class).to receive(:execute_firewall_cmd).with(*state_args).and_return(output)

      expect(described_class.check_running_state).to be(true)
    end

    it 'treats a stopped daemon as offline via stdout' do
      output = double(stdout: "stopped\n", stderr: '', exitstatus: 250)
      allow(described_class).to receive(:execute_firewall_cmd).with(*state_args).and_return(output)

      expect(described_class.check_running_state).to be(false)
    end

    it 'treats a stopped daemon as offline via stderr' do
      output = double(stdout: '', stderr: "stopped\n", exitstatus: 250)
      allow(described_class).to receive(:execute_firewall_cmd).with(*state_args).and_return(output)

      expect(described_class.check_running_state).to be(false)
    end

    it 'does not treat a failed daemon as online even though it exits non-zero' do
      # firewall-cmd --state exits 251 for a daemon in the FAILED state.
      output = double(stdout: '', stderr: "failed\n", exitstatus: 251)
      allow(described_class).to receive(:execute_firewall_cmd).with(*state_args).and_return(output)

      expect(described_class.check_running_state).to be(false)
    end

    it 'warns once when the daemon is in a FAILED state' do
      output = double(stdout: '', stderr: "failed\n", exitstatus: 251)
      allow(described_class).to receive(:execute_firewall_cmd).with(*state_args).and_return(output)

      expect(described_class).to receive(:warning).with(a_string_matching(%r{FAILED state})).and_call_original
      # The guard must suppress a second warning on the next determination.
      expect(described_class).not_to receive(:warning)

      expect(described_class.check_running_state).to be(false)
      expect(described_class.check_running_state).to be(false)
    end

    it 'does not warn when the daemon is stopped' do
      output = double(stdout: "stopped\n", stderr: '', exitstatus: 250)
      allow(described_class).to receive(:execute_firewall_cmd).with(*state_args).and_return(output)

      expect(described_class).not_to receive(:warning)
      expect(described_class.check_running_state).to be(false)
    end

    it 'returns nil when firewall-cmd is unavailable (eg: package not installed yet)' do
      allow(described_class).to receive(:execute_firewall_cmd).with(*state_args).and_raise(Puppet::MissingCommand.new('firewall-cmd'))

      expect(described_class.check_running_state).to be_nil
    end
  end

  describe '.online?' do
    def state_args
      [['--state'], nil, nil, false, false, false]
    end

    it 'is false when the daemon is in a FAILED state' do
      output = double(stdout: '', stderr: "failed\n", exitstatus: 251)
      allow(described_class).to receive(:execute_firewall_cmd).with(*state_args).and_return(output)

      expect(described_class.online?).to be(false)
    end
  end

  describe '.parse_all_chains' do
    it 'returns one hash per non-empty line' do
      output = "ipv4 filter INPUT_custom\nipv6 nat POSTROUTING\n\n"
      expect(described_class.parse_all_chains(output)).to eq([
                                                               { 'inet_protocol' => 'ipv4', 'table' => 'filter', 'name' => 'INPUT_custom' },
                                                               { 'inet_protocol' => 'ipv6', 'table' => 'nat', 'name' => 'POSTROUTING' },
                                                             ])
    end

    it 'returns an empty array for empty output' do
      expect(described_class.parse_all_chains('')).to eq([])
    end
  end

  describe '.parse_all_rules' do
    it 'splits the fixed fields and shell-splits the quoted arguments' do
      output = "ipv4 filter INPUT 0 -s 10.0.0.1 -j LOG --log-prefix 'IPT DROP'\n"
      expect(described_class.parse_all_rules(output)).to eq([
                                                              {
                                                                'inet_protocol' => 'ipv4',
                                                                'table' => 'filter',
                                                                'chain' => 'INPUT',
                                                                'priority' => '0',
                                                                'args' => ['-s', '10.0.0.1', '-j', 'LOG', '--log-prefix', 'IPT DROP'],
                                                              },
                                                            ])
    end

    it 'returns an empty args array when a rule has no arguments' do
      expect(described_class.parse_all_rules("ipv4 filter INPUT 0\n").first['args']).to eq([])
    end

    it 'returns an empty array for empty output' do
      expect(described_class.parse_all_rules("\n")).to eq([])
    end
  end

  describe '.parse_all_passthroughs' do
    it 'splits the protocol from the shell-quoted arguments' do
      output = "ipv4 -t nat -A POST -j MASQUERADE\n"
      expect(described_class.parse_all_passthroughs(output)).to eq([
                                                                     { 'inet_protocol' => 'ipv4', 'args' => ['-t', 'nat', '-A', 'POST', '-j', 'MASQUERADE'] },
                                                                   ])
    end

    it 'returns an empty array for empty output' do
      expect(described_class.parse_all_passthroughs('')).to eq([])
    end
  end

  describe '.parse_list_all edge cases' do
    it 'returns an empty hash for empty output' do
      expect(described_class.parse_list_all('')).to eq({})
    end

    it 'does not treat a rich rule that starts with a tab as a zone header' do
      output = "public (active)\n  rich rules:\n\trule family=\"ipv4\" accept\n"
      expect(described_class.parse_list_all(output)['public']['rich_rules']).to eq(['rule family="ipv4" accept'])
    end

    it 'ignores tab-indented rich rules that appear before any zone header' do
      expect(described_class.parse_list_all("\trule family=\"ipv4\" accept\n")).to eq({})
    end

    it 'returns an empty ports list for a zone with no ports' do
      output = "work (active)\n  services:\n  ports:\n"
      expect(described_class.parse_list_all(output)['work']['ports']).to eq([])
    end

    it 'strips the in_rich_rules marker from the result' do
      output = "public (active)\n  rich rules:\n\trule family=\"ipv4\" accept\n"
      expect(described_class.parse_list_all(output)['public'].keys).not_to include('in_rich_rules')
    end
  end

  describe '.batch_flag' do
    it 'repeats the flag for each value' do
      expect(described_class.new.batch_flag('--add-source', %w[a b])).to eq(['--add-source', 'a', '--add-source', 'b'])
    end

    it 'returns an empty array for no values' do
      expect(described_class.new.batch_flag('--add-source', [])).to eq([])
    end

    it 'treats nil as no values' do
      expect(described_class.new.batch_flag('--add-source', nil)).to eq([])
    end
  end

  describe 'command execution' do
    let(:command) { instance_double(Puppet::Provider::Command, execute: 'ok') }

    before do
      allow(described_class).to receive(:online?).and_return(true)
      allow(Puppet::Provider::Command).to receive(:new).and_return(command)
    end

    it 'runs firewall-cmd with --permanent by default when online' do
      expect(Puppet::Provider::Command).to receive(:new).with(:firewall_cmd, 'firewall-cmd', Puppet::Util, Puppet::Util::Execution, failonfail: true)
      expect(command).to receive(:execute).with(['--permanent', '--list-services'])
      described_class.execute_firewall_cmd(['--list-services'], nil)
    end

    it 'switches to firewall-offline-cmd and drops --permanent when offline' do
      allow(described_class).to receive(:online?).and_return(false)
      expect(Puppet::Provider::Command).to receive(:new).with(:firewall_cmd, 'firewall-offline-cmd', anything, anything, failonfail: true)
      expect(command).to receive(:execute).with(['--list-services'])
      described_class.execute_firewall_cmd(['--list-services'], nil)
    end

    it 'skips the online check when check_online is false' do
      expect(described_class).not_to receive(:online?)
      expect(Puppet::Provider::Command).to receive(:new).with(:firewall_cmd, 'firewall-cmd', anything, anything, failonfail: true)
      described_class.execute_firewall_cmd(['--state'], nil, nil, false, true, false)
    end

    it 'adds --zone and --policy scoping when given' do
      expect(command).to receive(:execute).with(['--permanent', '--zone', 'public', '--policy', 'any', '--add-service', 'ssh'])
      described_class.execute_firewall_cmd(['--add-service', 'ssh'], 'public', 'any')
    end

    it 'omits --permanent when perm is false' do
      expect(command).to receive(:execute).with(['--zone', 'public', '--query-masquerade'])
      described_class.execute_firewall_cmd(['--query-masquerade'], 'public', nil, false)
    end

    it 'strips single quotes from arguments' do
      expect(command).to receive(:execute).with(['--permanent', '--log-prefix', 'IPT DROP'])
      described_class.execute_firewall_cmd(['--log-prefix', "'IPT DROP'"], nil)
    end

    it 'passes failonfail through to the command' do
      expect(Puppet::Provider::Command).to receive(:new).with(:firewall_cmd, anything, anything, anything, failonfail: false)
      described_class.execute_firewall_cmd(['--list-services'], nil, nil, true, false)
    end

    it 'delegates the instance zone wrapper using the resource zone by default' do
      resource = Puppet::Type.type(:firewalld_port).new(name: 'p', port: '8080', protocol: 'tcp', zone: 'public', provider: 'firewall_cmd')
      expect(described_class).to receive(:execute_firewall_cmd).with(['--list-services'], 'public', nil, true, true)
      resource.provider.execute_firewall_cmd(['--list-services'])
    end

    it 'delegates the instance policy wrapper using the resource policy by default' do
      resource = Puppet::Type.type(:firewalld_port).new(name: 'p', port: '8080', protocol: 'tcp', policy: 'pol', provider: 'firewall_cmd')
      expect(described_class).to receive(:execute_firewall_cmd).with(['--list-services'], nil, 'pol', true, true)
      resource.provider.execute_firewall_cmd_policy(['--list-services'])
    end
  end

  describe 'state helpers' do
    it 'reports offline when the state is unknown' do
      allow(described_class).to receive(:state).and_return(nil)
      expect(described_class.new).to be_offline
    end

    it 'reports offline when the state is false' do
      allow(described_class).to receive(:state).and_return(false)
      expect(described_class.new).to be_offline
    end

    it 'reports not offline when running' do
      allow(described_class).to receive(:state).and_return(true)
      expect(described_class.new).not_to be_offline
    end

    it 'delegates the instance state and check_running_state wrappers' do
      provider = described_class.new
      allow(described_class).to receive_messages(state: true, check_running_state: false)
      expect(provider.state).to be(true)
      expect(provider.check_running_state).to be(false)
    end

    it 'reloads firewalld only when online' do
      provider = described_class.new
      allow(described_class).to receive(:online?).and_return(true)
      expect(provider).to receive(:execute_firewall_cmd).with(['--reload'], nil, false)
      provider.reload_firewall
    end

    it 'does not reload firewalld when offline' do
      provider = described_class.new
      allow(described_class).to receive(:online?).and_return(false)
      expect(provider).not_to receive(:execute_firewall_cmd)
      provider.reload_firewall
    end

    it 'delegates online? to the class' do
      allow(described_class).to receive(:online?).and_return(true)
      expect(described_class.new.online?).to be true
    end

    it 'reports availability when firewall-cmd is present' do
      allow(Puppet::Util).to receive(:which).with('firewall-cmd').and_return('/usr/bin/firewall-cmd')
      expect(described_class.available?).to be true
    end

    it 'reports availability when only firewall-offline-cmd is present' do
      allow(Puppet::Util).to receive(:which).with('firewall-cmd').and_return(nil)
      allow(Puppet::Util).to receive(:which).with('firewall-offline-cmd').and_return('/usr/bin/firewall-offline-cmd')
      expect(described_class.available?).to be true
    end

    it 'reports unavailable when neither command is present' do
      allow(Puppet::Util).to receive(:which).and_return(nil)
      expect(described_class.available?).to be false
    end

    it 'delegates the instance available? wrapper' do
      allow(described_class).to receive(:available?).and_return(true)
      expect(described_class.new.available?).to be true
    end
  end

  describe 'batch argument parsing' do
    it 'splits a quoted argument string into separate tokens' do
      expect(described_class.new.parse_args(["--log-prefix 'IPT DROP'"])).to eq(['--log-prefix', "'IPT DROP'"])
    end

    it 'accepts a plain string argument' do
      expect(described_class.new.parse_args('--a --b')).to eq(['--a', '--b'])
    end
  end

  describe 'check_running_state with a plain string return' do
    it 'reads the state from a String response' do
      allow(described_class).to receive(:execute_firewall_cmd).with(['--state'], nil, nil, false, false, false).and_return("running\n")
      expect(described_class.check_running_state).to be(true)
    end
  end
end
