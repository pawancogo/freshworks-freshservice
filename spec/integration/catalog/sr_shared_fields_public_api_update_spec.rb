# frozen_string_literal: true

# Converted from freshservice_automation/spec/ESM/Service_Catalog/sr_shared_fields/sr_shared_fields_public_api_update_spec.rb
RSpec.describe 'API v2 update service catalog shared fields (public)', type: :request do
  include Integration::Core::ServiceCatalogApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::Core::ServiceCatalogSharedFieldPublicPayloads
  include Integration::WorkspaceApiHelper

  let(:time_string) { Time.zone.now.strftime('%H%M%S') }

  let(:headers) { {} }

  let(:v2_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@admin_user),
      'HTTP_COOKIE' => generate_cookie(@admin_user)
    }
  end

  let(:admin_cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(@admin_user)
    }
  end

  before do
    @account = make_account_current
    @account.features.business_object.create rescue nil
    @account.features.service_catalog.create rescue nil
    @admin_user = User.find_by!(email: 'sample@freshservice.com')

    @account.make_current
    resolve_workspace
    @account.make_current
    @workspace.make_current
    ensure_service_catalog_reference_form!(@workspace)
    enable_flag(:itsm_custom_object_shared_fields)
    enable_flag(:itsm_sr_new_fields)
    @account.enable_support_v2
  end

  def resolve_workspace
    ws_list = list_workspaces(headers: admin_cookie_headers)
    ws = Array(ws_list['workspaces'] || ws_list).find { |w| w['primary'] } || Array(ws_list['workspaces'] || ws_list).first
    @workspace_id = ws['id']
    @workspace = @account.workspaces.find_by(display_id: @workspace_id)
  end

  after do
    make_account_current
    clear_flag(:itsm_custom_object_shared_fields)
    clear_flag(:itsm_sr_new_fields)
    @account.disable_support_v2
  end

  # Request specs clear Account/Workspace after HTTP; Sidekiq::Testing does not run
  # Middleware::Sidekiq::Server::BelongsToAccount (see spec/support/sidekiq_worker_extensions.rb).
  # Mirror that middleware: shard + tenant + portal + time zone, or the background job runs on the
  # wrong connection and never persists the label update the GET will see.
  def restore_context_and_drain_reference_form_fields_worker
    Sharding.select_shard_of(@account.id) do
      account = Account.fetch_by_id(@account.id)
      account.make_current
      ActsAsTenant.current_tenant = account if defined?(ActsAsTenant)
      account.portals.first&.make_current
      workspace = account.workspaces.find_by(display_id: @workspace_id)
      workspace&.make_current
      User.find_by!(id: @admin_user.id, account_id: account.id).make_current
      TimeZone.set_time_zone
      ReferenceForm::ReferenceFormFieldsWorker.drain
    end
  end

  def create_shared_field_for_update(label, field_type, placeholder = nil, choices = nil, additional_options = {})
    payload = generate_common_payload(label, field_type, placeholder, choices, additional_options)
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    json['shared_field']['id']
  end

  def poll_shared_field_update(shared_field_id, field_key, expected_value, max_attempts: 12, interval: 2)
    last_json = nil
    max_attempts.times do
      # Process ReferenceFormFieldsWorker on correct shard/tenant before each GET (see helper comment above).
      restore_context_and_drain_reference_form_fields_worker
      last_json = get_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: shared_field_id,
        headers: v2_headers
      )
      return last_json if last_json.is_a?(Hash) && last_json.dig('shared_field', field_key) == expected_value

      Kernel.sleep(interval)
    end
    raise "shared_field #{field_key} never became #{expected_value.inspect} for id=#{shared_field_id}; " \
          "last label=#{last_json&.dig('shared_field', 'label').inspect}"
  end

  describe 'PUT /api/v2/service-catalog/shared-fields/:id — happy path' do
    it 'updates text, number, and checkbox shared fields with proper payload',
       testID: '61743727' do
      Sidekiq::Testing.inline! do
        # Text field update
        text_label = "Text Field #{time_string}"
        text_field_id = create_shared_field_for_update(text_label, 'custom_text', 'Original Placeholder')

        text_update_payload = {
          'label' => "#{text_label} Updated",
          'placeholder' => 'Updated Placeholder',
          'required' => true
        }
        put_public_service_catalog_shared_field_v2(
          workspace_id: @workspace_id,
          shared_field_id: text_field_id,
          headers: v2_headers,
          root_json: { shared_field: text_update_payload }
        )
        expect(response).to have_http_status(:accepted)
        text_json = poll_shared_field_update(text_field_id, 'label', text_update_payload['label'])
        expect(response).to have_http_status(:ok)
        aggregate_failures 'text field assertions' do
          expect(text_json).to have_key('shared_field')
          text_updated = text_json['shared_field']
          expect(text_updated['label']).to eq(text_update_payload['label'])
          expect(text_updated['placeholder']).to eq(text_update_payload['placeholder'])
          expect(text_updated['required']).to eq(text_update_payload['required'])
        end

        # Number field update
        number_label = "Number Field #{time_string}"
        number_field_id = create_shared_field_for_update(number_label, 'custom_big_number', 'Original number placeholder')

        number_update_payload = {
          'label' => "#{number_label} Updated",
          'placeholder' => 'Updated number placeholder',
          'required' => true
        }
        put_public_service_catalog_shared_field_v2(
          workspace_id: @workspace_id,
          shared_field_id: number_field_id,
          headers: v2_headers,
          root_json: { shared_field: number_update_payload }
        )
        expect(response).to have_http_status(:accepted)
        number_json = poll_shared_field_update(number_field_id, 'label', number_update_payload['label'])
        expect(response).to have_http_status(:ok)
        aggregate_failures 'number field assertions' do
          expect(number_json).to have_key('shared_field')
          number_updated = number_json['shared_field']
          expect(number_updated['label']).to eq(number_update_payload['label'])
          expect(number_updated['placeholder']).to eq(number_update_payload['placeholder'])
          expect(number_updated['required']).to eq(number_update_payload['required'])
        end

        # Checkbox field update
        checkbox_label = "Checkbox Field #{time_string}"
        checkbox_field_id = create_shared_field_for_update(checkbox_label, 'custom_checkbox')

        checkbox_update_payload = {
          'label' => "#{checkbox_label} Updated",
          'required' => true
        }
        put_public_service_catalog_shared_field_v2(
          workspace_id: @workspace_id,
          shared_field_id: checkbox_field_id,
          headers: v2_headers,
          root_json: { shared_field: checkbox_update_payload }
        )
        expect(response).to have_http_status(:accepted)
        checkbox_json = poll_shared_field_update(checkbox_field_id, 'label', checkbox_update_payload['label'])
        expect(response).to have_http_status(:ok)
        aggregate_failures 'checkbox field assertions' do
          expect(checkbox_json).to have_key('shared_field')
          checkbox_updated = checkbox_json['shared_field']
          expect(checkbox_updated['label']).to eq(checkbox_update_payload['label'])
          expect(checkbox_updated['required']).to eq(checkbox_update_payload['required'])
        end
      end
    end

    it 'removes dropdown field choices via update API',
       testID: '61743728' do
      dropdown_label = "Dropdown Remove Choices #{time_string}"
      original_choices = [
        { 'value' => 'Option 1', 'position' => 1 },
        { 'value' => 'Option 2', 'position' => 2 },
        { 'value' => 'Option 3', 'position' => 3 },
        { 'value' => 'Option 4', 'position' => 4 }
      ]
      field_id = create_shared_field_for_update(dropdown_label, 'custom_dropdown', nil, original_choices)

      update_payload = {
        'choices' => [
          { 'value' => 'Option 1', 'position' => 1 },
          { 'value' => 'Option 3', 'position' => 2 }
        ]
      }
      json = put_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: field_id,
        headers: v2_headers,
        root_json: { shared_field: update_payload }
      )
      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(json).to have_key('shared_field')
        updated_field = json['shared_field']
        expect(updated_field['choices'].length).to eq(2)
        expect(updated_field['choices']).to include(hash_including('value' => 'Option 1', 'position' => 1))
        expect(updated_field['choices']).to include(hash_including('value' => 'Option 3', 'position' => 2))
        expect(updated_field['choices']).not_to include(hash_including('value' => 'Option 2'))
        expect(updated_field['choices']).not_to include(hash_including('value' => 'Option 4'))
      end
    end

    it 'adds dropdown field choices via update API',
       testID: '61743729' do
      dropdown_label = "Dropdown Add Choices #{time_string}"
      original_choices = [
        { 'value' => 'Original Option 1', 'position' => 1 },
        { 'value' => 'Original Option 2', 'position' => 2 }
      ]
      field_id = create_shared_field_for_update(dropdown_label, 'custom_dropdown', nil, original_choices)

      update_payload = {
        'choices' => [
          { 'value' => 'Original Option 1', 'position' => 1 },
          { 'value' => 'Original Option 2', 'position' => 2 },
          { 'value' => 'New Option 3', 'position' => 3 },
          { 'value' => 'New Option 4', 'position' => 4 },
          { 'value' => 'New Option 5', 'position' => 5 }
        ]
      }
      json = put_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: field_id,
        headers: v2_headers,
        root_json: { shared_field: update_payload }
      )
      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(json).to have_key('shared_field')
        updated_field = json['shared_field']
        expect(updated_field['choices'].length).to eq(5)
        expect(updated_field['choices']).to include(hash_including('value' => 'Original Option 1', 'position' => 1))
        expect(updated_field['choices']).to include(hash_including('value' => 'Original Option 2', 'position' => 2))
        expect(updated_field['choices']).to include(hash_including('value' => 'New Option 3', 'position' => 3))
        expect(updated_field['choices']).to include(hash_including('value' => 'New Option 4', 'position' => 4))
        expect(updated_field['choices']).to include(hash_including('value' => 'New Option 5', 'position' => 5))
      end
    end

    it 'removes multiselect field choices via update API',
       testID: '61743730' do
      multiselect_label = "Multiselect Remove Choices #{time_string}"
      original_choices = [
        { 'value' => 'Multi Option 1', 'position' => 1 },
        { 'value' => 'Multi Option 2', 'position' => 2 },
        { 'value' => 'Multi Option 3', 'position' => 3 },
        { 'value' => 'Multi Option 4', 'position' => 4 },
        { 'value' => 'Multi Option 5', 'position' => 5 }
      ]
      field_id = create_shared_field_for_update(multiselect_label, 'custom_multi_select_dropdown', nil, original_choices)

      update_payload = {
        'choices' => [
          { 'value' => 'Multi Option 1', 'position' => 1 },
          { 'value' => 'Multi Option 4', 'position' => 2 }
        ]
      }
      json = put_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: field_id,
        headers: v2_headers,
        root_json: { shared_field: update_payload }
      )
      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(json).to have_key('shared_field')
        updated_field = json['shared_field']
        expect(updated_field['choices'].length).to eq(2)
        expect(updated_field['choices']).to include(hash_including('value' => 'Multi Option 1', 'position' => 1))
        expect(updated_field['choices']).to include(hash_including('value' => 'Multi Option 4', 'position' => 2))
        expect(updated_field['choices']).not_to include(hash_including('value' => 'Multi Option 2'))
        expect(updated_field['choices']).not_to include(hash_including('value' => 'Multi Option 3'))
        expect(updated_field['choices']).not_to include(hash_including('value' => 'Multi Option 5'))
      end
    end

    it 'adds multiselect field choices via update API',
       testID: '61743731' do
      multiselect_label = "Multiselect Add Choices #{time_string}"
      original_choices = [
        { 'value' => 'Original Multi Option 1', 'position' => 1 },
        { 'value' => 'Original Multi Option 2', 'position' => 2 }
      ]
      field_id = create_shared_field_for_update(multiselect_label, 'custom_multi_select_dropdown', nil, original_choices)

      update_payload = {
        'choices' => [
          { 'value' => 'Original Multi Option 1', 'position' => 1 },
          { 'value' => 'Original Multi Option 2', 'position' => 2 },
          { 'value' => 'New Multi Option 3', 'position' => 3 },
          { 'value' => 'New Multi Option 4', 'position' => 4 },
          { 'value' => 'New Multi Option 5', 'position' => 5 },
          { 'value' => 'New Multi Option 6', 'position' => 6 }
        ]
      }
      json = put_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: field_id,
        headers: v2_headers,
        root_json: { shared_field: update_payload }
      )
      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(json).to have_key('shared_field')
        updated_field = json['shared_field']
        expect(updated_field['choices'].length).to eq(6)
        expect(updated_field['choices']).to include(hash_including('value' => 'Original Multi Option 1', 'position' => 1))
        expect(updated_field['choices']).to include(hash_including('value' => 'Original Multi Option 2', 'position' => 2))
        expect(updated_field['choices']).to include(hash_including('value' => 'New Multi Option 3', 'position' => 3))
        expect(updated_field['choices']).to include(hash_including('value' => 'New Multi Option 4', 'position' => 4))
        expect(updated_field['choices']).to include(hash_including('value' => 'New Multi Option 5', 'position' => 5))
        expect(updated_field['choices']).to include(hash_including('value' => 'New Multi Option 6', 'position' => 6))
      end
    end

    it 'updates field level properties via update API',
       testID: '61764089' do
      unique_label = "Field Properties #{time_string}"
      field_id = create_shared_field_for_update(unique_label, 'custom_text', 'Original placeholder')

      update_payload = {
        'field_options' => {
          'visible_in_portal' => false,
          'visible_in_agent_portal' => false,
          'displayed_to_requester' => false,
          'requester_can_edit' => false,
          'pdf' => false,
          'visible_in_public' => true,
          'required_for_create' => true,
          'required_for_closure' => true
        }
      }
      json = put_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: field_id,
        headers: v2_headers,
        root_json: { shared_field: update_payload }
      )
      expect(response).to have_http_status(:ok)
      aggregate_failures do
        expect(json).to have_key('shared_field')
        updated_field = json['shared_field']
        fo = update_payload['field_options']
        expect(updated_field['field_options']['visible_in_portal']).to eq(fo['visible_in_portal'].to_s)
        expect(updated_field['field_options']['visible_in_agent_portal']).to eq(fo['visible_in_agent_portal'].to_s)
        expect(updated_field['field_options']['displayed_to_requester']).to eq(fo['displayed_to_requester'].to_s)
        expect(updated_field['field_options']['requester_can_edit']).to eq(fo['requester_can_edit'].to_s)
        expect(updated_field['field_options']['pdf']).to eq(fo['pdf'].to_s)
        expect(updated_field['field_options']['visible_in_public']).to eq(fo['visible_in_public'].to_s)
        expect(updated_field['field_options']['required_for_create']).to eq(fo['required_for_create'].to_s)
        expect(updated_field['field_options']['required_for_closure']).to eq(fo['required_for_closure'].to_s)
      end
    end
  end

  describe 'PUT /api/v2/service-catalog/shared-fields/:id — error paths' do
    it 'returns not found for invalid id and validation error for invalid payload',
       testID: '61764090' do
      # Invalid field ID → 404
      invalid_id_payload = { 'label' => "Invalid Field Update #{time_string}" }
      put_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: 999_999,
        headers: v2_headers,
        root_json: { shared_field: invalid_id_payload }
      )
      expect(response).to have_http_status(:not_found)

      # Invalid payload (field_type cannot be updated) → 400
      unique_label = "Invalid Payload Field #{time_string}"
      field_id = create_shared_field_for_update(unique_label, 'custom_text', 'Placeholder text')

      invalid_payload = { 'field_type' => 'invalid_field_type' }
      json = put_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: field_id,
        headers: v2_headers,
        root_json: { shared_field: invalid_payload }
      )
      expect(response).to have_http_status(:bad_request)
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        expect(json['errors'][0]['field']).to eq('field_type')
        expect(json['errors'][0]['code']).to eq('invalid_value')
        expect(json['errors'][0]['message']).to include('must be blank')
      end
    end
  end
end
