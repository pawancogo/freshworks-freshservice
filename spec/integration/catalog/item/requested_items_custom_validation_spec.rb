# frozen_string_literal: true

require 'integration_spec_helper'

RSpec.describe 'Requested items - custom field validation', type: :request do
  include ::Catalog::ItemHelper
  include ::BusinessRuleHelper
  include WorkspaceTestHelper
  include UsersHelper

  before_all do
    @account = make_account_current
  end

  let(:agent_user) { create(:user_agent) }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user)
    }
  end
  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }
  let(:category) { create_service_category(nil, account_id: ::Account.current.id) }

  def create_catalog_item_br_hide_fields(item, field_names, state: BusinessRules::Constants::STATE[:active])
    Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    create_business_rule(
      name: "BR for item #{item.id}",
      module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
      user_type: BusinessRules::Constants::USER_TYPE[:agent],
      form_type: BusinessRules::Constants::FORM_TYPE[:edit_form],
      item_id: item.id,
      state: state,
      rule_type: BusinessRules::Constants::RULE_TYPE[:client_side],
      rule_data: {
        condition_data: { all: nil },
        action_data: { action: [{ name: Array(field_names), property: 'hide' }] }
      }
    )
  end

  def br_validation_excludes_token(item, field_names)
    payload = {
      item.id.to_s => {
        'hidden' => Array(field_names).to_json,
        'disabled' => [].to_json
      }
    }
    JWT.encode(payload, '', 'HS256')
  end

  def create_workspace_with_reference_form_via_formserv
    workspace = create_workspace(name: "sc_ref_ws_#{@account.id}_#{SecureRandom.hex(4)}", primary: false)
    ref_form = workspace.build_service_catalog_reference_form(name: "sc_ref_#{workspace.display_id}", active: true)
    ref_form.save!
    [workspace, ref_form]
  end

  def grant_agent_workspace_access(user, workspace)
    add_user_to_workspace(
      user,
      [{
        workspace: workspace,
        observer_of: [],
        member_of: [],
        roles: [{
          role_id: Account.current.roles.find_by(name: 'IT Agent').id,
          scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']
        }]
      }]
    )
    user.reload
  end

  describe 'PUT /api/_/tickets/:ticket_id/requested_items/:id' do
    context 'when business rules interact with custom validation' do
      before do
        make_account_current
        enable_feature(:business_rules)
        enable_flag(:service_catalog_custom_validation)
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        Workspace.primary_workspace.make_current if Workspace.primary_workspace
      end

      after do
        make_account_current
        clear_flag(:service_catalog_custom_validation)
        destroy_all_business_rules
      end

      it 'returns 400 when placeholder is hidden by BR and only placeholder in br_validation_excludes; main field still validated on update', testId: %w[61798841 61807052 61807085] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        main_f = get_field(type: :custom_big_number, label: 'Main Field', name: "cf_main_#{@account.id}")
        main_f[:field_options][:validation_constraint] = '{{cf_main}} + {{cf_placeholder}} > 100'
        main_f[:field_options][:validation_error_message] = 'Sum of main and placeholder must be greater than 100'
        main_f[:field_options][:validation_type] = 'custom'
        placeholder_f = get_field(type: :custom_big_number, label: 'Placeholder Field', name: "cf_placeholder_#{@account.id}", required: false)
        placeholder_f[:field_options][:validation_type] = nil
        item.fields = [main_f, placeholder_f]
        item.save!
        item.reload

        main_obj = item.flat_fields.find { |f| f.name.include?('cf_main') }
        placeholder_obj = item.flat_fields.find { |f| f.name.include?('cf_placeholder') }
        create_catalog_item_br_hide_fields(item, [placeholder_obj.name])

        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        # Validation reads current values via requested_item_value; ensure it exists so get_param_other_field_values does not call methods on nil.
        requested_item.build_requested_item_value
        requested_item.requested_item_value.requested_item_id = requested_item.id
        requested_item.requested_item_value.save!

        token = br_validation_excludes_token(item, [placeholder_obj.name])
        custom_fields = { main_obj.api_name => 50, placeholder_obj.api_name => 10 }

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              custom_fields: custom_fields,
              br_validation_excludes: token
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Sum of main and placeholder must be greater than 100')
      end
    end
  end

  describe 'Public API - POST /api/v2/tickets/:ticket_id/requested_items' do
    context 'when custom validation is enabled' do
      before do
        make_account_current
        enable_flag(:service_catalog_custom_validation)
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        Workspace.primary_workspace.make_current if Workspace.primary_workspace
      end

      after do
        make_account_current
        clear_flag(:service_catalog_custom_validation)
      end

      it 'Verify validation error is displayed when user tries to create a record via Public API with invalid data (Custom Field)', testId: %w[61810343] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        text_field = get_field(type: :custom_text, label: 'Single Line Text', name: "cf_text_#{@account.id}")
        text_field[:field_options][:validation_constraint] = "regexMatch({{current_field}}, '^.{5,}$')"
        text_field[:field_options][:validation_error_message] = 'Enter a valid text'
        text_field[:field_options][:validation_type] = 'custom'
        item.fields = [text_field]
        item.save!
        item.reload

        text_field_obj = item.flat_fields.find { |f| f.label == 'Single Line Text' }
        service_request = create_service_request(requester_id: agent_user.id)
        invalid_value = '123'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/v2/tickets/#{service_request.display_id}/requested_items",
             params: {
               requested_item: {
                 item_id: item.display_id,
                 custom_fields: { text_field_obj.api_name => invalid_value }
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid text')
        make_account_current
        expect(service_request.requested_catalog_items.count).to eq(0)
      end

      it 'Verify validation error is displayed when user tries to create a record via Public API with invalid data (shared field)', testId: %w[61810344] do
        make_account_current
        workspace, ref_form = create_workspace_with_reference_form_via_formserv
        grant_agent_workspace_access(agent_user, workspace)
        shared_field_opts = {
          visible_in_portal: true,
          visible_in_agent_portal: true,
          displayed_to_requester: true,
          requester_can_edit: true
        }
        shared_field = ref_form.create_field(
          type: 1001,
          label: 'Email',
          required: false,
          field_options: shared_field_opts
        )
        expect(shared_field.errors).to be_empty

        item = create_service_item(category.id, visibility: visibility, workspace_id: workspace.display_id)
        text_f = get_field(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[shared_field.type], label: shared_field.label, name: shared_field.name)
        text_f[:field_options] = shared_field.field_options.merge(
          validation_type: 'regex',
          validation_constraint: '^[^@]+@[^@]+\\.[^@]+$',
          validation_error_message: 'Enter a valid email ID'
        )
        item.fields = [text_f]
        item.save!
        item.reload
        text_obj = item.flat_fields.find { |f| f.label == 'Email' }

        service_request = create_service_request(requester_id: agent_user.id, workspace_id: workspace.display_id)
        invalid_value = 'invalidemail@'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/v2/tickets/#{service_request.display_id}/requested_items",
             params: {
               requested_item: {
                 item_id: item.display_id,
                 custom_fields: { text_obj.api_name => invalid_value }
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        make_account_current
        expect(service_request.requested_catalog_items.count).to eq(0)
      end
    end
  end

  describe 'Public API - PUT /api/v2/tickets/:ticket_id/requested_items/:id' do
    context 'when custom validation is enabled' do
      before do
        make_account_current
        enable_flag(:service_catalog_custom_validation)
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
      end

      after do
        make_account_current
        clear_flag(:service_catalog_custom_validation)
      end

      it 'Verify validation error is displayed when user tries to update record via Public API with invalid data (custom field)', testId: %w[61798897] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        text_field = get_field(type: :custom_text, label: 'Single Line Text', name: "cf_text_#{@account.id}")
        text_field[:field_options][:validation_constraint] = "regexMatch({{current_field}}, '^.{5,}$')"
        text_field[:field_options][:validation_error_message] = 'Enter a valid text'
        text_field[:field_options][:validation_type] = 'custom'
        item.fields = [text_field]
        item.save!
        item.reload

        text_field_obj = item.flat_fields.find { |f| f.label == 'Single Line Text' }
        service_request = create_service_request(requester_id: agent_user.id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        requested_item.build_requested_item_value
        requested_item.requested_item_value.requested_item_id = requested_item.id
        requested_item.requested_item_value.save!

        valid_value = 'ValidValue'
        requested_item.requested_item_value_attributes = { text_field_obj.name => valid_value }
        requested_item.save!

        invalid_value = '123'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: { text_field_obj.api_name => invalid_value }
              }
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid text')
        make_account_current
        requested_item.reload
        expect(requested_item.custom_field_values[text_field_obj.name]).to eq(valid_value)
      end

      it 'Verify validation error is displayed when user tries to update record via Public API with invalid data (shared field)', testId: %w[61810345] do
        make_account_current
        workspace, ref_form = create_workspace_with_reference_form_via_formserv
        grant_agent_workspace_access(agent_user, workspace)
        shared_field_opts = {
          visible_in_portal: true,
          visible_in_agent_portal: true,
          displayed_to_requester: true,
          requester_can_edit: true
        }
        shared_field = ref_form.create_field(
          type: 1001,
          label: 'Email',
          required: false,
          field_options: shared_field_opts
        )
        expect(shared_field.errors).to be_empty

        item = create_service_item(category.id, visibility: visibility, workspace_id: workspace.display_id)
        text_f = get_field(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[shared_field.type], label: shared_field.label, name: shared_field.name)
        text_f[:field_options] = shared_field.field_options.merge(
          validation_type: 'regex',
          validation_constraint: '^[^@]+@[^@]+\\.[^@]+$',
          validation_error_message: 'Enter a valid email ID'
        )
        item.fields = [text_f]
        item.save!
        item.reload
        text_obj = item.flat_fields.find { |f| f.label == 'Email' }

        service_request = create_service_request(requester_id: agent_user.id, workspace_id: workspace.display_id)
        requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
        requested_item.build_requested_item_value
        requested_item.requested_item_value.requested_item_id = requested_item.id
        requested_item.requested_item_value.save!

        valid_value = 'user@example.com'
        requested_item.requested_item_value_attributes = { text_obj.name => valid_value }
        requested_item.save!

        invalid_value = 'invalidemail@'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            params: {
              requested_item: {
                custom_fields: { text_obj.api_name => invalid_value }
              }
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        make_account_current
        requested_item.reload
        expect(requested_item.custom_field_values[text_obj.name]).to eq(valid_value)
      end

      it 'Verify validation error is displayed when user tries to update a bundle item record via public API with invalid data', testId: %w[61810347] do
        make_account_current
        parent_item = create_service_item(category.id, visibility: visibility)
        parent_item.fields = [get_field(type: :custom_text, label: 'Parent Text', name: "cf_parent_#{@account.id}")]
        parent_item.save!
        parent_item.reload

        child_item = create_service_item(category.id, visibility: visibility)
        c_text = get_field(type: :custom_text, label: 'Child Text', name: "cf_child_#{@account.id}")
        c_text[:field_options][:validation_constraint] = 'contains({{cf_child}}, "Test")'
        c_text[:field_options][:validation_error_message] = 'Must contain Test'
        c_text[:field_options][:validation_type] = 'custom'
        child_item.fields = [c_text]
        child_item.save!
        child_item.reload

        make_item_as_bundle_item(parent_item, child_item)
        child_obj = child_item.flat_fields.find { |f| f.label == 'Child Text' }

        service_request = create_service_request(requester_id: agent_user.id)
        child_ri = create_catalog_requested_item(service_request.id, child_item.id, 0)

        child_ri.build_requested_item_value
        child_ri.requested_item_value.requested_item_id = child_ri.id
        child_ri.requested_item_value.save!
        valid_value = 'TestValue'
        child_ri.requested_item_value_attributes = { child_obj.name => valid_value }
        child_ri.save!

        invalid_value = 'Invalid'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{child_ri.id}",
            params: {
              requested_item: {
                custom_fields: { child_obj.api_name => invalid_value }
              }
            }.to_json,
            headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        make_account_current
        child_ri.reload
        expect(child_ri.custom_field_values[child_obj.name]).to eq(valid_value)
      end
    end
  end
end
