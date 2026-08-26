# frozen_string_literal: true

# Converted from freshservice_automation/spec/ESM/Service_Catalog/sr_shared_fields/sr_shared_fields_public_api_create_spec.rb
RSpec.describe 'API v2 create service catalog shared fields (public)', type: :request do
  include Integration::Core::ServiceCatalogApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::Core::ServiceCatalogSharedFieldPublicPayloads
  include Integration::WorkspaceApiHelper

  let(:time_string) { Time.zone.now.strftime('%H%M%S') }

  # integration_spec_helper sets default Accept/Content-Type on `headers` for every request spec.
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
    clear_available_service_catalog_shared_fields(@workspace)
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

  it 'creates single-line text shared field with full field_options from payload',
     testID: '61743698' do
    text_label = "Text Field #{time_string}"
    payload = generate_common_payload(text_label, 'custom_text', 'Enter single line text here')
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    expect(json).to have_key('shared_field')
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['placeholder']).to eq(payload['placeholder'])
      expect(shared_field['required']).to eq(payload['required'])
      expect(shared_field['position']).to be_present
      expect(shared_field['position']).to be_a(Integer)
      expect(shared_field['field_options']['visible_in_portal']).to eq(payload['field_options']['visible_in_portal'].to_s)
      expect(shared_field['field_options']['displayed_to_requester']).to eq(payload['field_options']['displayed_to_requester'].to_s)
      expect(shared_field['field_options']['requester_can_edit']).to eq(payload['field_options']['requester_can_edit'].to_s)
      expect(shared_field['field_options']['visible_in_agent_portal']).to eq(payload['field_options']['visible_in_agent_portal'].to_s)
      expect(shared_field['field_options']['visible_in_public']).to eq(payload['field_options']['visible_in_public'].to_s)
      expect(shared_field['field_options']['required_for_create']).to eq(payload['field_options']['required_for_create'].to_s)
      expect(shared_field['field_options']['required_for_closure']).to eq(payload['field_options']['required_for_closure'].to_s)
    end
  end

  it 'creates paragraph shared field via public API', testID: '61743699' do
    para_label = "Paragraph Field #{time_string}"
    payload = generate_common_payload(para_label, 'custom_paragraph', 'Enter paragraph text here')
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['placeholder']).to eq(payload['placeholder'])
      expect(shared_field['required']).to eq(payload['required'])
    end
  end

  it 'creates dropdown shared field with static choices', testID: '61743700' do
    dropdown_label = "Dropdown Field #{time_string}"
    choices = [
      { 'value' => 'Option 1', 'position' => 1 },
      { 'value' => 'Option 2', 'position' => 2 },
      { 'value' => 'Option 3', 'position' => 3 }
    ]
    payload = generate_common_payload(dropdown_label, 'custom_dropdown', nil, choices)
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['required']).to eq(payload['required'])
      expect(shared_field['choices']).to be_an(Array)
      expect(shared_field['choices'].length).to eq(3)
      expect(shared_field['choices']).to include(hash_including('value' => 'Option 1', 'position' => 1))
      expect(shared_field['choices']).to include(hash_including('value' => 'Option 2', 'position' => 2))
      expect(shared_field['choices']).to include(hash_including('value' => 'Option 3', 'position' => 3))
    end
  end

  it 'creates checkbox shared field via public API', testID: '61743701' do
    checkbox_label = "Checkbox Field #{time_string}"
    payload = generate_common_payload(checkbox_label, 'custom_checkbox')
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['required']).to eq(payload['required'])
    end
  end

  it 'creates number shared field via public API', testID: '61743702' do
    number_label = "Number Field #{time_string}"
    payload = generate_common_payload(number_label, 'custom_big_number', 'Enter a number')
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['placeholder']).to eq(payload['placeholder'])
      expect(shared_field['required']).to eq(payload['required'])
    end
  end

  it 'creates multiselect shared field with static choices', testID: '61743703' do
    multiselect_label = "Multiselect Field #{time_string}"
    choices = [
      { 'value' => 'Multi Option 1', 'position' => 1 },
      { 'value' => 'Multi Option 2', 'position' => 2 },
      { 'value' => 'Multi Option 3', 'position' => 3 },
      { 'value' => 'Multi Option 4', 'position' => 4 }
    ]
    payload = generate_common_payload(multiselect_label, 'custom_multi_select_dropdown', nil, choices)
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['required']).to eq(payload['required'])
      expect(shared_field['choices']).to be_an(Array)
      expect(shared_field['choices'].length).to eq(4)
      expect(shared_field['choices']).to include(hash_including('value' => 'Multi Option 1', 'position' => 1))
      expect(shared_field['choices']).to include(hash_including('value' => 'Multi Option 2', 'position' => 2))
      expect(shared_field['choices']).to include(hash_including('value' => 'Multi Option 3', 'position' => 3))
      expect(shared_field['choices']).to include(hash_including('value' => 'Multi Option 4', 'position' => 4))
    end
  end

  it 'creates date-only shared field via public API', testID: '61743704' do
    date_label = "Date Picker Field #{time_string}"
    additional_options = {
      'field_options' => {
        'visible_in_portal' => true,
        'visible_in_agent_portal' => true,
        'displayed_to_requester' => true,
        'requester_can_edit' => true,
        'pdf' => true,
        'visible_in_public' => false,
        'required_for_create' => false,
        'required_for_closure' => false,
        'date_only' => true
      }
    }
    payload = generate_common_payload(date_label, 'custom_date_time', nil, nil, additional_options)
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['required']).to eq(payload['required'])
      expect(shared_field['field_options']['date_only']).to eq(payload['field_options']['date_only'].to_s)
    end
  end

  it 'creates date-with-time shared field via public API', testID: '61743705' do
    datetime_label = "Date Time Field #{time_string}"
    additional_options = {
      'field_options' => {
        'visible_in_portal' => true,
        'visible_in_agent_portal' => true,
        'displayed_to_requester' => true,
        'requester_can_edit' => true,
        'pdf' => true,
        'visible_in_public' => false,
        'required_for_create' => false,
        'required_for_closure' => false,
        'date_only' => false
      }
    }
    payload = generate_common_payload(datetime_label, 'custom_date_time', nil, nil, additional_options)
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['required']).to eq(payload['required'])
      expect(shared_field['field_options']['date_only']).to eq(payload['field_options']['date_only'].to_s)
    end
  end

  it 'creates decimal shared field via public API', testID: '61743706' do
    decimal_label = "Decimal Field #{time_string}"
    payload = generate_common_payload(decimal_label, 'custom_decimal', 'Enter a decimal value')
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['placeholder']).to eq(payload['placeholder'])
      expect(shared_field['required']).to eq(payload['required'])
    end
  end

  it 'creates URL shared field via public API', testID: '61743707' do
    url_label = "URL Field #{time_string}"
    payload = generate_common_payload(url_label, 'custom_url', 'Enter a URL')
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['placeholder']).to eq(payload['placeholder'])
      expect(shared_field['required']).to eq(payload['required'])
    end
  end

  it 'creates content (static rich text) shared field via public API', testID: '61743708' do
    content_label = "Content Label #{time_string}"
    additional_options = {
      'field_options' => {
        'visible_in_portal' => true,
        'visible_in_agent_portal' => true,
        'displayed_to_requester' => true,
        'requester_can_edit' => false,
        'pdf' => true,
        'visible_in_public' => false,
        'required_for_create' => false,
        'required_for_closure' => false,
        'content_name' => "content Name #{time_string}"
      }
    }
    payload = generate_common_payload(content_label, 'custom_static_rich_text', nil, nil, additional_options)
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['required']).to eq(payload['required'])
      expect(shared_field['field_options']['content_name']).to eq(payload['field_options']['content_name'])
    end
  end

  it 'creates shared field with special characters in label', testID: '61743709' do
    spl_char_label = "SpecialChars~!!@#$%^&*()_+`|}{:\">?/.,;'[]\\test #{time_string}"
    payload = generate_common_payload(spl_char_label, 'custom_text', 'Test placeholder')
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      # Label is persisted via ReferenceForm::ServiceObjects::SanitizeField (RailsFullSanitizer)
      expect(shared_field['label']).to eq(RailsFullSanitizer.sanitize(spl_char_label.dup))
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['placeholder']).to eq(RailsFullSanitizer.sanitize(payload['placeholder'].dup))
      expect(shared_field['required']).to eq(payload['required'])
    end
  end

  it 'creates shared field with only mandatory attributes', testID: '61743710' do
    unique_label = "Mandatory Only Field #{time_string}"
    payload = generate_common_payload(unique_label, 'custom_text')
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['required']).not_to be_nil
      expect(shared_field['position']).not_to be_nil
    end
  end

  it 'creates shared field with specific visibility and required field_options', testID: '61743713' do
    unique_label = "Field Properties #{time_string}"
    additional_options = {
      'field_options' => {
        'visible_in_portal' => false,
        'visible_in_agent_portal' => false,
        'displayed_to_requester' => false,
        'requester_can_edit' => false,
        'visible_in_public' => true,
        'required_for_create' => true,
        'required_for_closure' => true
      },
      'required' => true,
      'placeholder' => 'Test field properties configuration'
    }
    payload = generate_common_payload(unique_label, 'custom_text', nil, nil, additional_options)
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    shared_field = json['shared_field']
    aggregate_failures do
      expect(shared_field['label']).to eq(payload['label'])
      expect(shared_field['field_type']).to eq(payload['field_type'])
      expect(shared_field['required']).to eq(payload['required'])
      expect(shared_field['field_options']['visible_in_portal']).to eq(payload['field_options']['visible_in_portal'].to_s)
      expect(shared_field['field_options']['visible_in_agent_portal']).to eq(payload['field_options']['visible_in_agent_portal'].to_s)
      expect(shared_field['field_options']['displayed_to_requester']).to eq(payload['field_options']['displayed_to_requester'].to_s)
      expect(shared_field['field_options']['requester_can_edit']).to eq(payload['field_options']['requester_can_edit'].to_s)
      expect(shared_field['field_options']['visible_in_public']).to eq(payload['field_options']['visible_in_public'].to_s)
      expect(shared_field['field_options']['required_for_create']).to eq(payload['field_options']['required_for_create'].to_s)
      expect(shared_field['field_options']['required_for_closure']).to eq(payload['field_options']['required_for_closure'].to_s)
    end
  end

  it 'returns validation errors for missing mandatory shared field attributes', testID: '61743712' do
    inner = { 'field_type' => 'custom_text' }
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: inner }
    )
    expect(response).to have_http_status(:bad_request)
    aggregate_failures do
      expect(json['description']).to eq('Validation failed')
      expect(json['errors'][0]['field']).to eq('label')
      expect(json['errors'][0]['message']).to eq('This field cannot be empty')
      expect(json['errors'][0]['code']).to eq('missing_field')
    end

    inner = { 'label' => "Missing Field Type #{time_string}" }
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: inner }
    )
    expect(response).to have_http_status(:bad_request)
    aggregate_failures do
      expect(json['description']).to eq('Validation failed')
      expect(json['errors'][0]['field']).to eq('field_type')
      expect(json['errors'][0]['message']).to eq('This field cannot be empty')
      expect(json['errors'][0]['code']).to eq('missing_field')
    end

    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: {}
    )
    expect(response).to have_http_status(:bad_request)
    aggregate_failures do
      expect(json['description']).to eq('Validation failed')
      expect(json['errors'][0]['code']).to eq('missing_field')
    end
  end

  it 'returns validation error for invalid field_type', testID: '61743716' do
    inner = {
      'field_type' => 'invalid_field_type',
      'label' => "Invalid Field Type #{time_string}"
    }
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: inner }
    )
    expect(response).to have_http_status(:bad_request)
    aggregate_failures do
      expect(json['description']).to eq('Validation failed')
      expect(json['errors'][0]['field']).to eq('field_type')
      expect(json['errors'][0]['code']).to eq('invalid_value')
      expect(json['errors'][0]['message']).to include('It should be one of these values')
    end
  end

  describe 'agent without shared-field create privilege' do
    before do
      @account.make_current
      enable_feature(:custom_roles)
      # features_included? reads Memcache; enable_feature only persists the row.
      @account.clear_account_features_cache
    end

    after do
      make_account_current
      disable_feature(:custom_roles)
      @account.clear_account_features_cache
    end

    it 'returns forbidden when create shared field privilege is missing', testID: '61743718' do
      role_name = "Limited Role #{time_string}"
      role_json = create_role(
        name: role_name,
        role_type: 2,
        description: 'Role with limited permissions for shared fields testing',
        privileges: %w[manage_tickets reply_ticket forward_ticket edit_ticket_properties view_time_entries edit_time_entries],
        headers: admin_cookie_headers
      )
      expect(response).to be_successful
      role_id = role_json.dig('role', 'id')

      agent_email = "sf-limited-#{SecureRandom.hex(4)}@example.com"
      ag = create_agent(
        email: agent_email,
        first_name: 'Limited',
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
      payload = generate_common_payload("Limited Permission Field #{time_string}", 'custom_text', 'Test placeholder')
      json = post_public_service_catalog_shared_fields_v2(
        workspace_id: @workspace_id,
        headers: limited_headers,
        root_json: { shared_field: payload }
      )
      expect(response).to have_http_status(:forbidden)
      aggregate_failures do
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end
    end
  end
end
