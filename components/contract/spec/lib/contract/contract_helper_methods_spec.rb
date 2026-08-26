# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Contract::ContractHelperMethods, type: :unit do
  include Contract::ContractConstants

  # Build a minimal host to include the helper methods and override heavy deps
  class DummyHost
    include Contract::ContractHelperMethods

    def get_op_list(_container)
      [:is]
    end

    def get_field_choices(_args = {})
      []
    end
  end

  let(:host) { DummyHost.new }

  def conditions_from(defs)
    defs.map { |h| h[:condition] }
  end

  it 'includes COMMON_FILTER_FIELD and not software fields when contract_type is nil' do
    defs = host.populate_default_fields(nil)
    expect(conditions_from(defs)).to include(Contract::ContractConstants::COMMON_FILTER_FIELD)
    expect(conditions_from(defs)).not_to include(:application_id)
    expect(conditions_from(defs)).not_to include(:d42_application_id)
  end

  it 'includes COMMON_FILTER_FIELD and not software fields for non-software types' do
    non_sw = double(contract_type_id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty])
    defs = host.populate_default_fields(non_sw)
    expect(conditions_from(defs)).to include(Contract::ContractConstants::COMMON_FILTER_FIELD)
    expect(conditions_from(defs)).not_to include(:application_id)
    expect(conditions_from(defs)).not_to include(:d42_application_id)
  end

  it 'includes SOFTWARE_FIELD when device42 is off for software type' do
    allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)
    sw = double(contract_type_id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software])
    defs = host.populate_default_fields(sw)
    expect(conditions_from(defs)).to include(Contract::ContractConstants::SOFTWARE_FIELD)
    expect(conditions_from(defs)).not_to include(Contract::ContractConstants::D42_SOFTWARE_FIELD)
  end

  it 'includes D42_SOFTWARE_FIELD when device42 is on for software type' do
    allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
    sw = double(contract_type_id: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software])
    defs = host.populate_default_fields(sw)
    expect(conditions_from(defs)).to include(Contract::ContractConstants::D42_SOFTWARE_FIELD)
    expect(conditions_from(defs)).not_to include(Contract::ContractConstants::SOFTWARE_FIELD)
  end
end
