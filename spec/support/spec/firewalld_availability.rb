# frozen_string_literal: true

# The noop-safety checks use Puppet::Util.which to detect whether the
# firewall-cmd / firewall-offline-cmd binaries are present.  Unit tests must
# not pass or fail just because the host that runs the suite happens to have
# (or lack) the firewalld package, so we normalize the answer here.
RSpec.configure do |config|
  config.before do
    allow(Puppet::Util).to receive(:which).and_call_original
    allow(Puppet::Util).to receive(:which).with('firewall-cmd').and_return('/usr/bin/firewall-cmd')
    allow(Puppet::Util).to receive(:which).with('firewall-offline-cmd').and_return('/usr/bin/firewall-offline-cmd')
    # check_running_state warns at most once per process (see
    # @failed_state_warned); reset it so each test observes the warning on its
    # own rather than being suppressed by an earlier test in the run.
    Puppet::Provider::Firewalld.instance_variable_set(:@failed_state_warned, false)
  end
end
