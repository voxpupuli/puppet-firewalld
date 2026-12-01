# @summary Manage the firewalld package
#
# This is a private class of the firewalld module. It is always included by
# the `firewalld` class so that the `firewalld` service has a stable
# dependency (`Class['firewalld::package']`) under every code path.
#
# The main `firewalld` package is only created when `manage_package` is true,
# so it can be left unmanaged when installed elsewhere.
# The optional GUI configuration package (`firewall-config`) is created
# when `install_gui` is true.
#
# The package refreshes `Class['firewalld::service']` so a package
# reinstall/restart cycles the firewalld service. The class is referenced
# (rather than `Service['firewalld']`) because it is always included, so the
# catalog still compiles when the service itself is unmanaged. Ordering is
# expressed the other way round by the service requiring this class.
#
# @param manage_package
#   Whether the main `firewalld`-package should be created. Defaults to the
#   `firewalld` class value.
#
# @param package_ensure
#   The state the main `firewalld`-package should be in
#
# @param package
#   The name of the main `firewalld`-package
#
# @param install_gui
#   Whether the GUI configuration package should be created
#
# @param config_package
#   The name of the GUI configuration package
#
class firewalld::package (
  Boolean                                                       $manage_package   = $firewalld::manage_package,
  Enum['present','absent','latest','installed']                 $package_ensure   = $firewalld::package_ensure,
  String                                                        $package          = $firewalld::package,
  Boolean                                                       $install_gui      = $firewalld::install_gui,
  String                                                        $config_package   = $firewalld::config_package,
) {
  if $manage_package {
    package { $package:
      ensure => $package_ensure,
      notify => Class['firewalld::service'],
    }
  }

  if $install_gui {
    package { $config_package:
      ensure => installed,
    }
  }
}
