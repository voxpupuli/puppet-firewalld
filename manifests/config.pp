# @summary Manage the firewalld service configuration
#
# This is a private class of the firewalld module. It is always included by
# the `firewalld` class so that other resources and callers have a stable
# dependency (`Class['firewalld::config']`) under every code path.
#
# It manages the global `firewalld` settings:
#
# * The default zone and log-denied mode are set with `firewall-cmd` and
#   `firewall-offline-cmd` (active and offline variants). Their execs require
#   `Class['firewalld::service']`, so the service runs first.
# * The other settings are written to `/etc/firewalld/firewalld.conf` with
#   Augeas. A change to that file notifies `Class['firewalld::reload']` and
#   `Class['firewalld::service']`, so the new configuration takes effect.
#
# @param default_zone
#   Optional string to set the default zone
#
# @param log_denied
#   Sets the mode for which denied packets should be logged
#
# @param cleanup_on_exit
#   Controls the `CleanupOnExit` setting of `firewalld`
#
# @param zone_drifting
#   Controls the `AllowZoneDrifting` setting of `firewalld`
#   should be `no` because zone-drifting is deprecated
#
# @param minimal_mark
#   Controls the `MinimalMark` setting of `firewalld`
#
# @param lockdown
#   Controls the `Lockdown` setting of `firewalld`
#
# @param individual_calls
#   Controls the `IndividualCalls` setting of `firewalld`
#
# @param ipv6_rpfilter
#   Controls the `IPv6_rpfilter` setting of `firewalld`
#
# @param firewall_backend
#   Chooses the backend between `iptables` (deprecated) or `nftables`
#
class firewalld::config (
  Optional[String]                                              $default_zone      = $firewalld::default_zone,
  Optional[Enum['off','all','unicast','broadcast','multicast']] $log_denied        = $firewalld::log_denied,
  Optional[Enum['yes', 'no']]                                   $cleanup_on_exit   = $firewalld::cleanup_on_exit,
  Optional[Enum['yes', 'no']]                                   $zone_drifting     = $firewalld::zone_drifting,
  Optional[Integer]                                             $minimal_mark      = $firewalld::minimal_mark,
  Optional[Enum['yes', 'no']]                                   $lockdown          = $firewalld::lockdown,
  Optional[Enum['yes', 'no']]                                   $individual_calls  = $firewalld::individual_calls,
  Optional[Enum['yes', 'no']]                                   $ipv6_rpfilter     = $firewalld::ipv6_rpfilter,
  Optional[Enum['iptables', 'nftables']]                        $firewall_backend  = $firewalld::firewall_backend,
) {
  Exec {
    path => '/usr/bin:/bin',
  }

  if $default_zone {
    exec { 'firewalld::set_default_zone':
      command => 'true',
      unless  => 'true',
      require => [Exec['firewalld::set_default_zone_active'], Exec['firewalld::set_default_zone_offline']],
    }

    exec { 'firewalld::set_default_zone_active':
      provider => 'shell',
      command  => "firewall-cmd --set-default-zone ${default_zone}",
      unless   => "command -v firewall-cmd >/dev/null && [ $(firewall-cmd --get-default-zone) = ${default_zone} ]",
      onlyif   => ['command -v firewall-cmd >/dev/null', 'firewall-cmd --state'],
      require  => Class['firewalld::service'],
    }

    exec { 'firewalld::set_default_zone_offline':
      provider => 'shell',
      command  => "firewall-offline-cmd --set-default-zone ${default_zone}",
      onlyif   => ['command -v firewall-offline-cmd >/dev/null'],
      unless   => ["command -v firewall-offline-cmd >/dev/null && [ $(firewall-offline-cmd --get-default-zone) = ${default_zone} ]", 'command -v firewall-cmd >/dev/null && firewall-cmd --state'],
      require  => Class['firewalld::service'],
    }

    Firewalld_zone <||> -> Exec['firewalld::set_default_zone']
    Firewalld_zone <||> -> Exec['firewalld::set_default_zone_active']
    Firewalld_zone <||> -> Exec['firewalld::set_default_zone_offline']
  }

  if $log_denied {
    exec { 'firewalld::set_log_denied':
      command => 'true',
      unless  => 'true',
      require => [Exec['firewalld::set_log_denied_active'], Exec['firewalld::set_log_denied_offline']],
    }

    exec { 'firewalld::set_log_denied_active':
      provider => 'shell',
      command  => "firewall-cmd --set-log-denied ${log_denied}",
      unless   => "command -v firewall-cmd >/dev/null && [ $(firewall-cmd --get-log-denied) = ${log_denied} ]",
      onlyif   => ['command -v firewall-cmd >/dev/null', 'firewall-cmd --state'],
      require  => Class['firewalld::service'],
    }
    exec { 'firewalld::set_log_denied_offline':
      provider => 'shell',
      command  => "firewall-offline-cmd --set-log-denied ${log_denied}",
      onlyif   => ['command -v firewall-offline-cmd >/dev/null'],
      unless   => ["command -v firewall-offline-cmd >/dev/null && [ $(firewall-offline-cmd --get-log-denied) = ${log_denied} ]", 'command -v firewall-cmd >/dev/null && firewall-cmd --state'],
      require  => Class['firewalld::service'],
    }
  }

  Augeas {
    lens    => 'Shellvars.lns',
    incl    => '/etc/firewalld/firewalld.conf',
    notify => [
      Class['firewalld::reload'],
      Class['firewalld::service'],
    ],
  }

  if $cleanup_on_exit {
    augeas {
      'firewalld::cleanup_on_exit':
        changes => [
          "set CleanupOnExit \"${cleanup_on_exit}\"",
        ];
    }
  }

  if $zone_drifting {
    augeas {
      'firewalld::zone_drifting':
        changes => [
          "set AllowZoneDrifting \"${zone_drifting}\"",
        ];
    }
  }

  if $minimal_mark {
    augeas {
      'firewalld::minimal_mark':
        changes => [
          "set MinimalMark \"${minimal_mark}\"",
        ];
    }
  }

  if $lockdown {
    augeas {
      'firewalld::lockdown':
        changes => [
          "set Lockdown \"${lockdown}\"",
        ];
    }
  }

  if $individual_calls {
    augeas {
      'firewalld::individual_calls':
        changes => [
          "set IndividualCalls \"${individual_calls}\"",
        ];
    }
  }

  if $ipv6_rpfilter {
    augeas {
      'firewalld::ipv6_rpfilter':
        changes => [
          "set IPv6_rpfilter \"${ipv6_rpfilter}\"",
        ];
    }
  }

# FirewallBackend needs firewalld 0.6.0 or newer. Remove this guard when no
# supported release in metadata.json ships firewalld older than 0.6.0.
# Known older: SLES 15, RHEL7
  if $facts['firewalld_version'] and
  (versioncmp($facts['firewalld_version'], '0.6.0') >= 0) and
  $firewall_backend {
    augeas {
      'firewalld::firewall_backend':
        changes => [
          "set FirewallBackend \"${firewall_backend}\"",
        ];
    }
  }
}
