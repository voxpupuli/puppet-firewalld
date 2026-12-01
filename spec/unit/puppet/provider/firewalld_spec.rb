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
end
