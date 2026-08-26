# frozen_string_literal: true

require "#{ROOT}/lib/shared/services/condition_filters/fields_data_service"

RSpec.describe Shared::Services::ConditionFilters::FieldsDataService, type: :unit do
  let(:module_name) { :problem }
  let(:field) do
    double('Presenter',
      name: 'status',
      label: 'Status',
      field_type: 'choicelist',
      dom_type: 'dropdown',
      column_name: 'status',
      field_choices: [{ id: 1, name: 'Open' }]
    )
  end

  subject(:service) { described_class.new(field: field, module_name: module_name) }

  before do
    # Stub ignore action constants
    consts = Module.new
    consts.const_set(:IGNORE_ACTION_FIELDS, ['internal_notes'])
    fields_data_module = Module.new
    fields_data_module.const_set(:Constants, consts)
    condition_filters_module = Module.new
    condition_filters_module.const_set(:FieldsData, fields_data_module)
    services_module = Module.new
    services_module.const_set(:ConditionFilters, condition_filters_module)
    shared_module = Module.new
    shared_module.const_set(:Services, services_module)
    stub_const('Shared', shared_module)

    allow(field).to receive(:try).and_return(nil)
  end

  describe '#field_info' do
    it 'builds field info with basic data and choices' do
      allow(field).to receive(:try).with(:customise_choices?).and_return(false)
      allow(field).to receive(:try).with(:nested_field?).and_return(false)
      allow(field).to receive(:try).with(:column_name).and_return('status')
      allow(field).to receive(:try).with(:ignore_action?).and_return(false)
      allow(field).to receive(:try).with(:ignore_condition?).and_return(false)

      info = service.field_info

      expect(info).to include(
        name: 'status',
        label: 'Status',
        field_type: 'choicelist',
        dom_type: 'dropdown',
        column_name: 'status',
        module_name: :problem,
        choices: [{ id: 1, name: 'Open' }]
      )
      expect(info).not_to have_key(:cust_choices)
      expect(info).not_to have_key(:ignore_action)
    end

    it 'adds cust_choices when customise_choices? is true' do
      allow(field).to receive(:try).with(:customise_choices?).and_return(true)
      allow(field).to receive(:try).with(:nested_field?).and_return(false)
      allow(field).to receive(:try).with(:column_name).and_return(nil)
      allow(field).to receive(:try).with(:ignore_action?).and_return(false)
      allow(field).to receive(:try).with(:ignore_condition?).and_return(false)
      allow(field).to receive(:customised_choices).and_return([{ id: 9, name: 'X' }])

      info = service.field_info
      expect(info[:cust_choices]).to eq([{ id: 9, name: 'X' }])
    end

    it 'runs nested_field_info when nested_field? is true' do
      allow(field).to receive(:try).with(:customise_choices?).and_return(false)
      allow(field).to receive(:try).with(:nested_field?).and_return(true)
      allow(field).to receive(:try).with(:column_name).and_return(nil)
      allow(field).to receive(:try).with(:ignore_action?).and_return(false)
      allow(field).to receive(:try).with(:ignore_condition?).and_return(false)
      expect(field).to receive(:nested_field_info).with(hash_including(name: 'status')).and_return({ name: 'status', nested: true })
      info = service.field_info
      expect(info[:nested]).to eq(true)
    end

    it 'sets ignore_action when field name is in IGNORE_ACTION_FIELDS' do
      allow(field).to receive(:try).with(:customise_choices?).and_return(false)
      allow(field).to receive(:try).with(:nested_field?).and_return(false)
      allow(field).to receive(:try).with(:column_name).and_return(nil)
      allow(field).to receive(:try).with(:ignore_action?).and_return(false)
      allow(field).to receive(:try).with(:ignore_condition?).and_return(false)
      allow(field).to receive(:name).and_return('internal_notes')

      info = service.field_info
      expect(info[:ignore_action]).to eq('internal_notes')
    end
  end
end
