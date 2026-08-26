# frozen_string_literal: true

RSpec.describe 'API v2 service catalog custom fields prepopulation', type: :request do
  include Integration::Core::ServiceCatalogApiHelper
  include Integration::Core::TicketApiHelper
  include Integration::WorkspaceApiHelper

  let(:headers) { {} }

  let(:admin_cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(@admin_user)
    }
  end

  before do
    @account = make_account_current
    host! @account.full_domain
    @admin_user = User.find_by!(email: 'sample@freshservice.com')
    @account.make_current

    ws_list = list_workspaces(headers: admin_cookie_headers)
    workspaces = ws_list.is_a?(Hash) ? (ws_list['workspaces'] || []) : Array(ws_list)
    ws = workspaces.find { |w| w['primary'] } || workspaces.first
    raise StandardError, 'No workspace for category setup' unless ws

    @workspace_id = ws['id']
    @workspace = @account.workspaces.find_by(display_id: @workspace_id)
    @account.make_current
    @workspace&.make_current

    result = create_service_category(
      name: "Prepop Category #{SecureRandom.hex(4)}",
      description: 'Test category for custom field prepopulation',
      ws_id: @workspace_id,
      headers: admin_cookie_headers
    )
    expect(response).to have_http_status(:created)
    @category_id = result.dig('service_category', 'id')
    raise StandardError, "Category creation failed: #{response.body}" unless @category_id
  end

  let(:admin_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@admin_user)
    }
  end

  let(:prepopulation_value) { '{{requester.first_name}}' }

  let(:time_string) { Time.zone.now.strftime('%H%M%S%L') }

  # Builds the full POST body for /api/v2/service-catalog/items
  def service_item_payload(name:, custom_fields:)
    {
      service_item: {
        name: name,
        category_id: @category_id,
        short_description: "Test item for prepopulation - #{name}",
        description: "Testing custom field prepopulation for #{name}",
        visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
        custom_fields: custom_fields
      }
    }
  end

  def create_item_and_return_parsed(name:, custom_fields:)
    body = service_item_payload(name: name, custom_fields: custom_fields)
    create_service_catalog_item(body: body, headers: admin_headers)
  end

  # ────────────────────────────────────────────────────────────────
  #  Happy path: supported field types (custom_text, custom_paragraph)
  # ────────────────────────────────────────────────────────────────

  describe 'POST /api/v2/service-catalog/items — supported prepopulation field types' do
    it 'creates service item with custom_text field having prepopulation_value and verifies SR behaviour',
       testID: '61768248' do
      field_label = "text_#{time_string}"
      item_name = "SC Text Prepop #{time_string}"

      aggregate_failures 'create item with prepopulated text field' do
        parsed = create_item_and_return_parsed(
          name: item_name,
          custom_fields: [{
            label: field_label,
            required: false,
            field_options: {
              visible_in_portal: true,
              displayed_to_requester: true,
              requester_can_edit: true,
              prepopulation_value: prepopulation_value
            },
            field_type: 'custom_text'
          }]
        )
        expect(response).to have_http_status(:ok)
        text_field = parsed.dig('service_item', 'custom_fields')&.find { |f| f['label'] == field_label }
        expect(text_field).to be_present
        expect(text_field.dig('field_options', 'prepopulation_value')).to eq(prepopulation_value)
      end

      item_display_id = parsed_response.dig('service_item', 'display_id')

      aggregate_failures 'SR created via API does not have prepopulation value' do
        sr_body = { email: @admin_user.email }
        place_service_request_v2(display_id: item_display_id, body: sr_body, headers: admin_headers)
        expect(response).to have_http_status(:ok).or have_http_status(:created)
        sr_id = parsed_response.dig('service_request', 'id')

        ri_parsed = list_ticket_requested_items(ticket_id: sr_id, headers: admin_headers)
        expect(response).to have_http_status(:ok)
        custom_field_value = ri_parsed.dig('requested_items', 0, 'custom_fields', field_label)
        expect(custom_field_value).to be_nil
      end

      aggregate_failures 'user can provide values to prepopulation fields' do
        sr_body = {
          email: @admin_user.email,
          custom_fields: { field_label => "Sample text value #{time_string}" }
        }
        place_service_request_v2(display_id: item_display_id, body: sr_body, headers: admin_headers)
        expect(response).to have_http_status(:ok).or have_http_status(:created)
        sr_id = parsed_response.dig('service_request', 'id')

        ri_parsed = list_ticket_requested_items(ticket_id: sr_id, headers: admin_headers)
        expect(response).to have_http_status(:ok)
        custom_field_value = ri_parsed.dig('requested_items', 0, 'custom_fields', field_label)
        expect(custom_field_value).to eq(sr_body[:custom_fields][field_label])
      end
    end

    it 'creates service item with custom_paragraph field having prepopulation_value and verifies SR behaviour',
       testID: '61768249' do
      field_label = "para_#{time_string}"
      item_name = "SC Paragraph Prepop #{time_string}"

      aggregate_failures 'create item with prepopulated paragraph field' do
        parsed = create_item_and_return_parsed(
          name: item_name,
          custom_fields: [{
            label: field_label,
            required: false,
            field_options: {
              visible_in_portal: true,
              displayed_to_requester: true,
              requester_can_edit: true,
              prepopulation_value: prepopulation_value
            },
            field_type: 'custom_paragraph'
          }]
        )
        expect(response).to have_http_status(:ok)
        paragraph_field = parsed.dig('service_item', 'custom_fields')&.find { |f| f['label'] == field_label }
        expect(paragraph_field).to be_present
        expect(paragraph_field.dig('field_options', 'prepopulation_value')).to eq(prepopulation_value)
      end

      item_display_id = parsed_response.dig('service_item', 'display_id')

      aggregate_failures 'SR created via API does not have prepopulation value' do
        sr_body = { email: @admin_user.email }
        place_service_request_v2(display_id: item_display_id, body: sr_body, headers: admin_headers)
        expect(response).to have_http_status(:ok).or have_http_status(:created)
        sr_id = parsed_response.dig('service_request', 'id')

        ri_parsed = list_ticket_requested_items(ticket_id: sr_id, headers: admin_headers)
        expect(response).to have_http_status(:ok)
        custom_field_value = ri_parsed.dig('requested_items', 0, 'custom_fields', field_label)
        expect(custom_field_value).to be_nil
      end

      aggregate_failures 'user can provide values to prepopulation fields' do
        sr_body = {
          email: @admin_user.email,
          custom_fields: { field_label => "Sample paragraph value #{time_string}" }
        }
        place_service_request_v2(display_id: item_display_id, body: sr_body, headers: admin_headers)
        expect(response).to have_http_status(:ok).or have_http_status(:created)
        sr_id = parsed_response.dig('service_request', 'id')

        ri_parsed = list_ticket_requested_items(ticket_id: sr_id, headers: admin_headers)
        expect(response).to have_http_status(:ok)
        custom_field_value = ri_parsed.dig('requested_items', 0, 'custom_fields', field_label)
        expect(custom_field_value).to eq(sr_body[:custom_fields][field_label])
      end
    end
  end

  # ────────────────────────────────────────────────────────────────
  #  Error path: unsupported field types
  # ────────────────────────────────────────────────────────────────

  describe 'POST /api/v2/service-catalog/items — unsupported prepopulation field types' do
    shared_examples 'rejects prepopulation for unsupported field type' do |field_type:, test_id:, extra_attrs: {}|
      it "returns 400 for #{field_type} with prepopulation_value", testID: test_id do
        field_label = "#{field_type.delete_prefix('custom_')}_#{time_string}"
        item_name = "SC #{field_type.titleize} Prepop #{time_string}"

        field_def = {
          label: field_label,
          required: false,
          field_options: {
            visible_in_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            prepopulation_value: prepopulation_value
          },
          field_type: field_type
        }.deep_merge(extra_attrs)

        create_item_and_return_parsed(name: item_name, custom_fields: [field_def])

        aggregate_failures do
          expect(response).to have_http_status(:bad_request)
          error_msg = parsed_response.dig('errors', 0, 'message') ||
                      parsed_response.dig('message')
          expect(error_msg).to include(field_label).or include('does not a support pre population')
        end
      end
    end

    context 'custom_big_number field' do
      include_examples 'rejects prepopulation for unsupported field type',
                       field_type: 'custom_big_number', test_id: '61768305'
    end

    context 'custom_decimal field' do
      include_examples 'rejects prepopulation for unsupported field type',
                       field_type: 'custom_decimal', test_id: '61768306'
    end

    context 'custom_url field' do
      include_examples 'rejects prepopulation for unsupported field type',
                       field_type: 'custom_url', test_id: '61768307'
    end

    context 'custom_checkbox field' do
      include_examples 'rejects prepopulation for unsupported field type',
                       field_type: 'custom_checkbox', test_id: '61768308'
    end

    context 'custom_dropdown field' do
      include_examples 'rejects prepopulation for unsupported field type',
                       field_type: 'custom_dropdown', test_id: '61768309',
                       extra_attrs: {
                         choices: [
                           { value: 'Option 1' },
                           { value: 'Option 2' },
                           { value: 'Option 3' }
                         ]
                       }
    end

    context 'custom_date_time field' do
      include_examples 'rejects prepopulation for unsupported field type',
                       field_type: 'custom_date_time', test_id: '61768310',
                       extra_attrs: {
                         field_options: { date_only: false }
                       }
    end

    it 'returns 400 for custom_static_rich_text, custom_multi_select_dropdown, and nested_field with prepopulation_value',
       testID: '61768311' do
      field_label_rte = "rich_text_#{time_string}"
      field_label_multi = "multi_select_#{time_string}"
      field_label_nested = "nested_#{time_string}"

      custom_fields = [
        {
          label: field_label_rte,
          required: false,
          field_options: {
            content_name: "Rich Text Content #{time_string}",
            displayed_to_requester: true,
            requester_can_edit: true,
            visible_in_portal: true,
            prepopulation_value: prepopulation_value
          },
          field_type: 'custom_static_rich_text'
        },
        {
          label: field_label_multi,
          required: false,
          field_options: {
            displayed_to_requester: true,
            requester_can_edit: true,
            visible_in_portal: true,
            prepopulation_value: prepopulation_value
          },
          choices: [
            { value: "Option 1 #{time_string}" },
            { value: "Option 2 #{time_string}" },
            { value: "Option 3 #{time_string}" }
          ],
          field_type: 'custom_multi_select_dropdown'
        },
        {
          label: field_label_nested,
          field_type: 'nested_field',
          required: false,
          field_options: {
            displayed_to_requester: true,
            requester_can_edit: true,
            visible_in_portal: true,
            prepopulation_value: prepopulation_value
          },
          levels: [
            { label: "Level 2 #{time_string}", description: 'Second level', level: 2, position: 1, type: 'dropdown', action: 'create' },
            { label: "Level 3 #{time_string}", description: 'Third level', level: 3, position: 1, type: 'dropdown', action: 'create' }
          ],
          choices: [
            {
              label: 'Category 1', position: '0',
              nested_options: [
                {
                  label: 'Subcategory 1.1', position: '0',
                  nested_options: [
                    { label: 'Item 1.1.1', position: '0' },
                    { label: 'Item 1.1.2', position: '0' }
                  ]
                },
                {
                  label: 'Subcategory 1.2', position: '0',
                  nested_options: [{ label: 'Item 1.2.1', position: '0' }]
                }
              ]
            },
            {
              label: 'Category 2', position: '0',
              nested_options: [
                {
                  label: 'Subcategory 2.1', position: '0',
                  nested_options: [
                    { label: 'Item 2.1.1', position: '0' },
                    { label: 'Item 2.1.2', position: '0' },
                    { label: 'Item 2.1.3', position: '0' }
                  ]
                }
              ]
            }
          ]
        }
      ]

      create_item_and_return_parsed(
        name: "SC Multi Unsupported Prepop #{time_string}",
        custom_fields: custom_fields
      )

      aggregate_failures do
        expect(response).to have_http_status(:bad_request)
        errors = parsed_response['errors'] || [{ 'message' => parsed_response['message'] }]
        error_messages = errors.map { |e| e['message'] }

        expect(error_messages).to include(
          a_string_including(field_label_rte).or(a_string_including('does not a support pre population'))
        )
        expect(error_messages).to include(
          a_string_including(field_label_multi).or(a_string_including('does not a support pre population'))
        )
        expect(error_messages).to include(
          a_string_including(field_label_nested).or(a_string_including('does not a support pre population'))
        )
      end
    end
  end
end
