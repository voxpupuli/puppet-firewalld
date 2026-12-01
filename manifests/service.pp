# @summary Manage the firewalld service
#
# This is a private class of the firewalld module. It is always included by
# the `firewalld` class so that other resources (zones, ports, rich rules,
# ...) and callers have a stable dependency (`Class['firewalld::service']`)
# under every code path.
#
# The `service` resource is only created when `manage_service` is true, so it
# can be left unmanaged when handled elsewhere. When it is created it requires
# `Class['firewalld::package']` so the package is applied before the service
# starts.
#
# @param manage_service
#   Whether the `firewalld`-service should be created. Defaults to the
#   `firewalld` class value.
#
# @param service_ensure
#   The state the `firewalld`-service should be in. Defaults to the
#   `firewalld` class value.
#
# @param service_enable
#   Whether the `firewalld`-service should be enabled. Defaults to the
#   `firewalld` class value.
#
class firewalld::service (
  Boolean                                                       $manage_service = $firewalld::manage_service,
  Stdlib::Ensure::Service                                       $service_ensure = $firewalld::service_ensure,
  Boolean                                                       $service_enable = $firewalld::service_enable,
) {
  if $manage_service {
    service { 'firewalld':
      ensure  => $service_ensure,
      enable  => $service_enable,
      require => Class['firewalld::package'],
    }
  }
}
