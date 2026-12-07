# frozen_string_literal: true

require 'spec_helper'

describe 'firewalld::service' do
  # The service requires Class['firewalld::package'], so declare it with
  # explicit params (an empty body would read the scope-inherited defaults
  # and fail in isolation). manage_package is false, so it is empty.
  let(:pre_condition) do
    "class { 'firewalld::package': manage_package => false, package_ensure => 'installed', package => 'firewalld', install_gui => false, config_package => 'firewall-config' }"
  end

  # The private service class inherits its defaults from the firewalld parent
  # scope; provide them explicitly here so the class is tested in isolation.
  let(:params) do
    {
      manage_service: true,
      service_ensure: 'running',
      service_enable: true,
    }
  end

  context 'when manage_service is enabled' do
    it { is_expected.to contain_class('firewalld::service') }

    it {
      is_expected.to contain_service('firewalld')
        .with_ensure('running')
        .with_enable(true)
        .with_require('Class[Firewalld::Package]')
    }
  end

  context 'when manage_service is disabled' do
    let(:params) { super().merge(manage_service: false) }

    # the class is still present; only the service resource is suppressed
    it { is_expected.to contain_class('firewalld::service') }

    it { is_expected.not_to contain_service('firewalld') }
  end
end
