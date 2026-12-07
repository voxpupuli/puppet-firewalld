# frozen_string_literal: true

require 'spec_helper'

describe 'firewalld::package' do
  # The package refreshes Class['firewalld::service'], so declare it with
  # explicit params here (an empty body would read the scope-inherited
  # defaults and fail in isolation). manage_service is false, so it stays empty.
  let(:pre_condition) do
    "class { 'firewalld::service': manage_service => false, service_ensure => 'running', service_enable => true }"
  end

  # The private package class inherits its defaults from the firewalld parent
  # scope; provide them explicitly here so the class is tested in isolation.
  let(:params) do
    {
      manage_package: true,
      package_ensure: 'installed',
      package: 'firewalld',
      install_gui: false,
      config_package: 'firewall-config',
    }
  end

  context 'with the firewalld package managed' do
    it { is_expected.to contain_class('firewalld::package') }

    it {
      is_expected.to contain_package('firewalld')
        .with_ensure('installed')
        .that_notifies('Class[Firewalld::Service]')
    }
  end

  context 'when manage_package is false' do
    let(:params) { super().merge(manage_package: false) }

    it { is_expected.not_to contain_package('firewalld') }
  end

  context 'when package_ensure is absent' do
    let(:params) { super().merge(package_ensure: 'absent') }

    it { is_expected.to contain_package('firewalld').with_ensure('absent') }
  end

  context 'when a custom package name is given' do
    let(:params) { super().merge(package: 'my-firewalld') }

    it { is_expected.to contain_package('my-firewalld') }

    it { is_expected.not_to contain_package('firewalld') }
  end

  context 'when install_gui is enabled' do
    let(:params) { super().merge(install_gui: true) }

    it { is_expected.to contain_package('firewall-config').with_ensure('installed') }
  end

  context 'when install_gui is disabled' do
    it { is_expected.not_to contain_package('firewall-config') }
  end
end
