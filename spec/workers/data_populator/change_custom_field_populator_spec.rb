# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DataPopulator::ChangeCustomFieldPopulator do
  let(:worker) { described_class.new }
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
    end

    describe '#change_custom_text_field' do
      context 'when func_name is change_custom_field' do
        it 'creates custom_text field of type change' do
          expect { worker.perform(request_params) }.to change { Itil::ChangeField.where(field_type: 'custom_text').count }.by(5)
        end

        it 'create custom field and workspace mapping' do
          expect { worker.perform(request_params) }.to change { Itil::CustomFormFieldWsMapping.count }.by(5)
        end
      end
    end

    describe '#change_custom_paragraph_field' do
      context 'when func_name is change_custom_paragraph_field' do
        it 'creates custom_paragraph field of type change' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_paragraph_field')) }.to change { Itil::ChangeField.where(field_type: 'custom_paragraph').count }.by(5)
        end

        it 'create custom field and workspace mapping' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_paragraph_field')) }.to change { Itil::CustomFormFieldWsMapping.count }.by(5)
        end
      end
    end

    describe '#change_custom_checkbox_field' do
      context 'when func_name is change_custom_checkbox_field' do
        it 'creates custom_checkbox field of type change' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_checkbox_field')) }.to change { Itil::ChangeField.where(field_type: 'custom_checkbox').count }.by(5)
        end

        it 'create custom field and workspace mapping' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_checkbox_field')) }.to change { Itil::CustomFormFieldWsMapping.count }.by(5)
        end
      end
    end

    describe '#change_custom_number_field' do
      context 'when func_name is change_custom_number_field' do
        it 'creates custom_number field of type change' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_number_field')) }.to change { Itil::ChangeField.where(field_type: 'custom_number').count }.by(5)
        end

        it 'create custom field and workspace mapping' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_number_field')) }.to change { Itil::CustomFormFieldWsMapping.count }.by(5)
        end
      end
    end

    describe '#change_custom_date_field' do
      context 'when func_name is change_custom_date_field' do
        it 'creates custom_date field of type change' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_date_field')) }.to change { Itil::ChangeField.where(field_type: 'custom_date').count }.by(5)
        end

        it 'create custom field and workspace mapping' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_date_field')) }.to change { Itil::CustomFormFieldWsMapping.count }.by(5)
        end
      end
    end

    describe '#change_custom_decimal_field' do
      context 'when func_name is change_custom_decimal_field' do
        it 'creates custom_decimal field of type change' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_decimal_field')) }.to change { Itil::ChangeField.where(field_type: 'custom_decimal').count }.by(5)
        end

        it 'create custom field and workspace mapping' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_decimal_field')) }.to change { Itil::CustomFormFieldWsMapping.count }.by(5)
        end
      end
    end

    describe '#change_custom_dropdown_field' do
      context 'when func_name is change_custom_dropdown_field' do
        it 'creates custom_dropdown field of type change' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_dropdown_field')) }.to change { Itil::ChangeField.where(field_type: 'custom_dropdown').count }.by(5)
        end

        it 'create custom field and workspace mapping' do
          expect { worker.perform(request_params.merge(func_name: 'change_custom_dropdown_field')) }.to change { Itil::CustomFormFieldWsMapping.count }.by(5)
        end

        it 'creates picklist values' do
          worker.perform(request_params.merge(func_name: 'change_custom_dropdown_field'))
          change_dropdown_field = Itil::ChangeField.where(field_type: 'custom_dropdown').last
          expect(Itil::PicklistValue.where(pickable_type: 'Itil::CustomFormField', pickable_id: change_dropdown_field.id).count).to be(15)
        end
      end

      context 'when choice_count is provided in additional info section' do
        it 'creates custom_dropdown field with provided choice count' do
          worker.perform(request_params.merge(func_name: 'change_custom_dropdown_field', batch_count: 1, additional_info: { choice_count: 10 }))
          change_dropdown_field = Itil::ChangeField.where(field_type: 'custom_dropdown').last
          expect(Itil::PicklistValue.where(pickable_type: 'Itil::CustomFormField', pickable_id: change_dropdown_field.id).count).to be(10)
        end
      end
    end

    describe '#change_nested_field' do
      context 'when func_name is change_nested_field' do
        it 'creates nested field of type change' do
          prev_ws_mapping_count = Itil::CustomFormFieldWsMapping.count
          worker.perform(request_params.merge(func_name: 'change_nested_field', count: 2, batch_count: 2))
          expect(Itil::ChangeField.where(field_type: 'nested_field').count).to be(2)
          nested_helpdesk_field = Itil::ChangeField.where(field_type: 'nested_field').last
          expect(Itil::PicklistValue.where(pickable_type: 'Itil::CustomFormField', pickable_id: nested_helpdesk_field.id).count).to be(5)
          level_1_id = Itil::PicklistValue.where(pickable_type: 'Itil::CustomFormField').last.id
          level_2_id = Itil::PicklistValue.where(pickable_id: level_1_id).last.id
          expect(Itil::PicklistValue.where(pickable_id: level_1_id).count).to be(10)
          expect(Itil::PicklistValue.where(pickable_id: level_2_id).count).to be(25)
          expect(Itil::CustomFormFieldWsMapping.count).to eq(prev_ws_mapping_count + 2)
        end

        it 'creates nested field entries with level names' do
          expect { worker.perform(request_params.merge(func_name: 'change_nested_field', batch_count: 1)) }.to change { Itil::NestedField.count }.by(2)
        end

        context 'when level choices count is provided in additional info section' do
          it 'creates nested field with provided level choices count' do
            worker.perform(request_params.merge(func_name: 'change_nested_field', count: 1, batch_count:1, additional_info: { level_1_choice_count: 2, level_2_choice_count: 3, level_3_choice_count: 4 }))
            nested_helpdesk_field = Itil::ChangeField.where(field_type: 'nested_field').last
            expect(Itil::PicklistValue.where(pickable_type: 'Itil::CustomFormField', pickable_id: nested_helpdesk_field.id).count).to be(2)
            level_1_id = Itil::PicklistValue.where(pickable_type: 'Itil::CustomFormField').last.id
            level_2_id = Itil::PicklistValue.where(pickable_id: level_1_id).last.id
            expect(Itil::PicklistValue.where(pickable_id: level_1_id).count).to be(3)
            expect(Itil::PicklistValue.where(pickable_id: level_2_id).count).to be(4)
          end
        end
      end
    end

    describe '#change_custom_content_field' do
      context 'when func_name is change_custom_content_field' do
        it 'creates custom_content field of type change' do
          Itil::ChangeField.where(field_type: 'custom_content').count
          worker.perform(request_params.merge(func_name: 'change_custom_content_field'))
        end
      end
    end
  end

  def request_params
    {
      data_model_name: 'change_custom_field',
      func_name: 'change_custom_text_field',
      count: 5,
      batch_count: 5,
      account_id: @account.id.to_s,
      additional_info: {}
    }
  end

  def clear_cache
    Account.current.clear_change_fields_from_cache
    Account.current.clear_change_multi_select_fields_from_cache
    Workspace.current.clear_change_fields_from_cache
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField',
                                                  workspace_id: Workspace.current.display_id)
  end
end
