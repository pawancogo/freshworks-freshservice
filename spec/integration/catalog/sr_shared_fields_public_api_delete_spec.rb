# frozen_string_literal: true

# Converted from freshservice_automation/spec/ESM/Service_Catalog/sr_shared_fields/sr_shared_fields_public_api_delete_spec.rb
RSpec.describe 'API v2 delete service catalog shared fields (public)', type: :request do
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

  it 'deletes text, dropdown, and number shared fields via public API', testID: '61743734' do
    shared_field_ids = []

    text_label = "Text Field #{time_string}"
    text_payload = generate_common_payload(text_label, 'custom_text', 'Test Placeholder')
    text_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: text_payload }
    )
    expect(response).to have_http_status(:created)
    shared_field_ids << text_json['shared_field']['id']

    dropdown_label = "Dropdown Field #{time_string}"
    choices = [
      { 'value' => 'Option 1', 'position' => 1 },
      { 'value' => 'Option 2', 'position' => 2 }
    ]
    dropdown_payload = generate_common_payload(dropdown_label, 'custom_dropdown', nil, choices)
    dropdown_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: dropdown_payload }
    )
    expect(response).to have_http_status(:created)
    shared_field_ids << dropdown_json['shared_field']['id']

    number_label = "Number Field #{time_string}"
    number_payload = generate_common_payload(number_label, 'custom_big_number', 'Enter number')
    number_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: number_payload }
    )
    expect(response).to have_http_status(:created)
    shared_field_ids << number_json['shared_field']['id']

    shared_field_ids.each do |field_id|
      delete_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: field_id,
        headers: v2_headers
      )
      expect(response).to have_http_status(:no_content)
    end
  end

  it 'returns not found when deleting a shared field with an invalid id', testID: '61743736' do
    delete_public_service_catalog_shared_field_v2(
      workspace_id: @workspace_id,
      shared_field_id: 999_999,
      headers: v2_headers
    )
    expect(response).to have_http_status(:not_found)
  end

  it 'returns not found when deleting an already deleted shared field', testID: '61743737' do
    unique_label = "Already Deleted Field #{time_string}"
    create_payload = generate_common_payload(unique_label, 'custom_checkbox')
    create_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: create_payload }
    )
    expect(response).to have_http_status(:created)
    shared_field_id = create_json['shared_field']['id']

    delete_public_service_catalog_shared_field_v2(
      workspace_id: @workspace_id,
      shared_field_id: shared_field_id,
      headers: v2_headers
    )
    expect(response).to have_http_status(:no_content)

    delete_public_service_catalog_shared_field_v2(
      workspace_id: @workspace_id,
      shared_field_id: shared_field_id,
      headers: v2_headers
    )
    expect(response).to have_http_status(:not_found)
  end

  it 'returns forbidden when delete shared field privilege is missing', testID: '61764190' do
    @account.make_current
    enable_feature(:custom_roles)
    @account.clear_account_features_cache

    begin
      unique_label = "Field to Delete #{time_string}"
      create_payload = generate_common_payload(unique_label, 'custom_text', 'Test placeholder')
      create_json = post_public_service_catalog_shared_fields_v2(
        workspace_id: @workspace_id,
        headers: v2_headers,
        root_json: { shared_field: create_payload }
      )
      expect(response).to have_http_status(:created)
      shared_field_id = create_json['shared_field']['id']

      role_name = "Limited Delete Role #{time_string}"
      role_json = create_role(
        name: role_name,
        role_type: 2,
        description: 'Role with limited permissions for shared fields delete testing',
        privileges: %w[manage_tickets reply_ticket forward_ticket edit_ticket_properties view_time_entries edit_time_entries],
        headers: admin_cookie_headers
      )
      expect(response).to be_successful
      role_id = role_json.dig('role', 'id')

      agent_email = "sf-limited-del-#{SecureRandom.hex(4)}@example.com"
      ag = create_agent(
        email: agent_email,
        first_name: 'Limited Delete',
        last_name: 'Agent',
        roles: [{ role_id: role_id, assignment_scope: 'entire_helpdesk' }],
        headers: admin_cookie_headers
      )
      expect(response).to have_http_status(:created)
      limited_user = User.find(ag.dig('agent', 'id'))

      limited_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(limited_user),
        'HTTP_COOKIE' => generate_cookie(limited_user)
      }

      json = delete_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: shared_field_id,
        headers: limited_headers
      )
      expect(response).to have_http_status(:forbidden)
      aggregate_failures do
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end

      delete_public_service_catalog_shared_field_v2(
        workspace_id: @workspace_id,
        shared_field_id: shared_field_id,
        headers: v2_headers
      )
      expect(response).to have_http_status(:no_content)
    ensure
      make_account_current
      disable_feature(:custom_roles)
      @account.clear_account_features_cache
    end
  end
end
