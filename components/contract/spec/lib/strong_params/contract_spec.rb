# frozen_string_literal: true
require 'spec_helper'

RSpec.describe StrongParams::Contract, type: :unit do
  # Minimal host including the module to invoke private methods
  class DummyStrongParamsHost
    include StrongParams::Contract

    def submit_for_renewal?
      false
    end

    def current_data_permit_keys
      [:approver_id]
    end

    def to_emails_permit_key
      :to_emails
    end
  end

  let(:host) { DummyStrongParamsHost.new }

  it 'does not include d42 fields when device42 is off' do
    allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)
    keys = host.send(:accessible_permit_keys)

    expect(keys).to include(:name, :contract_id, :vendor_id, :application_id, :license_type)
    expect(keys).to include(:to_emails)

    nested_hash = keys.find { |el| el.is_a?(Hash) && el.key?(:current_data_attributes) }
    expect(nested_hash).to be_present
    expect(nested_hash[:current_data_attributes]).to eq([:approver_id])

    expect(keys).not_to include(:d42_vendor_id)
    expect(keys).not_to include(:d42_application_id)
  end

  it 'includes d42 fields when device42 is on' do
    allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
    keys = host.send(:accessible_permit_keys)

    expect(keys).to include(:d42_vendor_id, :d42_application_id)
  end

  it 'returns only current_data_permit_keys when submit_for_renewal' do
    allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
    allow(host).to receive(:submit_for_renewal?).and_return(true)

    keys = host.send(:accessible_permit_keys)
    expect(keys).to eq([:approver_id])
  end
end
