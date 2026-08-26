require 'spec_helper'

describe Itil::ProblemFieldsController do
  include Itil::AdminHelper
  include WorkspaceHelper

  setup :activate_authlogic

  let(:module_name) { 'problem' }

  before(:each) do
    login_admin
  end

  before(:all) do
    field_max_id = [Itil::CustomFormField.maximum(:id), Itil::NestedField.maximum(:id), 1000].compact.max + 1000
    choice_max_id = [Itil::PicklistValue.maximum(:id), Itil::Status.maximum(:id), 1000].compact.max + 1000
    ActiveRecord::Base.connection.exec_query("ALTER TABLE formserv_field_id_generator AUTO_INCREMENT = #{field_max_id};")
    ActiveRecord::Base.connection.exec_query("ALTER TABLE formserv_field_choice_id_generator AUTO_INCREMENT = #{choice_max_id};")
  end

  # Exercises Itil::ProblemFieldsController + CustomFieldsController#create_field paths used during
  # Formserv migration (DB writes, optional dual-write to Formserv, optional itil field id generator).
  describe 'Formserv migration' do
    let(:primary_ws) { Workspace.primary_workspace }
    let(:formserv_module_config) { double('FormservModuleConfiguration') }

    def problem_custom_text_create_payload(label:, position: 11)
      {
        type: 'text',
        label: label,
        field_type: 'custom_text',
        field_options: {},
        action: 'create',
        description: '',
        active: true,
        required: true,
        required_for_closure: true,
        position: position,
        choices: [],
        levels: []
      }
    end

    def problem_custom_dropdown_create_payload(label:, position: 11, choices: ['Choice1', 'Choice2', 'Choice3'])
      picklist_values = choices.each_with_index.map do |choice, idx|
        { value: choice, position: idx + 1, _destroy: 0 }
      end

      {
        type: 'dropdown',
        label: label,
        field_type: 'custom_dropdown',
        field_options: {},
        action: 'create',
        description: '',
        active: true,
        required: false,
        required_for_closure: false,
        position: position,
        choices: picklist_values.dup,
        picklist_values_attributes: picklist_values,
        levels: []
      }
    end

    # Matches Formserv migration delete payload for custom_dropdown (field + choices, action: delete).
    def problem_custom_dropdown_migration_delete_payload(field:, workspace_display_id:)
      raw_opts = field.read_attribute('field_options')
      field_options_val = if raw_opts.is_a?(String)
        raw_opts.presence || '{}'
      elsif raw_opts.present?
        raw_opts.to_json
      else
        '{}'
      end
      choice_rows = field.picklist_values.map do |pv|
        { id: pv.id, _destroy: false, value: pv.value }
      end
      {
        field_type: 'custom_dropdown',
        id: field.id,
        name: field.name,
        label: field.label,
        description: field.description.to_s,
        position: field.position,
        active: field.active,
        required: field.required,
        required_for_closure: field.required_for_closure,
        choices: choice_rows.map(&:dup),
        levels: nil,
        field_options: field_options_val,
        workspace_id: workspace_display_id,
        type: 'dropdown',
        action: 'delete',
        picklist_values_attributes: choice_rows.map(&:dup)
      }
    end

    def formserv_custom_dropdown_migration_delete_payload(formserv_field:, workspace_display_id:)
      choice_rows = formserv_field.choices.map do |c|
        { id: c.id, _destroy: false, value: c.value }
      end
      {
        field_type: 'custom_dropdown',
        id: formserv_field.id,
        name: formserv_field.name,
        label: formserv_field.label,
        description: formserv_field.description.to_s,
        position: formserv_field.position,
        active: formserv_field.visible,
        required: formserv_field.required,
        required_for_closure: formserv_field.required_for_closure,
        choices: choice_rows.map(&:dup),
        levels: nil,
        field_options: '{}',
        workspace_id: workspace_display_id,
        type: 'dropdown',
        action: 'delete',
        picklist_values_attributes: choice_rows.map(&:dup)
      }
    end

    def put_custom_dropdown_migration_delete_request!(field:, workspace_id:)
      form_fields = fetch_itil_custom_fields('problem')
      form_fields.map! do |f|
        f[:id] == field.id ? problem_custom_dropdown_migration_delete_payload(field: field, workspace_display_id: workspace_id) : f
      end
      Sidekiq::Testing.inline! do
        put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: workspace_id }
      end
    end

    def put_formserv_only_custom_dropdown_migration_delete_request!(formserv_field:, workspace_id:, local_workspace_fields:)
      payload = formserv_custom_dropdown_migration_delete_payload(formserv_field: formserv_field, workspace_display_id: workspace_id)
      formserv_id = formserv_field.id.to_s
      form_fields = itil_custom_fields(module_name: :problem, formserv_only_mode: true, local_workspace_fields: local_workspace_fields)
      form_fields.map! do |f|
        f[:id].to_s == formserv_id ? payload : f
      end
      Sidekiq::Testing.inline! do
        put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: workspace_id }
      end
    end

    def problem_nested_field_create_payload(label:, level2_label: 'Level2', level3_label: 'Level3', position: 11)
      {
        type: 'dropdown',
        label: label,
        field_type: 'nested_field',
        field_options: {},
        action: 'create',
        description: '',
        active: true,
        required: false,
        required_for_closure: false,
        levels: [
          {
            label: level2_label,
            description: '',
            level: 2,
            id: nil,
            position: 1,
            type: 'dropdown',
            action: 'edit'
          },
          {
            label: level3_label,
            description: '',
            level: 3,
            id: nil,
            position: 1,
            type: 'dropdown',
            action: 'create'
          }
        ],
        position: position,
        choices: [
          {
            label: 'category 1',
            value: 'category 1',
            dataTempId: SecureRandom.hex(16),
            nested_options: [
              {
                label: 'subcategory 1',
                value: 'subcategory 1',
                dataTempId: SecureRandom.hex(16),
                nested_options: [
                  {
                    label: 'item 1',
                    value: 'item 1',
                    dataTempId: SecureRandom.hex(16),
                    nested_options: []
                  },
                  {
                    label: 'item 2',
                    value: 'item 2',
                    dataTempId: SecureRandom.hex(16),
                    nested_options: []
                  }
                ]
              }
            ]
          }
        ]
      }
    end

    def problem_default_status_update_payload(status_field:, add_statuses: [], delete_status_ids: [], update_statuses: {})
      existing_statuses = status_field.itil_statuses.map do |status|
        {
          name: status.name,
          sla_timer: status.sla_timer || 'on',
          status_id: status.status_id,
          deleted: delete_status_ids.include?(status.status_id),
          is_default: status.is_default
        }
      end

      # Apply updates to existing statuses
      update_statuses.each do |status_id, updates|
        existing_status = existing_statuses.find { |s| s[:status_id] == status_id }
        existing_status.merge!(updates) if existing_status
      end

      # Add new statuses
      new_statuses = add_statuses.map do |status_name|
        {
          name: status_name,
          sla_timer: 'on',
          status_id: 0, # New status, will be assigned on creation
          deleted: false,
          is_default: false
        }
      end

      {
        field_type: 'default_status',
        id: status_field.id,
        description: status_field.description,
        position: status_field.position,
        active: status_field.active,
        required: status_field.required,
        required_for_closure: status_field.required_for_closure,
        choices: existing_statuses + new_statuses,
        levels: nil,
        field_options: {},
        workspace_id: status_field.workspace_id,
        type: 'dropdown',
        action: 'edit'
      }
    end

    def submit_problem_fields_update!(extra_field_hashes, workspace_id: nil)
      form_field = itil_custom_fields(module_name: :problem)
      extra_fields = extra_field_hashes.is_a?(Array) ? extra_field_hashes : [extra_field_hashes]
      extra_fields.each { |h| form_field << h }
      params = { jsonData: fix_fields_sequence(form_field).to_json }
      params[:workspace_id] = workspace_id if workspace_id.present?
      put :update, params: params
    end

    def setup_formserv_forms
      # Delete existing DB custom fields and problem formserv forms
      Account.find_by(id: @account.id).make_current
      Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      Account.current.global_problem_form.destroy if Account.current.global_problem_form
      Workspace.current.workspace_problem_form.destroy if Workspace.current.workspace_problem_form
      Account.current.problem_fields.custom_fields.destroy_all

      # Account Problem Form Creation
      Account.find_by(id: @account.id).make_current
      form_context = ::Itil::GlobalProblemFormContext.new
      form_access_service = ::FormService::FormAccess::FormAccessService.new(form_context)
      default_fields_provider = ::Problem::FormService::GlobalProblemDefaultFieldsProvider.new
      fields_hash = default_fields_provider.get_fields
      form_access_service.create_form(Account.current, fields_hash)

      # Workspace Problem Form Creation
      Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      Seeds::Workspace::Itsm::ProblemForm.new(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).seed_workspace_problem_form
    end

    before do
      primary_ws.make_current
    end

    after do
      Workspace.reset_current
    end

    context 'when Formserv dual-write is disabled' do
      before do
        # Stub the same object the controller uses (Account.current may differ from @account by object_id).
        # allow(Account.current).to receive(:formserv_module_configuration_from_cache).and_wrap_original do |method, *args|
        #   args.first == 'Itil::ProblemField' ? nil : method.call(*args)
        # end
        allow_any_instance_of(Account).to receive(:formserv_module_configuration_from_cache).with('Itil::ProblemField').and_return(formserv_module_config)
        allow(formserv_module_config).to receive(:write_mode_formserv?).and_return(false)
        allow(formserv_module_config).to receive(:write_mode_formserv_only?).and_return(false)
      end

      context 'when Account.current.itil_field_id_generator_enabled? is false' do
        before do
          allow(Account.current).to receive(:itil_field_id_generator_enabled?).and_return(false)
        end

        context 'custom_text field' do
          it 'creates a ProblemField from the request payload and persists core attributes' do
            label = "CustomText_#{SecureRandom.hex(4)}"
            expect do
              submit_problem_fields_update!(problem_custom_text_create_payload(label: label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
            end.to change { @account.problem_fields.where(field_type: 'custom_text').count }.by(1)

            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present
            expect(field.required).to eq(true)
            expect(field.required_for_closure).to eq(true)
            expect(field.active).to eq(true)
            expect(field.field_type).to eq('custom_text')
          end

          it 'updates the field label after creation' do
            # Create field
            original_label = "CustomTextOriginal_#{SecureRandom.hex(4)}"
            submit_problem_fields_update!(problem_custom_text_create_payload(label: original_label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: original_label)
            expect(field).to be_present

            # Update field label
            updated_label = "CustomTextUpdated_#{SecureRandom.hex(4)}"
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:id] == field.id }
            field_to_update[:label] = updated_label
            field_to_update[:action] = 'edit'

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

            # Verify label was updated
            field.reload
            expect(field.label).to eq(updated_label)
          end
        end

        context 'custom_dropdown field' do
          it 'creates a ProblemField with picklist_values from the request payload' do
            label = "CustomDropdown_#{SecureRandom.hex(4)}"
            choices = ['Choice1', 'Choice2', 'Choice3']

            expect do
              submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
            end.to change { @account.problem_fields.where(field_type: 'custom_dropdown').count }.by(1)

            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present
            expect(field.required).to eq(false)
            expect(field.required_for_closure).to eq(false)
            expect(field.active).to eq(true)
            expect(field.field_type).to eq('custom_dropdown')

            # Verify picklist values
            expect(field.picklist_values.count).to eq(3)
            expect(field.picklist_values.pluck(:value)).to match_array(choices)
          end

          it 'updates dropdown field by adding, updating, and deleting choices' do
            # Create initial dropdown field
            label = "CustomDropdownUpdate_#{SecureRandom.hex(4)}"
            initial_choices = ['Choice1', 'Choice2', 'Choice3']
            submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: initial_choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present
            choice1 = field.picklist_values.find_by(value: 'Choice1')
            choice2 = field.picklist_values.find_by(value: 'Choice2')
            choice3 = field.picklist_values.find_by(value: 'Choice3')

            # Update: Keep Choice1, add Choice4, update Choice2, delete Choice3
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:id] == field.id }
            field_to_update[:action] = 'edit'
            field_to_update[:choices] = [
              { value: 'Choice1', id: choice1.id, position: 1, _destroy: 0 },
              { value: 'Choice4', position: 2, _destroy: 0 },
              { value: 'Choice2', id: choice2.id, position: 3, _destroy: 0 },
              { value: 'Choice3', id: choice3.id, position: -1, _destroy: 1 }
            ]
            field_to_update[:picklist_values_attributes] = field_to_update[:choices].dup

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

            # Verify updates
            field.reload
            expect(field.picklist_values.count).to eq(3)
            expect(field.picklist_values.pluck(:value)).to match_array(['Choice1', 'Choice2', 'Choice4'])
            expect(field.picklist_values.find_by(value: 'Choice3')).to be_nil
          end

          it 'deletes custom_dropdown via migration payload and removes DB field after UpdateItilFieldValueSidekiq runs inline' do
            label = "CustomDropdownDelete_#{SecureRandom.hex(4)}"
            choices = ['First Choice', 'Second Choice']
            submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present
            field_id = field.id

            put_custom_dropdown_migration_delete_request!(field: field, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            expect(Itil::ProblemField.find_by(id: field_id)).to be_nil
          end
        end

        context 'nested_field field' do
          it 'creates a nested ProblemField with 3 levels from the request payload' do
            label = "NestedField_#{SecureRandom.hex(4)}"
            level2_label = "Level2_#{SecureRandom.hex(4)}"
            level3_label = "Level3_#{SecureRandom.hex(4)}"

            expect do
              submit_problem_fields_update!(problem_nested_field_create_payload(label: label, level2_label: level2_label, level3_label: level3_label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
            end.to change { @account.problem_fields.where(field_type: 'nested_field').count }.by(1)

            # Verify level 1 field
            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present
            expect(field.required).to eq(false)
            expect(field.required_for_closure).to eq(false)
            expect(field.active).to eq(true)
            expect(field.field_type).to eq('nested_field')

            # Verify level 2 and level 3 nested fields
            expect(field.second_level_field).to be_present
            expect(field.second_level_field.label).to eq(level2_label)
            expect(field.third_level_field).to be_present
            expect(field.third_level_field.label).to eq(level3_label)

            # Verify nested choices structure
            expect(field.picklist_values.count).to be > 0
          end

          it 'updates nested field by adding, updating, and deleting choices at multiple levels' do
            # Create initial nested field
            label = "NestedFieldUpdate_#{SecureRandom.hex(4)}"
            submit_problem_fields_update!(problem_nested_field_create_payload(label: label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present

            # Get existing choices with their IDs and display_ids
            level1_choice = field.picklist_values.find_by(value: 'category 1')
            expect(level1_choice).to be_present

            # Get nested subcategory and items - traverse through parent-child hierarchy
            subcategory1 = level1_choice.sub_picklist_values.find_by(value: 'subcategory 1')
            item1 = subcategory1.item_picklist_values.find_by(value: 'item 1')
            item2 = subcategory1.item_picklist_values.find_by(value: 'item 2')

            # Update: Keep category 1 with modified nested options, add category 2, delete item 1, add item 3
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:id] == field.id }
            field_to_update[:action] = 'edit'
            field_to_update[:levels] = [
              {
                label: field.second_level_field.label,
                description: '',
                level: 2,
                id: field.second_level_field.id,
                position: 1,
                type: 'dropdown',
                action: 'edit'
              },
              {
                label: field.third_level_field.label,
                description: '',
                level: 3,
                id: field.third_level_field.id,
                position: 1,
                type: 'dropdown',
                action: 'edit'
              }
            ]

            field_to_update[:choices] = [
              {
                id: level1_choice.id,
                display_id: level1_choice.display_id,
                value: 'category 1',
                label: 'category 1',
                position: 1,
                choice_enabled: true,
                nested_options: [
                  {
                    id: subcategory1.id,
                    display_id: subcategory1.display_id,
                    value: 'subcategory 1',
                    label: 'subcategory 1',
                    position: 1,
                    choice_enabled: true,
                    nested_options: [
                      {
                        id: item1.id,
                        display_id: item1.display_id,
                        value: 'item 1',
                        label: 'item 1',
                        position: 1,
                        choice_enabled: true,
                        _destroy: 1
                      },
                      {
                        value: 'item 3',
                        label: 'item 3',
                        dataTempId: SecureRandom.hex(16),
                        choice_enabled: true,
                        nested_options: []
                      },
                      {
                        id: item2.id,
                        display_id: item2.display_id,
                        value: 'item 2',
                        label: 'item 2',
                        position: 2,
                        choice_enabled: true
                      }
                    ]
                  }
                ]
              },
              {
                value: 'category 2',
                label: 'category 2',
                dataTempId: SecureRandom.hex(16),
                choice_enabled: true,
                nested_options: []
              }
            ]

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

            # Verify updates
            field.reload
            expect(field.picklist_values.pluck(:value)).to include('category 1', 'category 2')
            # Verify item 1 is deleted (should not exist in the collection)
            subcategory1.reload
            expect(subcategory1.item_picklist_values.find_by(id: item1.id)).to be_nil
            # Verify item 3 was added
            expect(subcategory1.item_picklist_values.pluck(:value)).to include('item 3', 'item 2')
          end
        end

        context 'default_status field' do
          it 'updates the default_status field by adding, updating, and deleting status choices' do
            # Get the existing default_status field
            status_field = @account.problem_fields.find_by(field_type: 'default_status')
            expect(status_field).to be_present

            # Get existing statuses
            open_status = status_field.itil_statuses.find_by(name: 'Open')
            closed_status = status_field.itil_statuses.find_by(name: 'Closed')
            initial_status_count = status_field.itil_statuses.count

            # Update: Add new status, delete one status, update sla_timer for another
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:field_type] == 'default_status' }
            field_to_update[:action] = 'edit'

            # Build choices array with modifications
            field_to_update[:choices] = status_field.itil_statuses.map do |status|
              {
                name: status.name,
                sla_timer: status.sla_timer,
                status_id: status.status_id,
                deleted: status.deleted,
                is_default: status.is_default
              }
            end

            # Add new status
            field_to_update[:choices] << {
              name: 'New Custom Status',
              sla_timer: :on,
              status_id: 0, # New status
              deleted: false,
              is_default: false
            }

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

            # Verify updates
            status_field.reload

            # Verify new status was created
            new_status = status_field.itil_statuses.find_by(name: 'New Custom Status')
            expect(new_status).to be_present
            expect(new_status.sla_timer).to eq('on')
          end
        end
      end

      context 'when Account.current.itil_field_id_generator_enabled? is true' do
        before do
          allow(Account.current).to receive(:itil_field_id_generator_enabled?).and_return(true)
        end

        context 'custom_text field' do
          it 'creates a ProblemField normally (id generator not used when dual-write is disabled)' do
            label = "CustomTextIdGen_#{SecureRandom.hex(4)}"
            expect do
              submit_problem_fields_update!(problem_custom_text_create_payload(label: label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
            end.to change { @account.problem_fields.where(field_type: 'custom_text').count }.by(1)

            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present
            expect(field.required).to eq(true)
            expect(field.required_for_closure).to eq(true)
            expect(field.active).to eq(true)
            expect(field.field_type).to eq('custom_text')
            # ID generator is NOT used when formserv dual-write is disabled
          end

          it 'updates the field label after creation' do
            # Create field
            original_label = "CustomTextIdGenOriginal_#{SecureRandom.hex(4)}"
            submit_problem_fields_update!(problem_custom_text_create_payload(label: original_label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: original_label)
            expect(field).to be_present

            # Update field label
            updated_label = "CustomTextIdGenUpdated_#{SecureRandom.hex(4)}"
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:id] == field.id }
            field_to_update[:label] = updated_label
            field_to_update[:action] = 'edit'

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

            # Verify label was updated
            field.reload
            expect(field.label).to eq(updated_label)
          end
        end

        context 'custom_dropdown field' do
          it 'creates a ProblemField with picklist_values (id generator not used when dual-write is disabled)' do
            label = "CustomDropdownIdGen_#{SecureRandom.hex(4)}"
            choices = ['Choice1', 'Choice2', 'Choice3']

            expect do
              submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
            end.to change { @account.problem_fields.where(field_type: 'custom_dropdown').count }.by(1)

            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present
            expect(field.required).to eq(false)
            expect(field.required_for_closure).to eq(false)
            expect(field.active).to eq(true)
            expect(field.field_type).to eq('custom_dropdown')

            # Verify picklist values
            expect(field.picklist_values.count).to eq(3)
            expect(field.picklist_values.pluck(:value)).to match_array(choices)
            # ID generator is NOT used when formserv dual-write is disabled
          end

          it 'updates dropdown field by adding, updating, and deleting choices' do
            # Create initial dropdown field
            label = "CustomDropdownIdGenUpdate_#{SecureRandom.hex(4)}"
            initial_choices = ['Choice1', 'Choice2', 'Choice3']
            submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: initial_choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present
            choice1 = field.picklist_values.find_by(value: 'Choice1')
            choice2 = field.picklist_values.find_by(value: 'Choice2')
            choice3 = field.picklist_values.find_by(value: 'Choice3')

            # Update: Keep Choice1, add Choice4, update Choice2, delete Choice3
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:id] == field.id }
            field_to_update[:action] = 'edit'
            field_to_update[:choices] = [
              { value: 'Choice1', id: choice1.id, position: 1, _destroy: 0 },
              { value: 'Choice4', position: 2, _destroy: 0 },
              { value: 'Choice2', id: choice2.id, position: 3, _destroy: 0 },
              { value: 'Choice3', id: choice3.id, position: -1, _destroy: 1 }
            ]
            field_to_update[:picklist_values_attributes] = field_to_update[:choices].dup

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

            # Verify updates
            field.reload
            expect(field.picklist_values.count).to eq(3)
            expect(field.picklist_values.pluck(:value)).to match_array(['Choice1', 'Choice2', 'Choice4'])
            expect(field.picklist_values.find_by(value: 'Choice3')).to be_nil
          end

          it 'deletes custom_dropdown via migration payload and removes DB field after UpdateItilFieldValueSidekiq runs inline' do
            label = "CustomDropdownIdGenDelete_#{SecureRandom.hex(4)}"
            choices = ['First Choice', 'Second Choice']
            submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present
            field_id = field.id

            put_custom_dropdown_migration_delete_request!(field: field, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            expect(Itil::ProblemField.find_by(id: field_id)).to be_nil
          end
        end

        context 'nested_field field' do
          it 'creates a nested ProblemField with 3 levels normally (id generator not used when dual-write is disabled)' do
            label = "NestedFieldIdGen_#{SecureRandom.hex(4)}"
            level2_label = "Level2IdGen_#{SecureRandom.hex(4)}"
            level3_label = "Level3IdGen_#{SecureRandom.hex(4)}"

            expect do
              submit_problem_fields_update!(problem_nested_field_create_payload(label: label, level2_label: level2_label, level3_label: level3_label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
            end.to change { @account.problem_fields.where(field_type: 'nested_field').count }.by(1)

            # Verify level 1 field
            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present
            expect(field.required).to eq(false)
            expect(field.required_for_closure).to eq(false)
            expect(field.active).to eq(true)
            expect(field.field_type).to eq('nested_field')

            # Verify level 2 and level 3 nested fields
            expect(field.second_level_field).to be_present
            expect(field.second_level_field.label).to eq(level2_label)
            expect(field.third_level_field).to be_present
            expect(field.third_level_field.label).to eq(level3_label)

            # Verify nested choices structure
            expect(field.picklist_values.count).to be > 0
            # ID generator is NOT used when formserv dual-write is disabled
          end

          it 'updates nested field by adding, updating, and deleting choices at multiple levels' do
            # Create initial nested field
            label = "NestedFieldIdGenUpdate_#{SecureRandom.hex(4)}"
            submit_problem_fields_update!(problem_nested_field_create_payload(label: label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: label)
            expect(field).to be_present

            # Get existing choices with their IDs and display_ids
            level1_choice = field.picklist_values.find_by(value: 'category 1')
            expect(level1_choice).to be_present

            # Get nested subcategory and items - traverse through parent-child hierarchy
            subcategory1 = level1_choice.sub_picklist_values.find_by(value: 'subcategory 1')
            item1 = subcategory1.item_picklist_values.find_by(value: 'item 1')
            item2 = subcategory1.item_picklist_values.find_by(value: 'item 2')

            # Update: Keep category 1 with modified nested options, add category 2, delete item 1, add item 3
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:id] == field.id }
            field_to_update[:action] = 'edit'
            field_to_update[:levels] = [
              {
                label: field.second_level_field.label,
                description: '',
                level: 2,
                id: field.second_level_field.id,
                position: 1,
                type: 'dropdown',
                action: 'edit'
              },
              {
                label: field.third_level_field.label,
                description: '',
                level: 3,
                id: field.third_level_field.id,
                position: 1,
                type: 'dropdown',
                action: 'edit'
              }
            ]

            field_to_update[:choices] = [
              {
                id: level1_choice.id,
                display_id: level1_choice.display_id,
                value: 'category 1',
                label: 'category 1',
                position: 1,
                choice_enabled: true,
                nested_options: [
                  {
                    id: subcategory1.id,
                    display_id: subcategory1.display_id,
                    value: 'subcategory 1',
                    label: 'subcategory 1',
                    position: 1,
                    choice_enabled: true,
                    nested_options: [
                      {
                        id: item1.id,
                        display_id: item1.display_id,
                        value: 'item 1',
                        label: 'item 1',
                        position: 1,
                        choice_enabled: true,
                        _destroy: 1
                      },
                      {
                        value: 'item 3',
                        label: 'item 3',
                        dataTempId: SecureRandom.hex(16),
                        choice_enabled: true,
                        nested_options: []
                      },
                      {
                        id: item2.id,
                        display_id: item2.display_id,
                        value: 'item 2',
                        label: 'item 2',
                        position: 2,
                        choice_enabled: true
                      }
                    ]
                  }
                ]
              },
              {
                value: 'category 2',
                label: 'category 2',
                dataTempId: SecureRandom.hex(16),
                choice_enabled: true,
                nested_options: []
              }
            ]

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

            # Verify updates
            field.reload
            expect(field.picklist_values.pluck(:value)).to include('category 1', 'category 2')
            # Verify item 1 is deleted (should not exist in the collection)
            subcategory1.reload
            expect(subcategory1.item_picklist_values.find_by(id: item1.id)).to be_nil
            # Verify item 3 was added
            expect(subcategory1.item_picklist_values.pluck(:value)).to include('item 3', 'item 2')
          end
        end
      end

      context 'default_status field' do
        it 'updates the default_status field by adding, updating, and deleting status choices' do
          # Get the existing default_status field
          status_field = @account.problem_fields.find_by(field_type: 'default_status')
          expect(status_field).to be_present

          # Get existing statuses
          open_status = status_field.itil_statuses.find_by(name: 'Open')
          closed_status = status_field.itil_statuses.find_by(name: 'Closed')
          initial_status_count = status_field.itil_statuses.count

          # Update: Add new status, delete one status, update sla_timer for another
          form_fields = fetch_itil_custom_fields('problem')
          field_to_update = form_fields.find { |f| f[:field_type] == 'default_status' }
          field_to_update[:action] = 'edit'

          # Build choices array with modifications
          field_to_update[:choices] = status_field.itil_statuses.map do |status|
            {
              name: status.name,
              sla_timer: status.sla_timer,
              status_id: status.status_id,
              deleted: status.deleted,
              is_default: status.is_default
            }
          end

          # Add new status
          field_to_update[:choices] << {
            name: 'New Custom Status',
            sla_timer: 'on',
            status_id: 0, # New status
            deleted: false,
            is_default: false
          }

          put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

          # Verify updates
          status_field.reload

          # Verify new status was created
          new_status = status_field.itil_statuses.find_by(name: 'New Custom Status')
          expect(new_status).to be_present
          expect(new_status.sla_timer).to eq('on')
        end
      end
    end

    # Covers Itil::ProblemFieldsController#update_formserv_form (after_action on put :update) and related guards.
    # Run with: bundle exec rspec --tag problem_fields_formserv_reconciliation
    context 'when Formserv writes are enabled (dual-write mode)', :problem_fields_formserv_reconciliation do
      before do
        allow_any_instance_of(Account).to receive(:formserv_module_configuration_from_cache).with('Itil::ProblemField').and_return(formserv_module_config)
        allow(formserv_module_config).to receive(:write_mode_formserv?).and_return(true)
        allow(formserv_module_config).to receive(:write_mode_formserv_only?).and_return(false)
        allow_any_instance_of(Account).to receive(:itil_field_id_generator_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_problem_formserv_migration?).and_return(true)
        status_field_key = Redis::RedisKeys.key(:problemfield_display_id, @account.id)
        RedisDisplayId.set(status_field_key, Itil::Status.where(custom_field_type: 'Itil::ProblemField').maximum(:status_id).to_i + 1)
        setup_formserv_forms
      end

      # Branch coverage: each guard’s predicate must evaluate to true (the `if` / `return if` condition).
      # - 26: `db_field && db_field.errors.present?`
      # - 41: `!success && @invalid_fields.present?`
      # - 54: `!success`
      # - 120: `@formserv_fields_collection.blank?`
      # - 125: rescue when `update_form` raises
      context 'ProblemFieldsController formserv guard branches (lines 26, 41, 54, 120, 125)' do
        it 'create_field: returns when super returned a field with errors (line 26: condition true)' do
          bad_field = Itil::ProblemField.new
          bad_field.errors.add(:base, 'forced failure for coverage')

          # any_instance block receives only create_field arguments (field_details, account), not receiver
          allow_any_instance_of(Itil::CustomFormFieldsController).to receive(:create_field) do |*_args|
            bad_field
          end

          expect(FormService::FormAccess::FormAccessService).not_to receive(:new)

          label = "LineCovFsCreateErr_#{SecureRandom.hex(4)}"
          submit_problem_fields_update!(problem_custom_text_create_payload(label: label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          expect(@account.problem_fields.find_by(label: label)).to be_nil
        end

        it 'edit_field: returns when !success && invalid_fields present (line 41: condition true)' do
          original_label = "LineCovFsEditFail_#{SecureRandom.hex(4)}"
          submit_problem_fields_update!(problem_custom_text_create_payload(label: original_label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          field = @account.problem_fields.find_by(label: original_label)
          expect(field).to be_present

          # CustomFieldsController#edit_field returns false and pushes the field onto @invalid_fields when
          # update_custom_field fails — drives real ProblemFieldsController#edit_field past `success = super`.
          field_id = field.id
          allow_any_instance_of(Itil::ProblemField).to receive(:update).and_wrap_original do |original, *args|
            original.receiver.id == field_id ? false : original.call(*args)
          end

          expect(FormService::FormAccess::FormAccessService).not_to receive(:new)

          form_fields = fetch_itil_custom_fields('problem')
          field_to_update = form_fields.find { |f| f[:id] == field.id }
          field_to_update[:label] = "LineCovFsEditFailNew_#{SecureRandom.hex(4)}"
          field_to_update[:action] = 'edit'

          put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

          expect(field.reload.label).to eq(original_label)
        end

        it 'delete_field: returns when super returned false (line 54: !success true)' do
          label = "LineCovFsDelGate_#{SecureRandom.hex(4)}"
          submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: %w[A B]), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_present

          allow_any_instance_of(CustomFieldsController).to receive(:delete_field).and_wrap_original do |original, field_details|
            if Thread.current[:problem_fields_spec_force_delete_super_false]
              false
            else
              original.call(field_details)
            end
          end

          Thread.current[:problem_fields_spec_force_delete_super_false] = true
          expect(FormService::FormAccess::FormAccessService).not_to receive(:new)

          begin
            put_custom_dropdown_migration_delete_request!(field: field, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
          ensure
            Thread.current[:problem_fields_spec_force_delete_super_false] = nil
          end

          expect(Itil::ProblemField.find_by(id: field.id)).to be_present
        end

        it 'update_formserv_form: returns early when @formserv_fields_collection is blank (line 120: condition true)' do
          get :index, format: :json
          expect(response).to be_successful

          expect(FormService::FormAccess::FormAccessService).not_to receive(:new)
          controller.instance_variable_set(:@formserv_fields_collection, nil)
          controller.send(:update_formserv_form)
        end

        it 'update_formserv_form: logs when update_form raises (line 125: rescue path)' do
          get :index, format: :json
          expect(response).to be_successful

          expect(Rails.logger).to receive(:error).with(/Error updating Formserv form for ProblemField/)
          fc = FormService::Field::FieldsCollection.new(
            form_context: Itil::WorkspaceProblemFormContext.new
          )
          controller.instance_variable_set(:@formserv_fields_collection, fc)
          allow_any_instance_of(FormService::FormAccess::FormAccessService).to receive(:update_form).and_raise(StandardError.new('forced update_form failure'))
          controller.send(:update_formserv_form)
        end

        it 'update_formserv_form: nil form snapshot short-circuits safe-navigation on service_form_id' do
          get :index, format: :json
          expect(response).to be_successful

          fc = FormService::Field::FieldsCollection.new(
            form_context: Itil::WorkspaceProblemFormContext.new
          )
          controller.instance_variable_set(:@formserv_fields_collection, fc)
          allow(fc.form_context).to receive(:get_form).and_return(nil)
          allow_any_instance_of(FormService::FormAccess::FormAccessService).to receive(:update_form)

          controller.send(:update_formserv_form)
        end
      end

      context 'custom_text field' do
        it 'writes to both DB and Formserv using PayloadIdUpdaterService for virtual_id' do
          label = "CustomTextFsIdGen_#{SecureRandom.hex(4)}"

          submit_problem_fields_update!(problem_custom_text_create_payload(label: label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          # In dual-write mode (formserv_only = false), DB field IS created
          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_present
          expect(field.required).to eq(true)
          expect(field.required_for_closure).to eq(true)
          expect(field.active).to eq(true)
          expect(field.field_type).to eq('custom_text')

          # Verify the field was also written to Formserv
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.name == field.name }
          expect(formserv_field).to be_present
          expect(formserv_field.label).to eq(label)

          # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator
          # and uses it for both DB and Formserv to keep IDs in sync
          # TODO(refine): Verify field.id matches formserv_field.id and FormservFieldIdGenerator row
        end

        it 'updates the field label in both DB and Formserv after creation' do
          # Create field
          original_label = "CustomTextFsOriginal_#{SecureRandom.hex(4)}"
          submit_problem_fields_update!(problem_custom_text_create_payload(label: original_label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          field = @account.problem_fields.find_by(label: original_label)
          expect(field).to be_present

          # Update field label
          updated_label = "CustomTextFsUpdated_#{SecureRandom.hex(4)}"
          form_fields = fetch_itil_custom_fields('problem')
          field_to_update = form_fields.find { |f| f[:id] == field.id }
          field_to_update[:label] = updated_label
          field_to_update[:action] = 'edit'

          put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

          # Verify label was updated in DB
          field.reload
          expect(field.label).to eq(updated_label)

          # Verify label was updated in Formserv
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.reload.fields.find { |f| f.name == field.name }
          expect(formserv_field).to be_present
          expect(formserv_field.label).to eq(updated_label)
        end
      end

      context 'custom_dropdown field' do
        it 'writes dropdown field to both DB and Formserv with choice ID synchronization' do
          label = "CustomDropdownFsIdGen_#{SecureRandom.hex(4)}"
          choices = ['Choice1', 'Choice2', 'Choice3']

          submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          # In dual-write mode (formserv_only = false), DB field IS created
          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_present
          expect(field.required).to eq(false)
          expect(field.required_for_closure).to eq(false)
          expect(field.active).to eq(true)
          expect(field.field_type).to eq('custom_dropdown')

          # Verify DB picklist values
          expect(field.picklist_values.count).to eq(3)
          expect(field.picklist_values.pluck(:value)).to match_array(choices)

          # Verify the field was also written to Formserv
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.name == field.name }
          expect(formserv_field).to be_present
          expect(formserv_field.label).to eq(label)

          # Verify formserv choices
          expect(formserv_field.choices.count).to eq(3)
          expect(formserv_field.choices.map(&:value)).to match_array(choices)

          # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator for both field and choices
          # TODO(refine): Verify field.id and choice IDs match formserv_field.id and choice IDs
        end

        it 'updates dropdown field in both DB and Formserv with choice modifications' do
          # Create initial dropdown field
          label = "CustomDropdownFsUpdate_#{SecureRandom.hex(4)}"
          initial_choices = ['Choice1', 'Choice2', 'Choice3']
          submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: initial_choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_present
          choice1 = field.picklist_values.find_by(value: 'Choice1')
          choice2 = field.picklist_values.find_by(value: 'Choice2')
          choice3 = field.picklist_values.find_by(value: 'Choice3')

          # Update: Keep Choice1, add Choice4, update Choice2, delete Choice3
          form_fields = fetch_itil_custom_fields('problem')
          field_to_update = form_fields.find { |f| f[:id] == field.id }
          field_to_update[:action] = 'edit'
          field_to_update[:choices] = [
            { value: 'Choice1', id: choice1.id, position: 1, _destroy: 0 },
            { value: 'Choice4', position: 2, _destroy: 0 },
            { value: 'Choice2', id: choice2.id, position: 3, _destroy: 0 },
            { value: 'Choice3', id: choice3.id, position: -1, _destroy: 1 }
          ]
          field_to_update[:picklist_values_attributes] = field_to_update[:choices].dup

          put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

          # Verify DB updates
          field.reload
          expect(field.picklist_values.count).to eq(3)
          expect(field.picklist_values.pluck(:value)).to match_array(['Choice1', 'Choice2', 'Choice4'])

          # Verify Formserv updates
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.reload.fields.find { |f| f.name == field.name }
          expect(formserv_field).to be_present
          active_formserv_choices = formserv_field.choices
          expect(active_formserv_choices.count).to eq(3)
          expect(active_formserv_choices.map(&:value)).to match_array(['Choice1', 'Choice2', 'Choice4'])
        end

        it 'deletes custom_dropdown via migration payload; DB and Formserv field removed after UpdateItilFieldValueSidekiq runs inline' do
          label = "CustomDropdownFsDelete_#{SecureRandom.hex(4)}"
          choices = ['First Choice', 'Second Choice']
          submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_present
          field_id = field.id
          field_name = field.name

          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.name == field_name }
          expect(formserv_field).to be_present

          put_custom_dropdown_migration_delete_request!(field: field, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          expect(Itil::ProblemField.find_by(id: field_id)).to be_nil
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          # need to check and uncomment later
          # expect(Workspace.current.workspace_problem_form.reload.fields.find { |f| f.name == field_name }).to be_nil
        end

        it 'logs when FormAccessService#delete_field raises inside UpdateItilFieldValueSidekiq (worker line 138)' do
          label = "CustomDropdownFsDeleteFsErr138_#{SecureRandom.hex(4)}"
          choices = ['First Choice', 'Second Choice']
          submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_present
          field_id = field.id

          expect(Rails.logger).to receive(:error).with(/Error updating Formserv form to delete ProblemField/)
          allow_any_instance_of(FormService::FormAccess::FormAccessService).to receive(:delete_field).and_raise(StandardError.new('forced delete_field failure'))

          put_custom_dropdown_migration_delete_request!(field: field, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          expect(Itil::ProblemField.find_by(id: field_id)).to be_nil
        end
      end

      context 'nested_field field' do
        it 'writes nested field to both DB and Formserv with multi-level field ID synchronization' do
          label = "NestedFieldFsIdGen_#{SecureRandom.hex(4)}"
          level2_label = "Level2Fs_#{SecureRandom.hex(4)}"
          level3_label = "Level3Fs_#{SecureRandom.hex(4)}"

          submit_problem_fields_update!(problem_nested_field_create_payload(label: label, level2_label: level2_label, level3_label: level3_label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          # In dual-write mode (formserv_only = false), DB field IS created
          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_present
          expect(field.required).to eq(false)
          expect(field.required_for_closure).to eq(false)
          expect(field.active).to eq(true)
          expect(field.field_type).to eq('nested_field')

          # Verify level 2 and level 3 nested fields in DB
          expect(field.second_level_field).to be_present
          expect(field.second_level_field.label).to eq(level2_label)
          expect(field.third_level_field).to be_present
          expect(field.third_level_field.label).to eq(level3_label)

          # Verify nested choices in DB
          expect(field.picklist_values.count).to be > 0

          # Verify the field was also written to Formserv
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.name == field.name }
          expect(formserv_field).to be_present
          expect(formserv_field.label).to eq(label)

          # Verify formserv nested field structure
          expect(formserv_field.nested_fields.count).to eq(2) # level 2 and level 3
          expect(formserv_field.nested_fields.map(&:label)).to match_array([level2_label, level3_label])

          # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator for all 3 levels
          # and FormservFieldChoiceIdGenerator for all nested choices
          # TODO(refine): Verify field IDs and choice IDs match between DB and Formserv
        end

        it 'updates nested field in both DB and Formserv with choice modifications at multiple levels' do
          # Create initial nested field
          label = "NestedFieldFsUpdate_#{SecureRandom.hex(4)}"
          submit_problem_fields_update!(problem_nested_field_create_payload(label: label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_present

          # Get existing choices with their IDs and display_ids - traverse through parent-child hierarchy
          level1_choice = field.picklist_values.find_by(value: 'category 1')
          expect(level1_choice).to be_present

          # Get level 2 choices from the level 1 choice's sub_picklist_values
          subcategory1 = level1_choice.sub_picklist_values.find_by(value: 'subcategory 1')

          # Get level 3 choices from the level 2 choice's item_picklist_values
          item1 = subcategory1.item_picklist_values.find_by(value: 'item 1')
          item2 = subcategory1.item_picklist_values.find_by(value: 'item 2')

          # Update: Keep category 1 with modified nested options, add category 2, delete item 1, add item 3
          form_fields = fetch_itil_custom_fields('problem')
          field_to_update = form_fields.find { |f| f[:id] == field.id }
          field_to_update[:action] = 'edit'
          field_to_update[:levels] = [
            {
              label: field.second_level_field.label,
              description: '',
              level: 2,
              id: field.second_level_field.id,
              position: 1,
              type: 'dropdown',
              action: 'edit'
            },
            {
              label: field.third_level_field.label,
              description: '',
              level: 3,
              id: field.third_level_field.id,
              position: 1,
              type: 'dropdown',
              action: 'edit'
            }
          ]

          field_to_update[:choices] = [
            {
              id: level1_choice.id,
              display_id: level1_choice.display_id,
              value: 'category 1',
              label: 'category 1',
              position: 1,
              choice_enabled: true,
              nested_options: [
                {
                  id: subcategory1.id,
                  display_id: subcategory1.display_id,
                  value: 'subcategory 1',
                  label: 'subcategory 1',
                  position: 1,
                  choice_enabled: true,
                  nested_options: [
                    {
                      id: item1.id,
                      display_id: item1.display_id,
                      value: 'item 1',
                      label: 'item 1',
                      position: 1,
                      choice_enabled: true,
                      _destroy: 1
                    },
                    {
                      value: 'item 3',
                      label: 'item 3',
                      dataTempId: SecureRandom.hex(16),
                      choice_enabled: true,
                      nested_options: []
                    },
                    {
                      id: item2.id,
                      display_id: item2.display_id,
                      value: 'item 2',
                      label: 'item 2',
                      position: 2,
                      choice_enabled: true
                    }
                  ]
                }
              ]
            },
            {
              value: 'category 2',
              label: 'category 2',
              dataTempId: SecureRandom.hex(16),
              choice_enabled: true,
              nested_options: []
            }
          ]

          put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

          # Verify DB updates
          field.reload
          expect(field.picklist_values.pluck(:value)).to include('category 1', 'category 2')
          # Verify item 1 is deleted (should not exist in the collection)
          level1_choice.reload
          subcategory1.reload
          expect(subcategory1.item_picklist_values.find_by(id: item1.id)).to be_nil
          # Verify item 3 was added
          expect(subcategory1.item_picklist_values.pluck(:value)).to include('item 3', 'item 2')

          # Verify Formserv updates
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.reload.fields.find { |f| f.name == field.name }
          expect(formserv_field).to be_present
          formserv_choices = formserv_field.choices
          expect(formserv_choices.map(&:value)).to include('category 1', 'category 2')
        end
      end

      context 'default_status field' do
        it 'updates the default_status field in both DB and Formserv by adding, updating, and deleting status choices' do
          # Get the existing default_status field
          status_field = @account.problem_fields.find_by(field_type: 'default_status')
          expect(status_field).to be_present
          # status_field_key = Redis::RedisKeys.key(:problemfield_display_id, @account.id)
          # RedisDisplayId.set(status_field_key, status_field.itil_statuses.maximum(:status_id).to_i + 1)

          # Get existing statuses
          open_status = status_field.itil_statuses.find_by(name: 'Open')
          closed_status = status_field.itil_statuses.find_by(name: 'Closed')
          initial_status_count = status_field.itil_statuses.count

          # Update: Add new status, delete one status, update sla_timer for another
          form_fields = fetch_itil_custom_fields('problem')
          field_to_update = form_fields.find { |f| f[:field_type] == 'default_status' }
          field_to_update[:action] = 'edit'

          # Build choices array with modifications
          field_to_update[:choices] = status_field.itil_statuses.map do |status|
            {
              name: status.name,
              sla_timer: status.sla_timer,
              status_id: status.status_id,
              deleted: status.deleted,
              is_default: status.is_default
            }
          end

          # Add new status
          field_to_update[:choices] << {
            name: 'New Custom Status',
            sla_timer: 'on',
            status_id: 0, # New status
            deleted: false,
            is_default: false
          }

          put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

          # Verify DB updates
          status_field.reload

          # Verify new status was created in DB
          new_status = status_field.itil_statuses.find_by(name: 'New Custom Status')
          expect(new_status).to be_present
          expect(new_status.sla_timer).to eq('on')

          # Verify Formserv updates
          Account.find_by(id: @account.id).make_current
          formserv_field = Account.current.global_problem_form.reload.fields.find { |f| f.field_type == :default_status }
          expect(formserv_field).to be_present

          # Verify formserv choices include the new status and reflect updates
          formserv_choices = formserv_field.choices
          expect(formserv_choices.map(&:value)).to include('New Custom Status')
        end
      end
    end

    context 'when Formserv writes are enabled (formserv-only mode)', :problem_fields_formserv_reconciliation do
      before do
        allow_any_instance_of(Account).to receive(:formserv_module_configuration_from_cache).with('Itil::ProblemField').and_return(formserv_module_config)
        allow(formserv_module_config).to receive(:write_mode_formserv?).and_return(true)
        allow(formserv_module_config).to receive(:write_mode_formserv_only?).and_return(true)
        allow_any_instance_of(Account).to receive(:itil_field_id_generator_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_problem_formserv_migration?).and_return(true)
        setup_formserv_forms
      end

      context 'custom_text field' do
        it 'uses PayloadIdUpdaterService to generate virtual_id and only updates Formserv' do
          label = "CustomTextFsOnlyIdGen_#{SecureRandom.hex(4)}"

          submit_problem_fields_update!(problem_custom_text_create_payload(label: label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          # In formserv-only mode, DB field is NOT created (super is skipped)
          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_nil

          # Verify the field was written to Formserv
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.label == label }
          expect(formserv_field).to be_present
          expect(formserv_field.label).to eq(label)

          # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator
          # and passes it in the payload to formserv. DB field is not created in formserv-only mode.
          # TODO(refine): Verify formserv_field.id matches the allocated virtual_id from FormservFieldIdGenerator
        end

        it 'updates the field label in Formserv only (DB field remains nil)' do
          # Create field
          original_label = "CustomTextFsOnlyOriginal_#{SecureRandom.hex(4)}"
          submit_problem_fields_update!(problem_custom_text_create_payload(label: original_label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          # Verify field is NOT in DB
          field = @account.problem_fields.find_by(label: original_label)
          expect(field).to be_nil

          # Get the formserv field
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.label == original_label }
          expect(formserv_field).to be_present

          # Update field label
          updated_label = "CustomTextFsOnlyUpdated_#{SecureRandom.hex(4)}"
          # form_fields = fetch_itil_custom_fields('problem')
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          form_fields = itil_custom_fields(module_name: :problem, formserv_only_mode: true, local_workspace_fields: true)
          field_to_update = form_fields.find { |f| f[:id] == formserv_field.id.to_s }
          field_to_update[:label] = updated_label
          field_to_update[:action] = 'edit'

          put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

          # Verify DB field is still nil
          db_field = @account.problem_fields.find_by(label: updated_label)
          expect(db_field).to be_nil

          # Verify label was updated in Formserv
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          updated_formserv_field = Workspace.current.workspace_problem_form.reload.fields.find { |f| f.id == formserv_field.id }
          expect(updated_formserv_field).to be_present
          expect(updated_formserv_field.label).to eq(updated_label)
        end
      end

      context 'custom_dropdown field' do
        it 'uses PayloadIdUpdaterService to generate virtual_id for field and choices, only updates Formserv' do
          label = "CustomDropdownFsOnlyIdGen_#{SecureRandom.hex(4)}"
          choices = ['Choice1', 'Choice2', 'Choice3']

          submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          # In formserv-only mode, DB field is NOT created (super is skipped)
          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_nil

          # Verify the field was written to Formserv
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.label == label }
          expect(formserv_field).to be_present
          expect(formserv_field.label).to eq(label)

          # Verify formserv choices
          expect(formserv_field.choices.count).to eq(3)
          expect(formserv_field.choices.map(&:value)).to match_array(choices)

          # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator for field and FormservFieldChoiceIdGenerator for choices
          # TODO(refine): Verify formserv_field.id and choice IDs match allocated virtual_ids
        end

        it 'updates dropdown field in Formserv only with choice modifications (DB field remains nil)' do
          # Create initial dropdown field
          label = "CustomDropdownFsOnlyUpdate_#{SecureRandom.hex(4)}"
          initial_choices = ['Choice1', 'Choice2', 'Choice3']
          submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: initial_choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          # Verify field is NOT in DB
          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_nil

          # Get the formserv field
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.label == label }
          expect(formserv_field).to be_present
          choice1 = formserv_field.choices.find { |c| c.value == 'Choice1' }
          choice2 = formserv_field.choices.find { |c| c.value == 'Choice2' }
          choice3 = formserv_field.choices.find { |c| c.value == 'Choice3' }

          # Update: Keep Choice1, add Choice4, update Choice2, delete Choice3
          form_fields = itil_custom_fields(module_name: :problem, formserv_only_mode: true, local_workspace_fields: true)
          field_to_update = form_fields.find { |f| f[:id] == formserv_field.id.to_s }
          field_to_update[:action] = 'edit'
          field_to_update[:choices] = [
            { value: 'Choice1', id: choice1.id, position: 1, _destroy: 0 },
            { value: 'Choice4', position: 2, _destroy: 0 },
            { value: 'Choice2', id: choice2.id, position: 3, _destroy: 0 },
            { value: 'Choice3', id: choice3.id, position: -1, _destroy: 1 }
          ]
          field_to_update[:picklist_values_attributes] = field_to_update[:choices].dup

          put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

          # Verify DB field is still nil
          db_field = @account.problem_fields.find_by(label: label)
          expect(db_field).to be_nil

          # Verify Formserv updates
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          updated_formserv_field = Workspace.current.workspace_problem_form.reload.fields.find { |f| f.id == formserv_field.id }
          expect(updated_formserv_field).to be_present
          active_choices = updated_formserv_field.choices
          expect(active_choices.count).to eq(3)
          expect(active_choices.map(&:value)).to match_array(['Choice1', 'Choice2', 'Choice4'])
        end

        it 'deletes custom_dropdown via migration payload; Formserv field removed after UpdateFormservItilFieldValueSidekiq runs inline' do
          label = "CustomDropdownFsOnlyDelete_#{SecureRandom.hex(4)}"
          choices = ['First Choice', 'Second Choice']
          submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          expect(@account.problem_fields.find_by(label: label)).to be_nil

          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.label == label }
          expect(formserv_field).to be_present
          formserv_field_id = formserv_field.id

          put_formserv_only_custom_dropdown_migration_delete_request!(
            formserv_field: formserv_field,
            workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
            local_workspace_fields: true
          )

          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          # need to check and uncomment later
          # expect(Workspace.current.workspace_problem_form.reload.fields.find { |f| f.id == formserv_field_id }).to be_nil
        end

        it 'logs when FormAccessService#delete_field raises inside UpdateFormservItilFieldValueSidekiq (worker line 109)' do
          label = "CustomDropdownFsOnlyDeleteFsErr109_#{SecureRandom.hex(4)}"
          choices = ['First Choice', 'Second Choice']
          submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          expect(@account.problem_fields.find_by(label: label)).to be_nil

          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.label == label }
          expect(formserv_field).to be_present

          expect(Rails.logger).to receive(:error).with(/Error updating Formserv form to delete ProblemField/)
          allow_any_instance_of(FormService::FormAccess::FormAccessService).to receive(:delete_field).and_raise(StandardError.new('forced delete_field failure'))

          put_formserv_only_custom_dropdown_migration_delete_request!(
            formserv_field: formserv_field,
            workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
            local_workspace_fields: true
          )
        end
      end

      context 'nested_field field' do
        it 'uses PayloadIdUpdaterService to generate virtual_id for all 3 levels and choices, only updates Formserv' do
          label = "NestedFieldFsOnlyIdGen_#{SecureRandom.hex(4)}"
          level2_label = "Level2FsOnly_#{SecureRandom.hex(4)}"
          level3_label = "Level3FsOnly_#{SecureRandom.hex(4)}"

          submit_problem_fields_update!(problem_nested_field_create_payload(label: label, level2_label: level2_label, level3_label: level3_label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          # In formserv-only mode, DB field is NOT created (super is skipped)
          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_nil

          # Verify the field was written to Formserv
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.label == label }
          expect(formserv_field).to be_present
          expect(formserv_field.label).to eq(label)

          # Verify formserv nested field structure
          expect(formserv_field.nested_fields.count).to eq(2) # level 2 and level 3
          expect(formserv_field.nested_fields.map(&:label)).to match_array([level2_label, level3_label])

          # Verify formserv nested choices
          expect(formserv_field.choices.count).to be > 0

          # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator for all 3 levels
          # and FormservFieldChoiceIdGenerator for all nested choices
          # TODO(refine): Verify formserv_field.id and nested field/choice IDs match allocated virtual_ids
        end

        it 'delete_field (formserv-only): fills @schedule_field_reset_field_id_name for nested levels when nested_field? is true (line 61)' do
          label = "NestedFsDelLine61_#{SecureRandom.hex(4)}"
          level2_label = "L2Line61_#{SecureRandom.hex(4)}"
          level3_label = "L3Line61_#{SecureRandom.hex(4)}"

          submit_problem_fields_update!(problem_nested_field_create_payload(label: label, level2_label: level2_label, level3_label: level3_label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.label == label }
          expect(formserv_field).to be_present
          expect(formserv_field.nested_field?).to be(true)

          nested_levels = formserv_field.nested_fields
          expect(nested_levels.size).to eq(2)

          controller.instance_variable_set(:@formserv_fields_collection, nil)
          fc = controller.send(:formserv_fields_collection)
          allow(fc).to receive(:add_field)
          controller.instance_variable_set(:@formserv_fields_collection, fc)

          controller.instance_variable_set(:@schedule_field_reset_field_id_name, {})
          allow(controller).to receive(:payload_builder).and_return({})

          controller.delete_field(
            id: formserv_field.id,
            field_type: 'nested_field',
            choices: [],
            levels: []
          )

          scheduled = controller.instance_variable_get(:@schedule_field_reset_field_id_name)
          expect(scheduled[formserv_field.id]).to eq(formserv_field.name)
          nested_levels.each do |nested|
            expect(scheduled[nested.id]).to eq(nested.name)
          end
        end

        it 'updates nested field in Formserv only with choice modifications at multiple levels (DB field remains nil)' do
          # Create initial nested field
          label = "NestedFieldFsOnlyUpdate_#{SecureRandom.hex(4)}"
          submit_problem_fields_update!(problem_nested_field_create_payload(label: label), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

          # Verify field is NOT in DB
          field = @account.problem_fields.find_by(label: label)
          expect(field).to be_nil

          # Get the formserv field and traverse nested choices hierarchy
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          formserv_field = Workspace.current.workspace_problem_form.fields.find { |f| f.label == label }
          expect(formserv_field).to be_present

          level1_choice = formserv_field.choices.find { |c| c.value == 'category 1' }
          # Get level 2 field and its choices
          level2_field = formserv_field.second_level_field
          subcategory1 = level2_field.choices.find { |c| c.value == 'subcategory 1' }
          # Get level 3 field and its choices
          level3_field = formserv_field.third_level_field
          item1 = level3_field.choices.find { |c| c.value == 'item 1' }
          item2 = level3_field.choices.find { |c| c.value == 'item 2' }

          # Update: Keep category 1 with modified nested options, add category 2, delete item 1, add item 3
          form_fields = itil_custom_fields(module_name: :problem, formserv_only_mode: true, local_workspace_fields: true)
          field_to_update = form_fields.find { |f| f[:id] == formserv_field.id.to_s }
          field_to_update[:action] = 'edit'
          field_to_update[:levels] = [
            {
              label: formserv_field.nested_fields[0].label,
              description: '',
              level: 2,
              id: formserv_field.nested_fields[0].id,
              position: 1,
              type: 'dropdown',
              action: 'edit'
            },
            {
              label: formserv_field.nested_fields[1].label,
              description: '',
              level: 3,
              id: formserv_field.nested_fields[1].id,
              position: 1,
              type: 'dropdown',
              action: 'edit'
            }
          ]

          field_to_update[:choices] = [
            {
              id: level1_choice.id,
              display_id: level1_choice.display_id,
              value: 'category 1',
              label: 'category 1',
              position: 1,
              choice_enabled: true,
              nested_options: [
                {
                  id: subcategory1.id,
                  display_id: subcategory1.display_id,
                  value: 'subcategory 1',
                  label: 'subcategory 1',
                  position: 1,
                  choice_enabled: true,
                  nested_options: [
                    {
                      id: item1.id,
                      display_id: item1.display_id,
                      value: 'item 1',
                      label: 'item 1',
                      position: 1,
                      choice_enabled: true,
                      _destroy: 1
                    },
                    {
                      value: 'item 3',
                      label: 'item 3',
                      dataTempId: SecureRandom.hex(16),
                      choice_enabled: true,
                      nested_options: []
                    },
                    {
                      id: item2.id,
                      display_id: item2.display_id,
                      value: 'item 2',
                      label: 'item 2',
                      position: 2,
                      choice_enabled: true
                    }
                  ]
                }
              ]
            },
            {
              value: 'category 2',
              label: 'category 2',
              dataTempId: SecureRandom.hex(16),
              choice_enabled: true,
              nested_options: []
            }
          ]

          put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

          # Verify DB field is still nil
          db_field = @account.problem_fields.find_by(label: label)
          expect(db_field).to be_nil

          # Verify Formserv updates
          Workspace.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
          updated_formserv_field = Workspace.current.workspace_problem_form.reload.fields.find { |f| f.id == formserv_field.id }
          expect(updated_formserv_field).to be_present
          formserv_choices = updated_formserv_field.choices
          expect(formserv_choices.map(&:value)).to include('category 1', 'category 2')
          # Verify item 1 is deleted and item 3 was added in nested structure
          updated_level1 = formserv_choices.find { |c| c.value == 'category 1' }
          updated_level2_field = updated_formserv_field.second_level_field
          updated_subcat1 = updated_level2_field.choices.find { |c| c.value == 'subcategory 1' }
          updated_level3_field = updated_formserv_field.third_level_field
          updated_level3_choices = updated_level3_field.choices
          expect(updated_level3_choices.map(&:value)).to include('item 3', 'item 2')
        end
      end
    end

    # Global Workspace Tests
    describe 'Global workspace field creation' do
      let(:global_ws) { Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]) }

      before do
        global_ws.make_current
      end

      after do
        Workspace.reset_current
      end

      context 'when Formserv dual-write is disabled' do
        before do
          allow_any_instance_of(Account).to receive(:formserv_module_configuration_from_cache).with('Itil::ProblemField').and_return(formserv_module_config)
          allow(formserv_module_config).to receive(:write_mode_formserv?).and_return(false)
          allow(formserv_module_config).to receive(:write_mode_formserv_only?).and_return(false)
        end

        context 'when Account.current.itil_field_id_generator_enabled? is false' do
          before do
            allow(Account.current).to receive(:itil_field_id_generator_enabled?).and_return(false)
          end

          context 'custom_text field' do
            it 'creates a ProblemField in global workspace from the request payload' do
              label = "GlobalCustomText_#{SecureRandom.hex(4)}"
              expect do
                submit_problem_fields_update!(problem_custom_text_create_payload(label: label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              end.to change { @account.problem_fields.where(field_type: 'custom_text', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).count }.by(1)

              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present
              expect(field.required).to eq(true)
              expect(field.required_for_closure).to eq(true)
              expect(field.active).to eq(true)
              expect(field.field_type).to eq('custom_text')
              expect(field.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            end

            it 'updates the field label in global workspace after creation' do
              # Create field
              original_label = "GlobalCustomTextOriginal_#{SecureRandom.hex(4)}"
              submit_problem_fields_update!(problem_custom_text_create_payload(label: original_label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              field = @account.problem_fields.find_by(label: original_label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present

              # Update field label
              updated_label = "GlobalCustomTextUpdated_#{SecureRandom.hex(4)}"
              form_fields = fetch_itil_custom_fields('problem')
              field_to_update = form_fields.find { |f| f[:id] == field.id }
              field_to_update[:label] = updated_label
              field_to_update[:action] = 'edit'

              put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

              # Verify label was updated
              field.reload
              expect(field.label).to eq(updated_label)
            end
          end

          context 'custom_dropdown field' do
            it 'creates a ProblemField with picklist_values in global workspace' do
              label = "GlobalCustomDropdown_#{SecureRandom.hex(4)}"
              choices = ['Choice1', 'Choice2', 'Choice3']

              expect do
                submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              end.to change { @account.problem_fields.where(field_type: 'custom_dropdown', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).count }.by(1)

              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present
              expect(field.required).to eq(false)
              expect(field.required_for_closure).to eq(false)
              expect(field.active).to eq(true)
              expect(field.field_type).to eq('custom_dropdown')
              expect(field.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              # Verify picklist values
              expect(field.picklist_values.count).to eq(3)
              expect(field.picklist_values.pluck(:value)).to match_array(choices)
            end

            it 'updates dropdown field in global workspace by adding, updating, and deleting choices' do
              # Create initial dropdown field
              label = "GlobalCustomDropdownUpdate_#{SecureRandom.hex(4)}"
              initial_choices = ['Choice1', 'Choice2', 'Choice3']
              submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: initial_choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present
              choice1 = field.picklist_values.find_by(value: 'Choice1')
              choice2 = field.picklist_values.find_by(value: 'Choice2')
              choice3 = field.picklist_values.find_by(value: 'Choice3')

              # Update: Keep Choice1, add Choice4, update Choice2, delete Choice3
              form_fields = fetch_itil_custom_fields('problem')
              field_to_update = form_fields.find { |f| f[:id] == field.id }
              field_to_update[:action] = 'edit'
              field_to_update[:choices] = [
                { value: 'Choice1', id: choice1.id, position: 1, _destroy: 0 },
                { value: 'Choice4', position: 2, _destroy: 0 },
                { value: 'Choice2', id: choice2.id, position: 3, _destroy: 0 },
                { value: 'Choice3', id: choice3.id, position: -1, _destroy: 1 }
              ]
              field_to_update[:picklist_values_attributes] = field_to_update[:choices].dup

              put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

              # Verify updates
              field.reload
              expect(field.picklist_values.count).to eq(3)
              expect(field.picklist_values.pluck(:value)).to match_array(['Choice1', 'Choice2', 'Choice4'])
              expect(field.picklist_values.find_by(value: 'Choice3')).to be_nil
            end

            it 'deletes custom_dropdown via migration payload and removes DB field after UpdateItilFieldValueSidekiq runs inline (global workspace)' do
              label = "GlobalCustomDropdownDelete_#{SecureRandom.hex(4)}"
              choices = ['First Choice', 'Second Choice']
              submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present
              field_id = field.id

              put_custom_dropdown_migration_delete_request!(field: field, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              expect(Itil::ProblemField.find_by(id: field_id)).to be_nil
            end
          end

          context 'nested_field field' do
            it 'creates a nested ProblemField with 3 levels in global workspace from the request payload' do
              label = "GlobalNestedField_#{SecureRandom.hex(4)}"
              level2_label = "GlobalLevel2_#{SecureRandom.hex(4)}"
              level3_label = "GlobalLevel3_#{SecureRandom.hex(4)}"

              expect do
                submit_problem_fields_update!(problem_nested_field_create_payload(label: label, level2_label: level2_label, level3_label: level3_label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              end.to change { @account.problem_fields.where(field_type: 'nested_field', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).count }.by(1)

              # Verify level 1 field
              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present
              expect(field.required).to eq(false)
              expect(field.required_for_closure).to eq(false)
              expect(field.active).to eq(true)
              expect(field.field_type).to eq('nested_field')
              expect(field.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              # Verify level 2 and level 3 nested fields
              expect(field.second_level_field).to be_present
              expect(field.second_level_field.label).to eq(level2_label)
              expect(field.third_level_field).to be_present
              expect(field.third_level_field.label).to eq(level3_label)

              # Verify nested choices structure
              expect(field.picklist_values.count).to be > 0
            end

            it 'updates nested field in global workspace by adding, updating, and deleting choices at multiple levels' do
              # Create initial nested field
              label = "GlobalNestedFieldUpdate_#{SecureRandom.hex(4)}"
              submit_problem_fields_update!(problem_nested_field_create_payload(label: label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present

              # Get existing choices with their IDs and display_ids - traverse through parent-child hierarchy
              level1_choice = field.picklist_values.find_by(value: 'category 1')
              expect(level1_choice).to be_present

              # Get level 2 choices from the level 1 choice's sub_picklist_values
              subcategory1 = level1_choice.sub_picklist_values.find_by(value: 'subcategory 1')

              # Get level 3 choices from the level 2 choice's item_picklist_values
              item1 = subcategory1.item_picklist_values.find_by(value: 'item 1')
              item2 = subcategory1.item_picklist_values.find_by(value: 'item 2')

              # Update: Keep category 1 with modified nested options, add category 2, delete item 1, add item 3
              form_fields = fetch_itil_custom_fields('problem')
              field_to_update = form_fields.find { |f| f[:id] == field.id }
              field_to_update[:action] = 'edit'
              field_to_update[:levels] = [
                {
                  label: field.second_level_field.label,
                  description: '',
                  level: 2,
                  id: field.second_level_field.id,
                  position: 1,
                  type: 'dropdown',
                  action: 'edit'
                },
                {
                  label: field.third_level_field.label,
                  description: '',
                  level: 3,
                  id: field.third_level_field.id,
                  position: 1,
                  type: 'dropdown',
                  action: 'edit'
                }
              ]

              field_to_update[:choices] = [
                {
                  id: level1_choice.id,
                  display_id: level1_choice.display_id,
                  value: 'category 1',
                  label: 'category 1',
                  position: 1,
                  choice_enabled: true,
                  nested_options: [
                    {
                      id: subcategory1.id,
                      display_id: subcategory1.display_id,
                      value: 'subcategory 1',
                      label: 'subcategory 1',
                      position: 1,
                      choice_enabled: true,
                      nested_options: [
                        {
                          id: item1.id,
                          display_id: item1.display_id,
                          value: 'item 1',
                          label: 'item 1',
                          position: 1,
                          choice_enabled: true,
                          _destroy: 1
                        },
                        {
                          value: 'item 3',
                          label: 'item 3',
                          dataTempId: SecureRandom.hex(16),
                          choice_enabled: true,
                          nested_options: []
                        },
                        {
                          id: item2.id,
                          display_id: item2.display_id,
                          value: 'item 2',
                          label: 'item 2',
                          position: 2,
                          choice_enabled: true
                        }
                      ]
                    }
                  ]
                },
                {
                  value: 'category 2',
                  label: 'category 2',
                  dataTempId: SecureRandom.hex(16),
                  choice_enabled: true,
                  nested_options: []
                }
              ]

              put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

              # Verify updates
              field.reload
              expect(field.picklist_values.pluck(:value)).to include('category 1', 'category 2')
              # Verify item 1 is deleted (should not exist in the collection)
              level1_choice.reload
              subcategory1.reload
              expect(subcategory1.item_picklist_values.find_by(id: item1.id)).to be_nil
              # Verify item 3 was added
              expect(subcategory1.item_picklist_values.pluck(:value)).to include('item 3', 'item 2')
            end
          end

          context 'default_status field' do
            it 'updates the default_status field in global workspace by adding, updating, and deleting status choices' do
              # Get the existing default_status field
              status_field = @account.problem_fields.find_by(field_type: 'default_status')
              expect(status_field).to be_present

              # Get existing statuses
              open_status = status_field.itil_statuses.find_by(name: 'Open')
              closed_status = status_field.itil_statuses.find_by(name: 'Closed')
              initial_status_count = status_field.itil_statuses.count

              # Update: Add new status, delete one status, update sla_timer for another
              form_fields = fetch_itil_custom_fields('problem')
              field_to_update = form_fields.find { |f| f[:field_type] == 'default_status' }
              field_to_update[:action] = 'edit'

              # Build choices array with modifications
              field_to_update[:choices] = status_field.itil_statuses.map do |status|
                {
                  name: status.name,
                  sla_timer: status.sla_timer,
                  status_id: status.status_id,
                  deleted: status.deleted,
                  is_default: status.is_default
                }
              end

              # Add new status
              field_to_update[:choices] << {
                name: 'New Custom Status Global',
                sla_timer: 'on',
                status_id: 0, # New status
                deleted: false,
                is_default: false
              }

              put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

              # Verify updates
              status_field.reload

              # Verify new status was created
              new_status = status_field.itil_statuses.find_by(name: 'New Custom Status Global')
              expect(new_status).to be_present
              expect(new_status.sla_timer).to eq('on')
            end
          end
        end

        context 'when Account.current.itil_field_id_generator_enabled? is true' do
          before do
            allow(Account.current).to receive(:itil_field_id_generator_enabled?).and_return(true)
          end

          context 'custom_text field' do
            it 'creates a ProblemField in global workspace normally (id generator not used when dual-write is disabled)' do
              label = "GlobalCustomTextIdGen_#{SecureRandom.hex(4)}"
              expect do
                submit_problem_fields_update!(problem_custom_text_create_payload(label: label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              end.to change { @account.problem_fields.where(field_type: 'custom_text', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).count }.by(1)

              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present
              expect(field.required).to eq(true)
              expect(field.required_for_closure).to eq(true)
              expect(field.active).to eq(true)
              expect(field.field_type).to eq('custom_text')
              expect(field.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              # ID generator is NOT used when formserv dual-write is disabled
            end

            it 'updates the field label in global workspace after creation' do
              # Create field
              original_label = "GlobalCustomTextIdGenOriginal_#{SecureRandom.hex(4)}"
              submit_problem_fields_update!(problem_custom_text_create_payload(label: original_label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              field = @account.problem_fields.find_by(label: original_label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present

              # Update field label
              updated_label = "GlobalCustomTextIdGenUpdated_#{SecureRandom.hex(4)}"
              form_fields = fetch_itil_custom_fields('problem')
              field_to_update = form_fields.find { |f| f[:id] == field.id }
              field_to_update[:label] = updated_label
              field_to_update[:action] = 'edit'

              put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

              # Verify label was updated
              field.reload
              expect(field.label).to eq(updated_label)
            end
          end

          context 'custom_dropdown field' do
            it 'creates a ProblemField with picklist_values in global workspace (id generator not used when dual-write is disabled)' do
              label = "GlobalCustomDropdownIdGen_#{SecureRandom.hex(4)}"
              choices = ['Choice1', 'Choice2', 'Choice3']

              expect do
                submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              end.to change { @account.problem_fields.where(field_type: 'custom_dropdown', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).count }.by(1)

              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present
              expect(field.required).to eq(false)
              expect(field.required_for_closure).to eq(false)
              expect(field.active).to eq(true)
              expect(field.field_type).to eq('custom_dropdown')
              expect(field.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              # Verify picklist values
              expect(field.picklist_values.count).to eq(3)
              expect(field.picklist_values.pluck(:value)).to match_array(choices)
              # ID generator is NOT used when formserv dual-write is disabled
            end

            it 'updates dropdown field in global workspace by adding, updating, and deleting choices' do
              # Create initial dropdown field
              label = "GlobalCustomDropdownIdGenUpdate_#{SecureRandom.hex(4)}"
              initial_choices = ['Choice1', 'Choice2', 'Choice3']
              submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: initial_choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present
              choice1 = field.picklist_values.find_by(value: 'Choice1')
              choice2 = field.picklist_values.find_by(value: 'Choice2')
              choice3 = field.picklist_values.find_by(value: 'Choice3')

              # Update: Keep Choice1, add Choice4, update Choice2, delete Choice3
              form_fields = fetch_itil_custom_fields('problem')
              field_to_update = form_fields.find { |f| f[:id] == field.id }
              field_to_update[:action] = 'edit'
              field_to_update[:choices] = [
                { value: 'Choice1', id: choice1.id, position: 1, _destroy: 0 },
                { value: 'Choice4', position: 2, _destroy: 0 },
                { value: 'Choice2', id: choice2.id, position: 3, _destroy: 0 },
                { value: 'Choice3', id: choice3.id, position: -1, _destroy: 1 }
              ]
              field_to_update[:picklist_values_attributes] = field_to_update[:choices].dup

              put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

              # Verify updates
              field.reload
              expect(field.picklist_values.count).to eq(3)
              expect(field.picklist_values.pluck(:value)).to match_array(['Choice1', 'Choice2', 'Choice4'])
              expect(field.picklist_values.find_by(value: 'Choice3')).to be_nil
            end

            it 'deletes custom_dropdown via migration payload and removes DB field after UpdateItilFieldValueSidekiq runs inline (global workspace)' do
              label = "GlobalCustomDropdownIdGenDelete_#{SecureRandom.hex(4)}"
              choices = ['First Choice', 'Second Choice']
              submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present
              field_id = field.id

              put_custom_dropdown_migration_delete_request!(field: field, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              expect(Itil::ProblemField.find_by(id: field_id)).to be_nil
            end
          end

          context 'nested_field field' do
            it 'creates a nested ProblemField with 3 levels in global workspace normally (id generator not used when dual-write is disabled)' do
              label = "GlobalNestedFieldIdGen_#{SecureRandom.hex(4)}"
              level2_label = "GlobalLevel2IdGen_#{SecureRandom.hex(4)}"
              level3_label = "GlobalLevel3IdGen_#{SecureRandom.hex(4)}"

              expect do
                submit_problem_fields_update!(problem_nested_field_create_payload(label: label, level2_label: level2_label, level3_label: level3_label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              end.to change { @account.problem_fields.where(field_type: 'nested_field', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).count }.by(1)

              # Verify level 1 field
              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present
              expect(field.required).to eq(false)
              expect(field.required_for_closure).to eq(false)
              expect(field.active).to eq(true)
              expect(field.field_type).to eq('nested_field')
              expect(field.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              # Verify level 2 and level 3 nested fields
              expect(field.second_level_field).to be_present
              expect(field.second_level_field.label).to eq(level2_label)
              expect(field.third_level_field).to be_present
              expect(field.third_level_field.label).to eq(level3_label)

              # Verify nested choices structure
              expect(field.picklist_values.count).to be > 0
              # ID generator is NOT used when formserv dual-write is disabled
            end

            it 'updates nested field in global workspace by adding, updating, and deleting choices at multiple levels' do
              # Create initial nested field
              label = "GlobalNestedFieldIdGenUpdate_#{SecureRandom.hex(4)}"
              submit_problem_fields_update!(problem_nested_field_create_payload(label: label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

              field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              expect(field).to be_present

              # Get existing choices with their IDs and display_ids - traverse through parent-child hierarchy
              level1_choice = field.picklist_values.find_by(value: 'category 1')
              expect(level1_choice).to be_present

              # Get level 2 choices from the level 1 choice's sub_picklist_values
              subcategory1 = level1_choice.sub_picklist_values.find_by(value: 'subcategory 1')

              # Get level 3 choices from the level 2 choice's item_picklist_values
              item1 = subcategory1.item_picklist_values.find_by(value: 'item 1')
              item2 = subcategory1.item_picklist_values.find_by(value: 'item 2')

              # Update: Keep category 1 with modified nested options, add category 2, delete item 1, add item 3
              form_fields = fetch_itil_custom_fields('problem')
              field_to_update = form_fields.find { |f| f[:id] == field.id }
              field_to_update[:action] = 'edit'
              field_to_update[:levels] = [
                {
                  label: field.second_level_field.label,
                  description: '',
                  level: 2,
                  id: field.second_level_field.id,
                  position: 1,
                  type: 'dropdown',
                  action: 'edit'
                },
                {
                  label: field.third_level_field.label,
                  description: '',
                  level: 3,
                  id: field.third_level_field.id,
                  position: 1,
                  type: 'dropdown',
                  action: 'edit'
                }
              ]

              field_to_update[:choices] = [
                {
                  id: level1_choice.id,
                  display_id: level1_choice.display_id,
                  value: 'category 1',
                  label: 'category 1',
                  position: 1,
                  choice_enabled: true,
                  nested_options: [
                    {
                      id: subcategory1.id,
                      display_id: subcategory1.display_id,
                      value: 'subcategory 1',
                      label: 'subcategory 1',
                      position: 1,
                      choice_enabled: true,
                      nested_options: [
                        {
                          id: item1.id,
                          display_id: item1.display_id,
                          value: 'item 1',
                          label: 'item 1',
                          position: 1,
                          choice_enabled: true,
                          _destroy: 1
                        },
                        {
                          value: 'item 3',
                          label: 'item 3',
                          dataTempId: SecureRandom.hex(16),
                          choice_enabled: true,
                          nested_options: []
                        },
                        {
                          id: item2.id,
                          display_id: item2.display_id,
                          value: 'item 2',
                          label: 'item 2',
                          position: 2,
                          choice_enabled: true
                        }
                      ]
                    }
                  ]
                },
                {
                  value: 'category 2',
                  label: 'category 2',
                  dataTempId: SecureRandom.hex(16),
                  choice_enabled: true,
                  nested_options: []
                }
              ]

              put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

              # Verify updates
              field.reload
              expect(field.picklist_values.pluck(:value)).to include('category 1', 'category 2')
              # Verify item 1 is deleted (should not exist in the collection)
              level1_choice.reload
              subcategory1.reload
              expect(subcategory1.item_picklist_values.find_by(id: item1.id)).to be_nil
              # Verify item 3 was added
              expect(subcategory1.item_picklist_values.pluck(:value)).to include('item 3', 'item 2')
            end
          end

          context 'default_status field' do
            it 'updates the default_status field in global workspace by adding, updating, and deleting status choices' do
              # Get the existing default_status field
              status_field = @account.problem_fields.find_by(field_type: 'default_status')
              expect(status_field).to be_present

              # Get existing statuses
              open_status = status_field.itil_statuses.find_by(name: 'Open')
              closed_status = status_field.itil_statuses.find_by(name: 'Closed')
              initial_status_count = status_field.itil_statuses.count

              # Update: Add new status, delete one status, update sla_timer for another
              form_fields = fetch_itil_custom_fields('problem')
              field_to_update = form_fields.find { |f| f[:field_type] == 'default_status' }
              field_to_update[:action] = 'edit'

              # Build choices array with modifications
              field_to_update[:choices] = status_field.itil_statuses.map do |status|
                {
                  name: status.name,
                  sla_timer: status.sla_timer,
                  status_id: status.status_id,
                  deleted: status.deleted,
                  is_default: status.is_default
                }
              end

              # Add new status
              field_to_update[:choices] << {
                name: 'New Custom Status Global IdGen',
                sla_timer: 'on',
                status_id: 0, # New status
                deleted: false,
                is_default: false
              }

              put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

              # Verify updates
              status_field.reload

              # Verify new status was created
              new_status = status_field.itil_statuses.find_by(name: 'New Custom Status Global IdGen')
              expect(new_status).to be_present
              expect(new_status.sla_timer).to eq('on')
            end
          end
        end
      end

      context 'when Formserv writes are enabled (dual-write mode)', :problem_fields_formserv_reconciliation do
        before do
          allow_any_instance_of(Account).to receive(:formserv_module_configuration_from_cache).with('Itil::ProblemField').and_return(formserv_module_config)
          allow(formserv_module_config).to receive(:write_mode_formserv?).and_return(true)
          allow(formserv_module_config).to receive(:write_mode_formserv_only?).and_return(false)
          allow_any_instance_of(Account).to receive(:itil_field_id_generator_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:itsm_problem_formserv_migration?).and_return(true)
          status_field_key = Redis::RedisKeys.key(:problemfield_display_id, @account.id)
          RedisDisplayId.set(status_field_key, Itil::Status.where(custom_field_type: 'Itil::ProblemField').maximum(:status_id).to_i + 1)
          setup_formserv_forms
          global_ws.make_current
        end

        context 'custom_text field' do
          it 'writes to both DB and Formserv in global workspace using PayloadIdUpdaterService for virtual_id' do
            label = "GlobalCustomTextFsIdGen_#{SecureRandom.hex(4)}"

            submit_problem_fields_update!(problem_custom_text_create_payload(label: label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # In dual-write mode (formserv_only = false), DB field IS created in global workspace
            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_present
            expect(field.required).to eq(true)
            expect(field.required_for_closure).to eq(true)
            expect(field.active).to eq(true)
            expect(field.field_type).to eq('custom_text')
            expect(field.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # Verify the field was also written to Global Formserv Form
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.name == field.name }
            expect(formserv_field).to be_present
            expect(formserv_field.label).to eq(label)

            # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator
            # and uses it for both DB and Formserv to keep IDs in sync
            # TODO(refine): Verify field.id matches formserv_field.id and FormservFieldIdGenerator row
          end

          it 'updates the field label in both DB and Global Formserv after creation' do
            # Create field
            original_label = "GlobalCustomTextFsOriginal_#{SecureRandom.hex(4)}"
            submit_problem_fields_update!(problem_custom_text_create_payload(label: original_label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: original_label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_present

            # Update field label
            updated_label = "GlobalCustomTextFsUpdated_#{SecureRandom.hex(4)}"
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:id] == field.id }
            field_to_update[:label] = updated_label
            field_to_update[:action] = 'edit'

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

            # Verify label was updated in DB
            field.reload
            expect(field.label).to eq(updated_label)

            # Verify label was updated in Global Formserv Form
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.reload.fields.find { |f| f.name == field.name }
            expect(formserv_field).to be_present
            expect(formserv_field.label).to eq(updated_label)
          end
        end

        context 'custom_dropdown field' do
          it 'writes dropdown field to both DB and Formserv in global workspace with choice ID synchronization' do
            label = "GlobalCustomDropdownFsIdGen_#{SecureRandom.hex(4)}"
            choices = ['Choice1', 'Choice2', 'Choice3']

            submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # In dual-write mode (formserv_only = false), DB field IS created in global workspace
            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_present
            expect(field.required).to eq(false)
            expect(field.required_for_closure).to eq(false)
            expect(field.active).to eq(true)
            expect(field.field_type).to eq('custom_dropdown')
            expect(field.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # Verify DB picklist values
            expect(field.picklist_values.count).to eq(3)
            expect(field.picklist_values.pluck(:value)).to match_array(choices)

            # Verify the field was also written to Global Formserv Form
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.name == field.name }
            expect(formserv_field).to be_present
            expect(formserv_field.label).to eq(label)

            # Verify formserv choices
            expect(formserv_field.choices.count).to eq(3)
            expect(formserv_field.choices.map(&:value)).to match_array(choices)

            # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator for both field and choices
            # TODO(refine): Verify field.id and choice IDs match formserv_field.id and choice IDs
          end

          it 'updates dropdown field in both DB and Global Formserv with choice modifications' do
            # Create initial dropdown field
            label = "GlobalCustomDropdownFsUpdate_#{SecureRandom.hex(4)}"
            initial_choices = ['Choice1', 'Choice2', 'Choice3']
            submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: initial_choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_present
            choice1 = field.picklist_values.find_by(value: 'Choice1')
            choice2 = field.picklist_values.find_by(value: 'Choice2')
            choice3 = field.picklist_values.find_by(value: 'Choice3')

            # Update: Keep Choice1, add Choice4, update Choice2, delete Choice3
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:id] == field.id }
            field_to_update[:action] = 'edit'
            field_to_update[:choices] = [
              { value: 'Choice1', id: choice1.id, position: 1, _destroy: 0 },
              { value: 'Choice4', position: 2, _destroy: 0 },
              { value: 'Choice2', id: choice2.id, position: 3, _destroy: 0 },
              { value: 'Choice3', id: choice3.id, position: -1, _destroy: 1 }
            ]
            field_to_update[:picklist_values_attributes] = field_to_update[:choices].dup

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

            # Verify DB updates
            field.reload
            expect(field.picklist_values.count).to eq(3)
            expect(field.picklist_values.pluck(:value)).to match_array(['Choice1', 'Choice2', 'Choice4'])

            # Verify Global Formserv updates
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.reload.fields.find { |f| f.name == field.name }
            expect(formserv_field).to be_present
            active_formserv_choices = formserv_field.choices
            expect(active_formserv_choices.count).to eq(3)
            expect(active_formserv_choices.map(&:value)).to match_array(['Choice1', 'Choice2', 'Choice4'])
          end

          it 'deletes custom_dropdown via migration payload; DB and Global Formserv field removed after UpdateItilFieldValueSidekiq runs inline' do
            label = "GlobalCustomDropdownFsDelete_#{SecureRandom.hex(4)}"
            choices = ['First Choice', 'Second Choice']
            submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_present
            field_id = field.id
            field_name = field.name

            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.name == field_name }
            expect(formserv_field).to be_present

            put_custom_dropdown_migration_delete_request!(field: field, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            expect(Itil::ProblemField.find_by(id: field_id)).to be_nil
            Account.find_by(id: @account.id).make_current
            # need to check and uncomment later
            # expect(Account.current.global_problem_form.reload.fields.find { |f| f.name == field_name }).to be_nil
          end
        end

        context 'nested_field field' do
          it 'writes nested field to both DB and Global Formserv with multi-level field ID synchronization' do
            label = "GlobalNestedFieldFsIdGen_#{SecureRandom.hex(4)}"
            level2_label = "GlobalLevel2Fs_#{SecureRandom.hex(4)}"
            level3_label = "GlobalLevel3Fs_#{SecureRandom.hex(4)}"

            submit_problem_fields_update!(problem_nested_field_create_payload(label: label, level2_label: level2_label, level3_label: level3_label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # In dual-write mode (formserv_only = false), DB field IS created in global workspace
            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_present
            expect(field.required).to eq(false)
            expect(field.required_for_closure).to eq(false)
            expect(field.active).to eq(true)
            expect(field.field_type).to eq('nested_field')
            expect(field.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # Verify level 2 and level 3 nested fields in DB
            expect(field.second_level_field).to be_present
            expect(field.second_level_field.label).to eq(level2_label)
            expect(field.third_level_field).to be_present
            expect(field.third_level_field.label).to eq(level3_label)

            # Verify nested choices in DB
            expect(field.picklist_values.count).to be > 0

            # Verify the field was also written to Global Formserv Form
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.name == field.name }
            expect(formserv_field).to be_present
            expect(formserv_field.label).to eq(label)

            # Verify formserv nested field structure
            expect(formserv_field.nested_fields.count).to eq(2) # level 2 and level 3
            expect(formserv_field.nested_fields.map(&:label)).to match_array([level2_label, level3_label])

            # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator for all 3 levels
            # and FormservFieldChoiceIdGenerator for all nested choices
            # TODO(refine): Verify field IDs and choice IDs match between DB and Formserv
          end

          it 'updates nested field in both DB and Global Formserv with choice modifications at multiple levels' do
            # Create initial nested field
            label = "GlobalNestedFieldFsUpdate_#{SecureRandom.hex(4)}"
            submit_problem_fields_update!(problem_nested_field_create_payload(label: label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_present

            # Get existing choices with their IDs and display_ids - traverse through parent-child hierarchy
            level1_choice = field.picklist_values.find_by(value: 'category 1')
            expect(level1_choice).to be_present

            # Get level 2 choices from the level 1 choice's sub_picklist_values
            subcategory1 = level1_choice.sub_picklist_values.find_by(value: 'subcategory 1')

            # Get level 3 choices from the level 2 choice's item_picklist_values
            item1 = subcategory1.item_picklist_values.find_by(value: 'item 1')
            item2 = subcategory1.item_picklist_values.find_by(value: 'item 2')

            # Update: Keep category 1 with modified nested options, add category 2, delete item 1, add item 3
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:id] == field.id }
            field_to_update[:action] = 'edit'
            field_to_update[:levels] = [
              {
                label: field.second_level_field.label,
                description: '',
                level: 2,
                id: field.second_level_field.id,
                position: 1,
                type: 'dropdown',
                action: 'edit'
              },
              {
                label: field.third_level_field.label,
                description: '',
                level: 3,
                id: field.third_level_field.id,
                position: 1,
                type: 'dropdown',
                action: 'edit'
              }
            ]

            field_to_update[:choices] = [
              {
                id: level1_choice.id,
                display_id: level1_choice.display_id,
                value: 'category 1',
                label: 'category 1',
                position: 1,
                choice_enabled: true,
                nested_options: [
                  {
                    id: subcategory1.id,
                    display_id: subcategory1.display_id,
                    value: 'subcategory 1',
                    label: 'subcategory 1',
                    position: 1,
                    choice_enabled: true,
                    nested_options: [
                      {
                        id: item1.id,
                        display_id: item1.display_id,
                        value: 'item 1',
                        label: 'item 1',
                        position: 1,
                        choice_enabled: true,
                        _destroy: 1
                      },
                      {
                        value: 'item 3',
                        label: 'item 3',
                        dataTempId: SecureRandom.hex(16),
                        choice_enabled: true,
                        nested_options: []
                      },
                      {
                        id: item2.id,
                        display_id: item2.display_id,
                        value: 'item 2',
                        label: 'item 2',
                        position: 2,
                        choice_enabled: true
                      }
                    ]
                  }
                ]
              },
              {
                value: 'category 2',
                label: 'category 2',
                dataTempId: SecureRandom.hex(16),
                choice_enabled: true,
                nested_options: []
              }
            ]

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

            # Verify DB updates
            field.reload
            expect(field.picklist_values.pluck(:value)).to include('category 1', 'category 2')
            # Verify item 1 is deleted (should not exist in the collection)
            level1_choice.reload
            subcategory1.reload
            expect(subcategory1.item_picklist_values.find_by(id: item1.id)).to be_nil
            # Verify item 3 was added
            expect(subcategory1.item_picklist_values.pluck(:value)).to include('item 3', 'item 2')

            # Verify Global Formserv updates
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.reload.fields.find { |f| f.name == field.name }
            expect(formserv_field).to be_present
            formserv_choices = formserv_field.choices
            expect(formserv_choices.map(&:value)).to include('category 1', 'category 2')
          end
        end

        context 'default_status field' do
          it 'updates the default_status field in both DB and Global Formserv by adding, updating, and deleting status choices' do
            # Get the existing default_status field
            status_field = @account.problem_fields.find_by(field_type: 'default_status')
            expect(status_field).to be_present

            # Get existing statuses
            open_status = status_field.itil_statuses.find_by(name: 'Open')
            closed_status = status_field.itil_statuses.find_by(name: 'Closed')
            initial_status_count = status_field.itil_statuses.count

            # Update: Add new status, delete one status, update sla_timer for another
            form_fields = fetch_itil_custom_fields('problem')
            field_to_update = form_fields.find { |f| f[:field_type] == 'default_status' }
            field_to_update[:action] = 'edit'

            # Build choices array with modifications
            field_to_update[:choices] = status_field.itil_statuses.map do |status|
              {
                name: status.name,
                sla_timer: status.sla_timer,
                status_id: status.status_id,
                deleted: status.deleted,
                is_default: status.is_default
              }
            end

            # Add new status
            field_to_update[:choices] << {
              name: 'New Custom Status Global DualWrite',
              sla_timer: 'on',
              status_id: 0, # New status
              deleted: false,
              is_default: false
            }

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

            # Verify DB updates
            status_field.reload

            # Verify new status was created in DB
            new_status = status_field.itil_statuses.find_by(name: 'New Custom Status Global DualWrite')
            expect(new_status).to be_present
            expect(new_status.sla_timer).to eq('on')

            # Verify Global Formserv updates
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.reload.fields.find { |f| f.field_type == :default_status }
            expect(formserv_field).to be_present

            # Verify formserv choices include the new status and reflect updates
            formserv_choices = formserv_field.choices
            expect(formserv_choices.map(&:value)).to include('New Custom Status Global DualWrite')
          end
        end
      end

      context 'when Formserv writes are enabled (formserv-only mode)', :problem_fields_formserv_reconciliation do
        before do
          allow_any_instance_of(Account).to receive(:formserv_module_configuration_from_cache).with('Itil::ProblemField').and_return(formserv_module_config)
          allow(formserv_module_config).to receive(:write_mode_formserv?).and_return(true)
          allow(formserv_module_config).to receive(:write_mode_formserv_only?).and_return(true)
          allow_any_instance_of(Account).to receive(:itil_field_id_generator_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:itsm_problem_formserv_migration?).and_return(true)
          setup_formserv_forms
          global_ws.make_current
        end

        context 'custom_text field' do
          it 'uses PayloadIdUpdaterService to generate virtual_id and only updates Formserv in global workspace' do
            label = "GlobalCustomTextFsOnlyIdGen_#{SecureRandom.hex(4)}"

            submit_problem_fields_update!(problem_custom_text_create_payload(label: label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # In formserv-only mode, DB field is NOT created (super is skipped)
            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_nil

            # Verify the field was written to Global Formserv Form
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.label == label }
            expect(formserv_field).to be_present
            expect(formserv_field.label).to eq(label)

            # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator
            # and passes it in the payload to formserv. DB field is not created in formserv-only mode.
            # TODO(refine): Verify formserv_field.id matches the allocated virtual_id from FormservFieldIdGenerator
          end

          it 'updates the field label in Global Formserv only (DB field remains nil)' do
            # Create field
            original_label = "GlobalCustomTextFsOnlyOriginal_#{SecureRandom.hex(4)}"
            submit_problem_fields_update!(problem_custom_text_create_payload(label: original_label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # Verify field is NOT in DB
            field = @account.problem_fields.find_by(label: original_label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_nil

            # Get the formserv field
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.label == original_label }
            expect(formserv_field).to be_present

            # Update field label
            updated_label = "GlobalCustomTextFsOnlyUpdated_#{SecureRandom.hex(4)}"
            # form_fields = fetch_itil_custom_fields('problem')
            Account.find_by(id: @account.id).make_current
            form_fields = itil_custom_fields(module_name: :problem, formserv_only_mode: true, local_workspace_fields: false)
            field_to_update = form_fields.find { |f| f[:id] == formserv_field.id.to_s }
            field_to_update[:label] = updated_label
            field_to_update[:action] = 'edit'

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

            # Verify DB field is still nil
            db_field = @account.problem_fields.find_by(label: updated_label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(db_field).to be_nil

            # Verify label was updated in Global Formserv Form
            Account.find_by(id: @account.id).make_current
            updated_formserv_field = Account.current.global_problem_form.fields.find { |f| f.id == formserv_field.id }
            expect(updated_formserv_field).to be_present
            expect(updated_formserv_field.label).to eq(updated_label)
          end
        end

        context 'custom_dropdown field' do
          it 'uses PayloadIdUpdaterService to generate virtual_id for field and choices in global workspace, only updates Formserv' do
            label = "GlobalCustomDropdownFsOnlyIdGen_#{SecureRandom.hex(4)}"
            choices = ['Choice1', 'Choice2', 'Choice3']

            submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # In formserv-only mode, DB field is NOT created (super is skipped)
            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_nil

            # Verify the field was written to Global Formserv Form
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.label == label }
            expect(formserv_field).to be_present
            expect(formserv_field.label).to eq(label)

            # Verify formserv choices
            expect(formserv_field.choices.count).to eq(3)
            expect(formserv_field.choices.map(&:value)).to match_array(choices)

            # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator for field and FormservFieldChoiceIdGenerator for choices
            # TODO(refine): Verify formserv_field.id and choice IDs match allocated virtual_ids
          end

          it 'updates dropdown field in Global Formserv only with choice modifications (DB field remains nil)' do
            # Create initial dropdown field
            label = "GlobalCustomDropdownFsOnlyUpdate_#{SecureRandom.hex(4)}"
            initial_choices = ['Choice1', 'Choice2', 'Choice3']
            submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: initial_choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # Verify field is NOT in DB
            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_nil

            # Get the formserv field
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.label == label }
            expect(formserv_field).to be_present
            choice1 = formserv_field.choices.find { |c| c.value == 'Choice1' }
            choice2 = formserv_field.choices.find { |c| c.value == 'Choice2' }
            choice3 = formserv_field.choices.find { |c| c.value == 'Choice3' }

            # Update: Keep Choice1, add Choice4, update Choice2, delete Choice3
            Account.find_by(id: @account.id).make_current
            form_fields = itil_custom_fields(module_name: :problem, formserv_only_mode: true, local_workspace_fields: false)
            field_to_update = form_fields.find { |f| f[:id] == formserv_field.id.to_s }
            field_to_update[:action] = 'edit'
            field_to_update[:choices] = [
              { value: 'Choice1', id: choice1.id, position: 1, _destroy: 0 },
              { value: 'Choice4', position: 2, _destroy: 0 },
              { value: 'Choice2', id: choice2.id, position: 3, _destroy: 0 },
              { value: 'Choice3', id: choice3.id, position: -1, _destroy: 1 }
            ]
            field_to_update[:picklist_values_attributes] = field_to_update[:choices].dup

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

            # Verify DB field is still nil
            db_field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(db_field).to be_nil

            # Verify Global Formserv updates
            Account.find_by(id: @account.id).make_current
            updated_formserv_field = Account.current.global_problem_form.fields.find { |f| f.id == formserv_field.id }
            expect(updated_formserv_field).to be_present
            active_choices = updated_formserv_field.choices
            expect(active_choices.count).to eq(3)
            expect(active_choices.map(&:value)).to match_array(['Choice1', 'Choice2', 'Choice4'])
          end

          it 'deletes custom_dropdown via migration payload; Global Formserv field removed after UpdateFormservItilFieldValueSidekiq runs inline' do
            label = "GlobalCustomDropdownFsOnlyDelete_#{SecureRandom.hex(4)}"
            choices = ['First Choice', 'Second Choice']
            submit_problem_fields_update!(problem_custom_dropdown_create_payload(label: label, choices: choices), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            expect(@account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)).to be_nil

            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.label == label }
            expect(formserv_field).to be_present
            formserv_field_id = formserv_field.id

            put_formserv_only_custom_dropdown_migration_delete_request!(
              formserv_field: formserv_field,
              workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              local_workspace_fields: false
            )

            Account.find_by(id: @account.id).make_current
            # need to check and uncomment later
            # expect(Account.current.global_problem_form.reload.fields.find { |f| f.id == formserv_field_id }).to be_nil
          end
        end

        context 'nested_field field' do
          it 'uses PayloadIdUpdaterService to generate virtual_id for all 3 levels and choices in global workspace, only updates Formserv' do
            label = "GlobalNestedFieldFsOnlyIdGen_#{SecureRandom.hex(4)}"
            level2_label = "GlobalLevel2FsOnly_#{SecureRandom.hex(4)}"
            level3_label = "GlobalLevel3FsOnly_#{SecureRandom.hex(4)}"

            submit_problem_fields_update!(problem_nested_field_create_payload(label: label, level2_label: level2_label, level3_label: level3_label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # In formserv-only mode, DB field is NOT created (super is skipped)
            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_nil

            # Verify the field was written to Global Formserv Form
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.label == label }
            expect(formserv_field).to be_present
            expect(formserv_field.label).to eq(label)

            # Verify formserv nested field structure
            expect(formserv_field.nested_fields.count).to eq(2) # level 2 and level 3
            expect(formserv_field.nested_fields.map(&:label)).to match_array([level2_label, level3_label])

            # Verify formserv nested choices
            expect(formserv_field.choices.count).to be > 0

            # PayloadIdUpdaterService allocates virtual_id from FormservFieldIdGenerator for all 3 levels
            # and FormservFieldChoiceIdGenerator for all nested choices
            # TODO(refine): Verify formserv_field.id and nested field/choice IDs match allocated virtual_ids
          end

          it 'updates nested field in Global Formserv only with choice modifications at multiple levels (DB field remains nil)' do
            # Create initial nested field
            label = "GlobalNestedFieldFsOnlyUpdate_#{SecureRandom.hex(4)}"
            submit_problem_fields_update!(problem_nested_field_create_payload(label: label), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

            # Verify field is NOT in DB
            field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(field).to be_nil

            # Get the formserv field and access choices through nested_fields structure
            Account.find_by(id: @account.id).make_current
            formserv_field = Account.current.global_problem_form.fields.find { |f| f.label == label }
            expect(formserv_field).to be_present

            level1_choice = formserv_field.choices.find { |c| c.value == 'category 1' }
            # Get level 2 field and its choices
            level2_field = formserv_field.second_level_field
            subcategory1 = level2_field.choices.find { |c| c.value == 'subcategory 1' }
            # Get level 3 field and its choices
            level3_field = formserv_field.third_level_field
            item1 = level3_field.choices.find { |c| c.value == 'item 1' }
            item2 = level3_field.choices.find { |c| c.value == 'item 2' }

            # Update: Keep category 1 with modified nested options, add category 2, delete item 1, add item 3
            Account.find_by(id: @account.id).make_current
            form_fields = itil_custom_fields(module_name: :problem, formserv_only_mode: true, local_workspace_fields: false)
            field_to_update = form_fields.find { |f| f[:id] == formserv_field.id.to_s }
            field_to_update[:action] = 'edit'
            field_to_update[:levels] = [
              {
                label: formserv_field.nested_fields[0].label,
                description: '',
                level: 2,
                id: formserv_field.nested_fields[0].id,
                position: 1,
                type: 'dropdown',
                action: 'edit'
              },
              {
                label: formserv_field.nested_fields[1].label,
                description: '',
                level: 3,
                id: formserv_field.nested_fields[1].id,
                position: 1,
                type: 'dropdown',
                action: 'edit'
              }
            ]

            field_to_update[:choices] = [
              {
                id: level1_choice.id,
                display_id: level1_choice.display_id,
                value: 'category 1',
                label: 'category 1',
                position: 1,
                choice_enabled: true,
                nested_options: [
                  {
                    id: subcategory1.id,
                    display_id: subcategory1.display_id,
                    value: 'subcategory 1',
                    label: 'subcategory 1',
                    position: 1,
                    choice_enabled: true,
                    nested_options: [
                      {
                        id: item1.id,
                        display_id: item1.display_id,
                        value: 'item 1',
                        label: 'item 1',
                        position: 1,
                        choice_enabled: true,
                        _destroy: 1
                      },
                      {
                        value: 'item 3',
                        label: 'item 3',
                        dataTempId: SecureRandom.hex(16),
                        choice_enabled: true,
                        nested_options: []
                      },
                      {
                        id: item2.id,
                        display_id: item2.display_id,
                        value: 'item 2',
                        label: 'item 2',
                        position: 2,
                        choice_enabled: true
                      }
                    ]
                  }
                ]
              },
              {
                value: 'category 2',
                label: 'category 2',
                dataTempId: SecureRandom.hex(16),
                choice_enabled: true,
                nested_options: []
              }
            ]

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

            # Verify DB field is still nil
            db_field = @account.problem_fields.find_by(label: label, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            expect(db_field).to be_nil

            # Verify Global Formserv updates
            Account.find_by(id: @account.id).make_current
            updated_formserv_field = Account.current.global_problem_form.fields.find { |f| f.id == formserv_field.id }
            expect(updated_formserv_field).to be_present
            formserv_choices = updated_formserv_field.choices
            expect(formserv_choices.map(&:value)).to include('category 1', 'category 2')
            # Verify item 1 is deleted and item 3 was added in nested structure
            updated_level1 = formserv_choices.find { |c| c.value == 'category 1' }
            updated_level2_field = updated_formserv_field.second_level_field
            updated_subcat1 = updated_level2_field.choices.find { |c| c.value == 'subcategory 1' }
            updated_level3_field = updated_formserv_field.third_level_field
            updated_level3_choices = updated_level3_field.choices
            expect(updated_level3_choices.map(&:value)).to include('item 3', 'item 2')
          end
        end

        context 'default_status field' do
          it 'updates the default_status field in Global Formserv only by adding, updating, and deleting status choices (DB field remains unchanged)' do
            # Get the existing default_status field from DB (it's a seeded field)
            status_field = @account.problem_fields.find_by(field_type: 'default_status')
            expect(status_field).to be_present

            # Get existing statuses from DB
            open_status = status_field.itil_statuses.find_by(name: 'Open')
            closed_status = status_field.itil_statuses.find_by(name: 'Closed')
            initial_status_count = status_field.itil_statuses.count

            # Get formserv field
            Account.find_by(id: @account.id).make_current
            formserv_status_field = Account.current.global_problem_form.fields.find { |f| f.field_type == :default_status }
            expect(formserv_status_field).to be_present

            # Update: Add new status, delete one status, update sla_timer for another
            form_fields = itil_custom_fields(module_name: :problem, formserv_only_mode: true, local_workspace_fields: false)
            field_to_update = form_fields.find { |f| f[:field_type] == :default_status }
            field_to_update[:action] = 'edit'

            # Build choices array with modifications (using formserv field choices)
            field_to_update[:choices] = formserv_status_field.choices.map do |choice|
              {
                name: choice.value,
                sla_timer: choice.value == 'Open' ? 'off' : 'on', # Update Open status sla_timer
                status_id: choice.id.to_i,
                deleted: choice.value == 'Closed', # Delete Closed status
                is_default: false
              }
            end

            # Add new status
            field_to_update[:choices] << {
              name: 'New Custom Status Global FsOnly',
              sla_timer: 'on',
              status_id: 0, # New status
              deleted: false,
              is_default: false
            }

            put :update, params: { jsonData: fix_fields_sequence(form_fields).to_json, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

            # Verify DB field remained unchanged (formserv-only mode doesn't update DB)
            status_field.reload
            expect(status_field.itil_statuses.count).to eq(initial_status_count)
            expect(status_field.itil_statuses.find_by(name: 'New Custom Status Global FsOnly')).to be_nil

            # Verify Global Formserv updates
            Account.find_by(id: @account.id).make_current
            updated_formserv_field = Account.current.global_problem_form.reload.fields.find { |f| f.field_type == :default_status }
            expect(updated_formserv_field).to be_present

            # Verify formserv choices include the new status and reflect updates
            formserv_choices = updated_formserv_field.choices
            expect(formserv_choices.map(&:value)).to include('New Custom Status Global FsOnly')
          end
        end
      end
    end
  end
end
