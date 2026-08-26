# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DataPopulator::TicketCustomFieldPopulator do
  include WorkspacesHelper

  let(:worker) { described_class.new }
  CUSTOM_FIELDS = Helpdesk::TicketField::FIELD_CLASS.keys.map(&:to_s).select { |field| field.include?('custom') }

  context 'when environment is production' do
    it 'skips process when environment is production' do
      allow(Rails.env).to receive(:production?).and_return true
      Sidekiq::Testing.inline! do
        args = request_params
        SidekiqWorker.enqueue(Kernel.const_get("DataPopulator::#{args[:data_model_name].camelcase}Populator"), args)
        expect_any_instance_of(FactoryBot).not_to receive(:create_list)
      end
    end
  end

  context 'when environment is not production' do
    before do
      allow(Rails.env).to receive(:production?).and_return false
      @account.flexifield_def_entries.each { |item| item.destroy }
      @account.ticket_fields.custom_content_fields.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      Account.current.clear_ticket_fields_from_cache
      Account.current.clear_ticket_multi_select_fields_from_cache
    end

    describe '#custom_text' do
      context 'when function is custom_text_field' do
        it 'creates custom ticket fields of type custom_text' do
          expect { worker.perform(request_params.merge(batch_count: 10)) }.to change { Helpdesk::TicketField.where(field_type: 'custom_text').count }.by(10)
        end

        it 'creates ticket_field_ws_mappings for each ticket field created' do
          prev_count = Helpdesk::TicketFieldWsMapping.count
          worker.perform(request_params.merge(additional_info: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s }))
          expect(Helpdesk::TicketFieldWsMapping.last.workspace_id).to eql(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          expect(Helpdesk::TicketFieldWsMapping.count).to eql(prev_count + 5)
        end

        context 'when additional info is provided' do
          it 'creates custom custom_text fields with field values' do
            worker.perform(request_params.merge(additional_info: { required: false, position: 10 }))
            expect(Helpdesk::TicketField.last['required']).to be(false)
            expect(Helpdesk::TicketField.last['position']).to be(10)
          end
        end

        context 'when label starts with msf or lf' do
          it 'skips creating custom fields' do
            expect { worker.perform(request_params.merge({batch_count: 1, additional_info: { label: 'msf_label' }})) }.to change { Helpdesk::TicketField.where(field_type: 'custom_text').count }.by(0)
          end
        end
      end
    end

    describe '# custom_paragraph_field' do
      context 'when function is custom_paragraph_field' do
        it 'creates custom ticket fields of type custom_paragraph' do
          expect { worker.perform(request_params.merge(func_name: 'custom_paragraph_field')) }.to change { Helpdesk::TicketField.where(field_type: 'custom_paragraph').count }.by(5)
        end

        it 'creates ticket_field_ws_mappings for each ticket field created' do
          prev_count = Helpdesk::TicketFieldWsMapping.count
          worker.perform(request_params.merge(func_name: 'custom_paragraph_field', additional_info: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s }))
          expect(Helpdesk::TicketFieldWsMapping.last.workspace_id).to eql(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          expect(Helpdesk::TicketFieldWsMapping.count).to eql(prev_count + 5)
        end

        context 'when additional info is provided' do
          it 'creates custom custom_paragraph fields with field values' do
            worker.perform(request_params.merge(func_name: 'custom_paragraph_field', additional_info: { required: false, position: 10 }))
            expect(Helpdesk::TicketField.last['required']).to be(false)
            expect(Helpdesk::TicketField.last['position']).to be(10)
          end
        end
      end
    end

    describe '#custom_date_field' do
      context 'when function is custom_date_field' do
        it 'creates custom ticket fields of type custom_date' do
          expect { worker.perform(request_params.merge(func_name: 'custom_date_field')) }.to change { Helpdesk::TicketField.where(field_type: 'custom_date').count }.by(5)
        end
      end
    end

    describe '#custom_number_field' do
      context 'when function is custom_number_field' do
        it 'creates custom ticket fields of type custom_number' do
          worker.perform(request_params.merge(func_name: 'custom_number_field'))
          expect(FlexifieldDefEntry.count).to be(5)
          expect(Helpdesk::TicketField.where(field_type: 'custom_number').count).to be(5)
        end
      end
    end

    describe '#custom_checkbox_field' do
      context 'when function is custom_checkbox_field' do
        it 'creates custom ticket fields of type custom_checkbox' do
          worker.perform(request_params.merge(func_name: 'custom_checkbox_field'))
          expect(FlexifieldDefEntry.count).to be(5)
          expect(Helpdesk::TicketField.where(field_type: 'custom_checkbox').count).to be(5)
        end
      end
    end

    describe '#custom_decimal_field' do
      context 'when function is custom_decimal_field' do
        it 'creates custom ticket fields of type custom_decimal' do
          worker.perform(request_params.merge(func_name: 'custom_decimal_field'))
          expect(FlexifieldDefEntry.count).to be(5)
          expect(Helpdesk::TicketField.where(field_type: 'custom_decimal').count).to be(5)
        end
      end
    end

    describe '#custom_multi_select_dropdown_field' do
      context 'when function is custom_multi_select_dropdown_field' do
        it 'creates custom ticket fields of type custom_multi_select_dropdown' do
          worker.perform(request_params.merge(func_name: 'custom_multi_select_dropdown_field'))
          expect(Helpdesk::TicketField.where(field_type: 'custom_multi_select_dropdown').count).to be(5)
          dropdown_field = Helpdesk::TicketField.where(field_type: 'custom_multi_select_dropdown').last
          expect(Helpdesk::PicklistValue.where(pickable_type: 'Helpdesk::TicketField', pickable_id: dropdown_field.id).count).to be(15)
        end
      end

      context 'when additional info is provided' do
        it 'creates custom multi select dropdown fields with choices' do
          worker.perform(request_params.merge(func_name: 'custom_multi_select_dropdown_field', additional_info: { choice_count: 10 }))
          expect(Helpdesk::TicketField.where(field_type: 'custom_multi_select_dropdown').count).to be(5)
          dropdown_field = Helpdesk::TicketField.where(field_type: 'custom_multi_select_dropdown').last
          expect(Helpdesk::PicklistValue.where(pickable_type: 'Helpdesk::TicketField', pickable_id: dropdown_field.id).count).to be(10)
        end
      end

      it 'creates ticket_field_ws_mappings for each ticket field created' do
        prev_count = Helpdesk::TicketFieldWsMapping.count
        worker.perform(request_params.merge(func_name: 'custom_multi_select_dropdown_field', additional_info: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s }))
        expect(Helpdesk::TicketFieldWsMapping.last.workspace_id).to eql(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        expect(Helpdesk::TicketFieldWsMapping.count).to eql(prev_count + 5)
      end
    end

    describe '#custom_dropdown_field' do
      context 'when function is custom_dropdown_field' do
        it 'creates custom ticket fields of type custom_dropdown' do
          worker.perform(request_params.merge(func_name: 'custom_dropdown_field'))
          expect(FlexifieldDefEntry.where(flexifield_coltype: 'dropdown').count).to eq(5)
          expect(Helpdesk::TicketField.where(field_type: 'custom_dropdown').count).to eq(5)
          dropdown_field = Helpdesk::TicketField.where(field_type: 'custom_dropdown').last
          expect(Helpdesk::PicklistValue.where(pickable_type: 'Helpdesk::TicketField', pickable_id: dropdown_field.id).count).to be(15)
        end
      end

      context 'when additional info is provided' do
        it 'creates custom dropdown fields with choices' do
          worker.perform(request_params.merge(func_name: 'custom_dropdown_field', additional_info: { choice_count: 10 }))
          expect(FlexifieldDefEntry.where(flexifield_coltype: 'dropdown').count).to be(5)
          expect(Helpdesk::TicketField.where(field_type: 'custom_dropdown').count).to be(5)
          dropdown_field = Helpdesk::TicketField.where(field_type: 'custom_dropdown').last
          expect(Helpdesk::PicklistValue.where(pickable_type: 'Helpdesk::TicketField', pickable_id: dropdown_field.id).count).to be(10)
        end
      end
    end

    describe '#custom_nested_field' do
      context 'when function is custom_nested_field' do
        it 'creates nested_fields of type ticket' do
          worker.perform(request_params.merge(func_name: 'nested_field'))
          expect(FlexifieldDefEntry.where(flexifield_coltype: 'dropdown').count).to be(15)
          expect(Helpdesk::TicketField.where(field_type: 'nested_field').count).to be(5)
          nested_helpdesk_field = Helpdesk::TicketField.where(field_type: 'nested_field').last
          expect(Helpdesk::PicklistValue.where(pickable_type: 'Helpdesk::TicketField', pickable_id: nested_helpdesk_field.id ).count).to be(5)
          level_1_id = Helpdesk::PicklistValue.where(pickable_type: 'Helpdesk::TicketField').last.id
          level_2_id = Helpdesk::PicklistValue.where(pickable_id: level_1_id).last.id
          expect(Helpdesk::PicklistValue.where(pickable_id: level_1_id).count).to be(10)
          expect(Helpdesk::PicklistValue.where(pickable_id: level_2_id).count).to be(25)
          expect(Helpdesk::NestedTicketField.where('level=2 and flexifield_def_entry_id is NOT NULL').count).to be(5)
          expect(Helpdesk::NestedTicketField.where('level=3 and flexifield_def_entry_id is NOT NULL').count).to be(5)
        end
      end

      context 'when level choices count is provided in additional info section' do
        it 'creates custom nested fields with choices count' do
          worker.perform(request_params.merge(func_name: 'nested_field', additional_info: { level_1_choice_count: 2, level_2_choice_count: 3, level_3_choice_count: 4 }))
          expect(FlexifieldDefEntry.where(flexifield_coltype: 'dropdown').count).to be(15)
          expect(Helpdesk::TicketField.where(field_type: 'nested_field').count).to be(5)
          nested_helpdesk_field = Helpdesk::TicketField.where(field_type: 'nested_field').last
          expect(Helpdesk::PicklistValue.where(pickable_type: 'Helpdesk::TicketField', pickable_id: nested_helpdesk_field.id ).count).to be(2)
          level_1_id = Helpdesk::PicklistValue.where(pickable_type: 'Helpdesk::TicketField').last.id
          level_2_id = Helpdesk::PicklistValue.where(pickable_id: level_1_id).last.id
          expect(Helpdesk::PicklistValue.where(pickable_id: level_1_id).count).to be(3)
          expect(Helpdesk::PicklistValue.where(pickable_id: level_2_id).count).to be(4)
          expect(Helpdesk::NestedTicketField.where('level=2 and flexifield_def_entry_id is NOT NULL').count).to be(5)
          expect(Helpdesk::NestedTicketField.where('level=3 and flexifield_def_entry_id is NOT NULL').count).to be(5)
        end
      end
    end

    describe '#custom_content_field' do
      context 'when function is custom_content_field' do
        it 'creates custom ticket fields of type custom_content' do
          worker.perform(request_params.merge(func_name: 'custom_content_field'))
          expect(Helpdesk::TicketField.where(field_type: 'custom_content').count).to be(5)
        end

        it 'creates ticket_field_ws_mappings for each ticket field created' do
          prev_count = Helpdesk::TicketFieldWsMapping.count
          worker.perform(request_params.merge(func_name: 'custom_content_field', additional_info: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s }))
          expect(Helpdesk::TicketFieldWsMapping.last.workspace_id).to eql(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          expect(Helpdesk::TicketFieldWsMapping.count).to eql(prev_count + 5)
        end
      end
    end
  end

  def request_params
    {
      data_model_name: 'ticket_custom_field',
      func_name: 'custom_text_field',
      count: 5,
      batch_count: 5,
      additional_info: {}
    }
  end
end
