# frozen_string_literal: true

# Converted from freshservice_automation/spec/ESM/Service_Catalog/sr_shared_fields/sr_shared_fields_public_api_prefill_spec.rb
RSpec.describe 'API v2 service catalog shared fields prepopulation (public)', type: :request do
  include Integration::Core::ServiceCatalogApiHelper
  include Integration::Core::TicketApiHelper
  include Integration::Core::ServiceCatalogSharedFieldPublicPayloads
  include Integration::UserManagement::RequesterApiHelper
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

  let(:prefill_category_id) do
    cat = create_service_category(
      name: "Prefill Category #{SecureRandom.hex(4)}",
      description: 'Test category for shared field prepopulation',
      ws_id: @workspace_id,
      headers: admin_cookie_headers
    )
    expect(response).to have_http_status(:created)
    cat.dig('service_category', 'id')
  end

  let(:prefill_requester_email) do
    em = "prefill-req-#{SecureRandom.hex(4)}@example.com"
    create_requester!(first_name: 'Prefill', primary_email: em, headers: admin_cookie_headers)
    em
  end

  before do
    @account = make_account_current
    @account.features.business_object.create unless @account.features_included?(:business_object)
    @account.features.service_catalog.create unless @account.features_included?(:service_catalog)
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

  let(:prepopulation_value) { '{{requester.first_name}}' }

  def expect_prepopulation_not_supported_error(json)
    expect(response).to have_http_status(:bad_request)
    msg = json.dig('errors', 0, 'message')
    expect(msg).to eq('Only text and paragraph fields support prepopulated values')
  end

  it 'covers custom_text shared field prepopulation, item link, SR custom field behaviour',
     testID: '61768238' do
    field_label_shared = "text_field_#{time_string}"
    placeholder_text = "Enter your text here - #{time_string}"

    payload = generate_common_payload(
      field_label_shared, 'custom_text', placeholder_text, nil, {}, prepopulation_value
    )
    create_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    aggregate_failures 'create custom_text shared field with prepopulation' do
      expect(create_json).to have_key('shared_field')
      expect(create_json.dig('shared_field', 'field_options', 'prepopulation_value')).to eq(prepopulation_value)
    end

    shared_field_id = create_json.dig('shared_field', 'id')

    item_display_name = "SC Text Field with Prepopulation #{time_string}"
    catalog_item = create_catalog_item_via_private_api(name: item_display_name, category_id: prefill_category_id, headers: admin_cookie_headers)
    item_display_id = catalog_item.dig('service_item', 'display_id')

    Sidekiq::Testing.inline! do
      link_workspace_shared_field(
        workspace_id: @workspace_id,
        shared_field_id: shared_field_id,
        headers: admin_cookie_headers,
        form_ids: [catalog_item.dig('service_item', 'id')]
      )
      expect(response).to have_http_status(:accepted)

      place_json = place_service_request_v2(
        display_id: item_display_id,
        body: { email: prefill_requester_email },
        headers: v2_headers
      )
      expect(response).to have_http_status(:ok)
      sr_id = place_json.dig('service_request', 'id')
      expect(sr_id).to be_present

      ri_json = list_ticket_requested_items(ticket_id: sr_id, headers: v2_headers)
      expect(response).to have_http_status(:ok)
      aggregate_failures 'SR without custom field payload leaves shared field key empty' do
        expect(ri_json.dig('requested_items', 0, 'custom_fields', field_label_shared)).to be_nil
      end

      sample_value = "Sample text value #{time_string}"
      sr_data = {
        email: prefill_requester_email,
        custom_fields: {
          field_label_shared => sample_value
        }
      }
      place_json2 = place_service_request_v2(display_id: item_display_id, body: sr_data, headers: v2_headers)
      expect(response).to have_http_status(:ok)
      sr_id2 = place_json2.dig('service_request', 'id')

      ri_json2 = list_ticket_requested_items(ticket_id: sr_id2, headers: v2_headers)
      expect(response).to have_http_status(:ok)
      aggregate_failures 'SR with custom field payload matches submitted value (automation keying)' do
        expect(ri_json2.dig('requested_items', 0, 'custom_fields', field_label_shared))
          .to eq(sr_data[:custom_fields][field_label_shared])
      end
    end
  end

  it 'covers custom_paragraph shared field prepopulation, item link, SR custom field behaviour',
     testID: '61768239' do
    field_label = "para_field_#{time_string}"
    placeholder_text = "Enter detailed description here - #{time_string}"

    payload = generate_common_payload(
      field_label, 'custom_paragraph', placeholder_text, nil, {}, prepopulation_value
    )
    create_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    aggregate_failures 'create custom_paragraph shared field with prepopulation' do
      expect(create_json).to have_key('shared_field')
      expect(create_json.dig('shared_field', 'field_options', 'prepopulation_value')).to eq(prepopulation_value)
    end

    shared_field_id = create_json.dig('shared_field', 'id')

    catalog_item = create_catalog_item_via_private_api(name: field_label, category_id: prefill_category_id, headers: admin_cookie_headers)
    item_display_id = catalog_item.dig('service_item', 'display_id')

    Sidekiq::Testing.inline! do
      link_workspace_shared_field(
        workspace_id: @workspace_id,
        shared_field_id: shared_field_id,
        headers: admin_cookie_headers,
        form_ids: [catalog_item.dig('service_item', 'id')]
      )
      expect(response).to have_http_status(:accepted)

      place_json = place_service_request_v2(
        display_id: item_display_id,
        body: { email: prefill_requester_email },
        headers: v2_headers
      )
      expect(response).to have_http_status(:ok)
      sr_id = place_json.dig('service_request', 'id')

      ri_json = list_ticket_requested_items(ticket_id: sr_id, headers: v2_headers)
      expect(response).to have_http_status(:ok)
      aggregate_failures 'SR without custom field payload' do
        expect(ri_json.dig('requested_items', 0, 'custom_fields', field_label)).to be_nil
      end

      sample_value = "Sample text value #{time_string}"
      sr_data = {
        email: prefill_requester_email,
        custom_fields: {
          field_label => sample_value
        }
      }
      place_json2 = place_service_request_v2(display_id: item_display_id, body: sr_data, headers: v2_headers)
      expect(response).to have_http_status(:ok)
      sr_id2 = place_json2.dig('service_request', 'id')

      ri_json2 = list_ticket_requested_items(ticket_id: sr_id2, headers: v2_headers)
      expect(response).to have_http_status(:ok)
      aggregate_failures 'SR with custom field payload' do
        expect(ri_json2.dig('requested_items', 0, 'custom_fields', field_label))
          .to eq(sr_data[:custom_fields][field_label])
      end
    end
  end

  it 'rejects custom_big_number shared field with prepopulation_value',
     testID: '61768240' do
    field_label = "number_field_#{time_string}"
    placeholder_text = "Enter number value - #{time_string}"
    payload = generate_common_payload(
      field_label, 'custom_big_number', placeholder_text, nil, {}, prepopulation_value
    )
    err_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect_prepopulation_not_supported_error(err_json)
  end

  it 'rejects custom_decimal shared field with prepopulation_value',
     testID: '61768241' do
    field_label = "decimal_field_#{time_string}"
    placeholder_text = "Enter decimal value (e.g., 123.45) - #{time_string}"
    payload = generate_common_payload(
      field_label, 'custom_decimal', placeholder_text, nil, {}, prepopulation_value
    )
    err_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect_prepopulation_not_supported_error(err_json)
  end

  it 'rejects custom_url shared field with prepopulation_value',
     testID: '61768242' do
    field_label = "url_field_#{time_string}"
    placeholder_text = "Enter URL (e.g., https://example.com) - #{time_string}"
    payload = generate_common_payload(
      field_label, 'custom_url', placeholder_text, nil, {}, prepopulation_value
    )
    err_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect_prepopulation_not_supported_error(err_json)
  end

  it 'rejects custom_checkbox shared field with prepopulation_value',
     testID: '61768243' do
    field_label = "checkbox_field_#{time_string}"
    payload = generate_common_payload(
      field_label, 'custom_checkbox', nil, nil, {}, prepopulation_value
    )
    err_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect_prepopulation_not_supported_error(err_json)
  end

  it 'rejects custom_dropdown shared field with choices and prepopulation_value',
     testID: '61768244' do
    field_label = "dropdown_field_#{time_string}"
    choices = [
      { 'value' => "Option 1 - #{time_string}", 'position' => 1 },
      { 'value' => "Option 2 - #{time_string}", 'position' => 2 },
      { 'value' => "Option 3 - #{time_string}", 'position' => 3 }
    ]
    payload = generate_common_payload(
      field_label, 'custom_dropdown', nil, choices, {}, prepopulation_value
    )
    err_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect_prepopulation_not_supported_error(err_json)
  end

  it 'rejects custom_multi_select_dropdown shared field with prepopulation_value',
     testID: '61768245' do
    field_label = "multi_select_dropdown_field_#{time_string}"
    choices = [
      { 'value' => "Multi Option 1 - #{time_string}", 'position' => 1 },
      { 'value' => "Multi Option 2 - #{time_string}", 'position' => 2 },
      { 'value' => "Multi Option 3 - #{time_string}", 'position' => 3 },
      { 'value' => "Multi Option 4 - #{time_string}", 'position' => 4 }
    ]
    payload = generate_common_payload(
      field_label, 'custom_multi_select_dropdown', nil, choices, {}, prepopulation_value
    )
    err_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect_prepopulation_not_supported_error(err_json)
  end

  it 'rejects custom_date_time shared field with prepopulation_value',
     testID: '61768246' do
    field_label = "date_time_field_#{time_string}"
    payload = generate_common_payload(
      field_label, 'custom_date_time', nil, nil, {}, prepopulation_value
    )
    err_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect_prepopulation_not_supported_error(err_json)
  end

  it 'rejects custom_static_rich_text shared field with prepopulation_value',
     testID: '61768247' do
    field_label = "rich_text_content_field_#{time_string}"
    rich_text_options = {
      'field_options' => {
        'visible_in_portal' => true,
        'visible_in_agent_portal' => true,
        'displayed_to_requester' => true,
        'requester_can_edit' => true,
        'visible_in_public' => false,
        'required_for_create' => false,
        'required_for_closure' => false,
        'content_name' => "RichTextContent#{time_string}"
      }
    }
    payload = generate_common_payload(
      field_label, 'custom_static_rich_text', nil, nil, rich_text_options, prepopulation_value
    )
    err_json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect_prepopulation_not_supported_error(err_json)
  end
end
