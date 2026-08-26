# frozen_string_literal: true
require 'spec_helper'
include SupervisorRuleTestHelper # rubocop:disable Cop/CopDisableFinder, Style/MixinUsage

RSpec.describe InstanceManagement::Modules::Helpers::SupervisorRuleHelper do

  let(:helper_class) { Class.new { include InstanceManagement::Modules::Helpers::SupervisorRuleExportHelper } }
  let(:instance) { helper_class.new }
  let(:field) { double('Field', data_source: 'source', prefered_col_name: 'preferred_name') }

  describe 'Constants' do
    it 'has the correct DEFAULT_VALUE' do
      expect(helper_class::DEFAULT_VALUE).to eq(['--'])
    end

    it 'has the correct GROUP_DEFAULT_VALUE' do
      expect(helper_class::GROUP_DEFAULT_VALUE).to eq(%w[-- 0 agent_group])
    end

    it 'has the correct SUPPORTED_CUSTOM_FIELDS' do
      expect(helper_class::SUPPORTED_CUSTOM_FIELDS).to eq(%w(custom_text custom_paragraph custom_checkbox custom_number custom_multi_select_dropdown custom_dropdown custom_date custom_decimal custom_lookup custom_multi_lookup nested_field custom_phone_number custom_url))
    end

    it 'has the correct CUSTOM_FIELD_FOR_COL_NAME' do
      expect(helper_class::CUSTOM_FIELD_FOR_COL_NAME).to eq(%w[custom_multi_select_dropdown custom_lookup custom_multi_lookup])
    end

    it 'has the correct SPECIAL_ACTION_FIELDS' do
      expect(helper_class::SPECIAL_ACTION_FIELDS).to eq(%w(add_task add_watcher send_email_to_group send_email_to_agent send_email_to_requester add_comment))
    end
  end

  describe '#fields_list' do
    it 'returns the correct fields list' do
      field1 = convert_to_ticket_obj(TICKET_FIELDS[11])
      field2 = convert_to_ticket_obj(TICKET_FIELDS[3])
      allow(Workspace).to receive_message_chain(:current, :all_ticket_fields_from_cache).and_return([field1, field2])
      expect(instance.fields_list).to eq([field1, field2])
    end
  end

  describe '#field_module_type' do
    it 'returns the correct field module type' do
      expect(instance.field_module_type).to eq(:TicketFieldConfiguration)
    end
  end

  describe '#field_choice_module_type' do
    it 'returns the correct field choice module type' do
      expect(instance.field_choice_module_type).to eq(:TicketPicklistConfiguration)
    end
  end

  describe '#field_data_source' do
    context 'when data_source is present in DATA_SOURCE_CLASSES' do
      it 'returns the corresponding symbol' do
        field = double('TicketField', data_source: 3)
        expect(instance.field_data_source(field)).to eq(:User)
      end
    end

    context 'when data_source is not present in DATA_SOURCE_CLASSES' do
      it 'returns nil' do
        field = double('TicketField', data_source: 99)
        expect(instance.field_data_source(field)).to be_nil
      end
    end

    context 'when data_source is nil' do
      it 'returns nil' do
        allow(field).to receive(:data_source).and_return(nil)
        expect(instance.field_data_source(field)).to be_nil
      end
    end
  end

  describe '#field_column_name' do
    it 'returns the preferred column name of the field' do
      field = double('TicketField', name: 'sample field', prefered_col_name: 'lf_bigint01')
      expect(instance.field_column_name(field)).to eq('lf_bigint01')
    end

    context 'when prefered_col_name is nil' do
      it 'returns nil' do
        field = double('TicketField', name: 'sample field')
        allow(field).to receive(:prefered_col_name).and_return(nil)
        expect(instance.field_column_name(field)).to be_nil
      end
    end
  end
end
