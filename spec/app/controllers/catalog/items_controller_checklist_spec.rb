# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Catalog::ItemsController, '#checklist_template_mappings', type: :controller do
  include Catalog::ItemHelper
  include AccountHelper
  include WorkspacesHelper

  setup :activate_authlogic

  let(:workspace) { Workspace.primary_workspace }
  let(:category) { create_service_category }
  let(:catalog_item) { create_service_item(category.id) }
  let(:workspace_id) { workspace.display_id }

  before do
    login_admin
    allow(controller).to receive(:current_workspace).and_return(workspace)
    # Stub Account.current methods after login_admin sets it up
    if Account.current.present?
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
    else
      # Fallback: stub Account.current to return a double with both methods
      account_double = double('Account', id: 1, esm_agent_checklist?: true)
      allow(Account).to receive(:current).and_return(account_double)
    end
    allow(TaskManagement::Service).to receive(:call).and_return(
      double(success?: true, error_message: nil, data: {})
    )
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:warn)
    allow(Rails.logger).to receive(:error)
  end

  describe '#save_checklist_template_mappings' do
    let(:checklist_template_mappings) do
      {
        checklist_template_mappings: [
          {
            checklist_template_id: 1,
            checklistable_type: 'catalog_item',
            checklistable_id: catalog_item.id
          }
        ]
      }
    end

    before do
      allow(controller).to receive(:extract_checklist_template_mappings).and_return(checklist_template_mappings)
    end

    context 'when catalog_item is persisted' do
      before do
        allow(catalog_item).to receive(:persisted?).and_return(true)
        controller.instance_variable_set(:@item, catalog_item)
      end

      context 'when checklist_template_mappings are present' do
        it 'calls TaskManagement::Service with correct parameters' do
          expect(TaskManagement::Service).to receive(:call).with(
            hash_including(
              action: :checklist_template_mappings,
              workspace_id: workspace_id,
              checklist_template_mappings: checklist_template_mappings
            )
          )
          controller.send(:save_checklist_template_mappings, catalog_item)
        end

        context 'when service call succeeds' do
          it 'logs success message' do
            expect(Rails.logger).to receive(:info).with(
              /Successfully called task-service checklist-template-mappings API for catalog item/
            )
            controller.send(:save_checklist_template_mappings, catalog_item)
          end

          it 'returns nil' do
            result = controller.send(:save_checklist_template_mappings, catalog_item)
            expect(result).to be_nil
          end
        end

        context 'when service call fails' do
          let(:error_data) { { 'errors' => [{ 'message' => 'Validation failed' }] } }

          before do
            allow(TaskManagement::Service).to receive(:call).and_return(
              double(success?: false, error_message: 'Failed', data: error_data)
            )
          end

          it 'logs warning message' do
            expect(Rails.logger).to receive(:warn).with(
              /Task-service checklist-template-mappings API failed/
            )
            controller.send(:save_checklist_template_mappings, catalog_item)
          end

          it 'returns errors from response data' do
            result = controller.send(:save_checklist_template_mappings, catalog_item)
            expect(result).to eq([{ 'message' => 'Validation failed' }])
          end
        end

        context 'when ArgumentError is raised' do
          before do
            allow(TaskManagement::Service).to receive(:call).and_raise(ArgumentError.new('Invalid params'))
          end

          it 'logs warning with error message' do
            expect(Rails.logger).to receive(:warn).with(
              /Task-service checklist-template-mappings validation failed/
            )
            controller.send(:save_checklist_template_mappings, catalog_item)
          end

          it 'returns error array with message' do
            result = controller.send(:save_checklist_template_mappings, catalog_item)
            expect(result).to eq([{ 'message' => 'Invalid params' }])
          end
        end

        context 'when other exception is raised' do
          before do
            allow(TaskManagement::Service).to receive(:call).and_raise(StandardError.new('Connection error'))
          end

          it 'logs error message' do
            expect(Rails.logger).to receive(:error).with(
              /Error calling task-service checklist-template-mappings API/
            )
            controller.send(:save_checklist_template_mappings, catalog_item)
          end

          it 'returns error array with message' do
            result = controller.send(:save_checklist_template_mappings, catalog_item)
            expect(result).to eq([{ 'message' => 'Connection error' }])
          end
        end
      end

      context 'when checklist_template_mappings are blank' do
        before do
          allow(controller).to receive(:extract_checklist_template_mappings).and_return(nil)
        end

        it 'returns nil without calling service' do
          expect(TaskManagement::Service).not_to receive(:call)
          result = controller.send(:save_checklist_template_mappings, catalog_item)
          expect(result).to be_nil
        end
      end
    end

    context 'when catalog_item is not persisted' do
      before do
        allow(catalog_item).to receive(:persisted?).and_return(false)
      end

      it 'returns nil without calling service' do
        expect(TaskManagement::Service).not_to receive(:call)
        result = controller.send(:save_checklist_template_mappings, catalog_item)
        expect(result).to be_nil
      end
    end
  end

  describe 'checklist integration in #create action (lines 98-100)' do
    before do
      allow(controller).to receive(:validate_and_load_requester)
      allow(controller).to receive(:validate_item_version)
      allow(controller).to receive(:validate_catalog_category)
      allow(controller).to receive(:verify_item_permission)
      allow(controller).to receive(:validate_fields)
      allow(controller).to receive(:validate_custom_validation_limit)
      allow(controller).to receive(:validate_additional_items)
      allow(controller).to receive(:validate_esign_emails)
      allow(controller).to receive(:validate_softwares)
      allow(controller).to receive(:validate_cost_and_delivery)
      allow(controller).to receive(:validate_template_id)
      allow(controller).to receive(:validate_preview_language)
      allow(controller).to receive(:set_preview_context)
      allow(controller).to receive(:validate_user_fields_placeholders)
      allow(controller).to receive(:validate_applicable_placeholders)
      allow(controller).to receive(:validate_doc_template_field_types)
      allow(controller).to receive(:parse_params)
      allow(controller).to receive(:sanitize_params)
      allow(controller).to receive(:load_json_data)
      allow(controller).to receive(:verify_delete_field_permission)
      allow(controller).to receive(:load_form_fields)
      allow(controller).to receive(:get_catalog_item_field_count_by_type)
    end

    context 'when esm_agent_checklist? is true and save returns errors' do
      it 'sets flash[:warning] with checklist errors after create' do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
        checklist_errors = [{ 'message' => 'Template not found' }]
        allow(controller).to receive(:save_checklist_template_mappings).and_return(checklist_errors)
        allow(controller).to receive(:validate_lookup_field_creation).and_return(true)
        allow(controller).to receive(:handle_auto_save_item)

        new_item = create_service_item(category.id)
        allow(controller).to receive(:scoper).and_return(
          double('scope', new: new_item)
        )
        allow(new_item).to receive(:save).and_return(true)
        controller.instance_variable_set(:@item, new_item)

        controller.params = ActionController::Parameters.new(
          catalog_item: { name: 'Test', category_id: category.id },
          action: 'create'
        )
        controller.send(:create)
        expect(controller.send(:flash)[:warning]).to eq(I18n.t('audit_log.checklist_template.description.linking_error'))
      end
    end

    context 'when esm_agent_checklist? is false' do
      it 'does not call save_checklist_template_mappings' do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(false)
        expect(controller).not_to receive(:save_checklist_template_mappings)
        allow(controller).to receive(:validate_lookup_field_creation).and_return(true)
        allow(controller).to receive(:handle_auto_save_item)

        new_item = create_service_item(category.id)
        allow(controller).to receive(:scoper).and_return(
          double('scope', new: new_item)
        )
        allow(new_item).to receive(:save).and_return(true)
        controller.instance_variable_set(:@item, new_item)

        controller.params = ActionController::Parameters.new(
          catalog_item: { name: 'Test', category_id: category.id },
          action: 'create'
        )
        controller.send(:create)
      end
    end

    context 'when esm_agent_checklist? is true and save returns nil' do
      it 'does not set flash[:warning]' do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
        allow(controller).to receive(:save_checklist_template_mappings).and_return(nil)
        allow(controller).to receive(:validate_lookup_field_creation).and_return(true)
        allow(controller).to receive(:handle_auto_save_item)

        new_item = create_service_item(category.id)
        allow(controller).to receive(:scoper).and_return(
          double('scope', new: new_item)
        )
        allow(new_item).to receive(:save).and_return(true)
        controller.instance_variable_set(:@item, new_item)

        controller.params = ActionController::Parameters.new(
          catalog_item: { name: 'Test', category_id: category.id },
          action: 'create'
        )
        controller.send(:create)
        expect(controller.send(:flash)[:warning]).to be_nil
      end
    end

    context 'when esm_agent_checklist? is true and save returns empty array' do
      it 'does not set flash[:warning]' do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
        allow(controller).to receive(:save_checklist_template_mappings).and_return([])
        allow(controller).to receive(:validate_lookup_field_creation).and_return(true)
        allow(controller).to receive(:handle_auto_save_item)

        new_item = create_service_item(category.id)
        allow(controller).to receive(:scoper).and_return(
          double('scope', new: new_item)
        )
        allow(new_item).to receive(:save).and_return(true)
        controller.instance_variable_set(:@item, new_item)

        controller.params = ActionController::Parameters.new(
          catalog_item: { name: 'Test', category_id: category.id },
          action: 'create'
        )
        controller.send(:create)
        expect(controller.send(:flash)[:warning]).to be_nil
      end
    end
  end

  describe 'checklist integration in #update action (lines 121-123)' do
    before do
      allow(controller).to receive(:validate_and_load_requester)
      allow(controller).to receive(:validate_item_version)
      allow(controller).to receive(:validate_catalog_category)
      allow(controller).to receive(:verify_item_permission)
      allow(controller).to receive(:validate_fields)
      allow(controller).to receive(:validate_custom_validation_limit)
      allow(controller).to receive(:validate_additional_items)
      allow(controller).to receive(:validate_esign_emails)
      allow(controller).to receive(:validate_cost_and_delivery)
      allow(controller).to receive(:validate_template_id)
      allow(controller).to receive(:validate_user_fields_placeholders)
      allow(controller).to receive(:validate_applicable_placeholders)
      allow(controller).to receive(:validate_doc_template_field_types)
      allow(controller).to receive(:parse_params)
      allow(controller).to receive(:sanitize_params)
      allow(controller).to receive(:load_json_data)
      allow(controller).to receive(:verify_delete_field_permission)
      allow(controller).to receive(:load_form_fields)
      allow(controller).to receive(:get_catalog_item_field_count_by_type)
      allow(controller).to receive(:active_fields_json).and_return([])
    end

    context 'when esm_agent_checklist? is true and save returns errors' do
      it 'sets flash[:warning] with checklist errors after update' do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
        checklist_errors = [{ 'message' => 'Mapping conflict' }]
        allow(controller).to receive(:save_checklist_template_mappings).and_return(checklist_errors)
        allow(controller).to receive(:validate_lookup_field_creation).and_return(true)
        allow(controller).to receive(:handle_auto_save_item)

        item = create_service_item(category.id)
        allow(item).to receive(:update).and_return(true)
        controller.instance_variable_set(:@item, item)

        allow(Account.current).to receive(:is_sandbox?).and_return(false)

        controller.params = ActionController::Parameters.new(
          catalog_item: { name: 'Updated' },
          action: 'update'
        )
        controller.send(:update)
        expect(controller.send(:flash)[:warning]).to eq(I18n.t('audit_log.checklist_template.description.linking_error'))
      end
    end

    context 'when esm_agent_checklist? is true and save returns nil' do
      it 'does not set flash[:warning]' do
        allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
        allow(controller).to receive(:save_checklist_template_mappings).and_return(nil)
        allow(controller).to receive(:validate_lookup_field_creation).and_return(true)
        allow(controller).to receive(:handle_auto_save_item)

        item = create_service_item(category.id)
        allow(item).to receive(:update).and_return(true)
        controller.instance_variable_set(:@item, item)

        allow(Account.current).to receive(:is_sandbox?).and_return(false)

        controller.params = ActionController::Parameters.new(
          catalog_item: { name: 'Updated' },
          action: 'update'
        )
        controller.send(:update)
        expect(controller.send(:flash)[:warning]).to be_nil
      end
    end
  end

  describe '#extract_checklist_template_mappings' do
    let(:catalog_item) { create_service_item(category.id) }

    before do
      controller.instance_variable_set(:@item, catalog_item)
    end

    context 'when mappings are present in params' do
      let(:mappings_array) do
        [
          {
            checklist_template_id: 1,
            checklistable_type: 'catalog_item',
            checklistable_id: catalog_item.id
          }
        ]
      end

      before do
        controller.params = ActionController::Parameters.new(
          catalog_item: {
            checklist_template_mappings: mappings_array.to_json
          }
        )
      end

      it 'returns hash with checklist_template_mappings key' do
        result = controller.send(:extract_checklist_template_mappings, catalog_item)
        expect(result).to eq(mappings_array)
      end

      it 'normalizes mappings to array' do
        result = controller.send(:extract_checklist_template_mappings, catalog_item)
        expect(result).to be_an(Array)
      end

      it 'sets checklistable_type if not present' do
        controller.params = ActionController::Parameters.new(
          catalog_item: {
            checklist_template_mappings: [{ checklist_template_id: 1 }].to_json
          }
        )
        result = controller.send(:extract_checklist_template_mappings, catalog_item)
        expect(result.first[:checklistable_type]).to eq('catalog_item')
      end

      it 'sets checklistable_id if not present' do
        controller.params = ActionController::Parameters.new(
          catalog_item: {
            checklist_template_mappings: [{ checklist_template_id: 1 }].to_json
          }
        )
        result = controller.send(:extract_checklist_template_mappings, catalog_item)
        expect(result.first[:checklistable_id]).to eq(catalog_item.id)
      end

      it 'converts keys to symbols' do
        result = controller.send(:extract_checklist_template_mappings, catalog_item)
        expect(result.first.keys).to all(be_a(Symbol))
      end
    end

    context 'when mappings are blank' do
      before do
        controller.params = ActionController::Parameters.new(
          catalog_item: {}
        )
      end

      it 'returns nil' do
        result = controller.send(:extract_checklist_template_mappings, catalog_item)
        expect(result).to be_nil
      end
    end

    context 'when mappings are not present in params' do
      before do
        controller.params = ActionController::Parameters.new({})
      end

      it 'returns nil' do
        result = controller.send(:extract_checklist_template_mappings, catalog_item)
        expect(result).to be_nil
      end
    end
  end

end
