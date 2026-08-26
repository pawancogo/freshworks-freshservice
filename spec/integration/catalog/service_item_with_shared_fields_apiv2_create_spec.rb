# frozen_string_literal: true

# Converted from freshservice_automation (prestaging):
# spec/ESM/API_V2/Service_Catalogue/service_item_with_shared_fields_apiv2_create_spec.rb
#
# We use before (each), not before(:all): class-level hooks are fragile in our dev integration
# environment (request stack / account context). ensure_shared_fields_fixture! still runs every
# example; the presence check skips work when a full fixture is already on the reference form
# (e.g. partial leftovers). @account comes from integration_spec_helper’s load_account.
#
# Workspace: primary (else first) from Active Record — workspaces are never empty.
#
# CONVERSION SUMMARY (Step 7)
# | Source testId | Status   | Notes |
# |---------------|----------|-------|
# | 61743739      | Converted | Service item with references to all fixture shared fields. |
# | 61743740      | Converted | Reuses fixture text shared field + inline custom_static_rich_text. |
# | 61743743      | Converted | Invalid shared field id → 400 (uses fixture category only). |
# | (e.step only) | N/A      | Source e.step wrappers only; no separate API surface. |

REQUIRED_SHARED_FIELD_TYPES = %w[
  custom_text custom_paragraph custom_dropdown custom_checkbox custom_big_number
  custom_date_time custom_url custom_decimal custom_multi_select_dropdown custom_static_rich_text
].freeze

# [detail_key, persisted field_type] — used to hydrate @shared_field_details from DB payloads
SHARED_FIELD_HYDRATE_PAIRS = [
  %w[text custom_text],
  %w[paragraph custom_paragraph],
  %w[dropdown custom_dropdown],
  %w[checkbox custom_checkbox],
  %w[number custom_big_number],
  %w[date custom_date_time],
  %w[url custom_url],
  %w[decimal custom_decimal],
  %w[multiselect custom_multi_select_dropdown],
  %w[rich_text custom_static_rich_text]
].freeze

# Shared across fixture setup; keeps fixture_create_number_date_url_decimal! under Metrics/MethodLength.
FIXTURE_DATE_ONLY_FIELD_OPTIONS = {
  'field_options' => {
    'visible_in_portal' => true,
    'visible_in_agent_portal' => true,
    'displayed_to_requester' => true,
    'requester_can_edit' => true,
    'visible_in_public' => false,
    'required_for_create' => false,
    'required_for_closure' => false,
    'date_only' => true
  }
}.freeze

RSpec.describe 'API v2 create service catalog item with shared fields', type: :request do
  include Integration::Core::ServiceCatalogApiHelper
  include Integration::Core::ServiceCatalogSharedFieldPublicPayloads

  let(:headers) { {} }

  def admin_cookie_headers
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(@admin_user)
    }
  end

  def v2_headers
    admin_cookie_headers.merge('Authorization' => generate_authorization_header(@admin_user))
  end

  before do
    # @account: integration_spec_helper config.before(:each, type: :request) → load_account(Account.itsm)
    @admin_user = User.find_by!(email: 'sample@freshservice.com')
    @account.features.business_object.create rescue nil
    @account.features.service_catalog.create rescue nil

    @account.make_current
    assign_primary_workspace_from_account!
    @account.make_current
    @workspace.make_current
    enable_flag(:itsm_custom_object_shared_fields)
    enable_flag(:itsm_sr_new_fields)
    @account.enable_support_v2

    ensure_shared_fields_fixture!
    @category_id = create_service_category_via_api!(name_suffix: @fixture_time_string)
  end

  after do
    load_account(Account.itsm)
    @account.make_current
    clear_flag(:itsm_custom_object_shared_fields)
    clear_flag(:itsm_sr_new_fields)
    @account.disable_support_v2
  end

  def assign_primary_workspace_from_account!
    @workspace = @account.workspaces.find_by(primary: true) || @account.workspaces.first!
    @workspace_id = @workspace.display_id
  end

  def ensure_shared_fields_fixture!
    ensure_service_catalog_reference_form!(@workspace)
    fields = persisted_reference_form_fields_payload

    if complete_shared_fields_fixture?(fields)
      hydrate_shared_fields_fixture_from_list!(fields)
    else
      clear_available_service_catalog_shared_fields(@workspace) if fields.any?
      @fixture_time_string = Time.zone.now.strftime('%H%M%S')
      create_shared_fields_fixture_via_public_api!
    end
  end

  # Builds API-shaped hashes from DB so we can reuse the same hydrate path without GET /api/_/ws/.../shared-fields
  # (cookie-only requests get 403 on that private index).
  def persisted_reference_form_fields_payload
    @workspace.reload
    form = @workspace.service_catalog_reference_form
    return [] if form.blank?

    form.fields.reject { |f| f.try(:deleted) }.map { |f| shared_field_hash_from_persisted_field(f) }
  end

  def shared_field_hash_from_persisted_field(field)
    fo = field.field_options
    fo = fo.deep_stringify_keys if fo.respond_to?(:deep_stringify_keys)
    fo = {} if fo.blank?

    {
      'id' => field.id,
      'label' => field.try(:label_value) || field.label,
      'field_type' => field.field_type,
      'required' => field.required,
      'field_options' => fo
    }
  end

  def complete_shared_fields_fixture?(fields)
    return false if fields.blank?

    types = fields.filter_map { |f| f['field_type'] }.uniq
    REQUIRED_SHARED_FIELD_TYPES.all? { |ft| types.include?(ft) }
  end

  def hydrate_shared_fields_fixture_from_list!(fields)
    by_type = fields.each_with_object({}) do |f, h|
      ft = f['field_type']
      h[ft] ||= f if ft
    end
    @shared_field_details = SHARED_FIELD_HYDRATE_PAIRS.to_h { |detail_key, ftype| [detail_key, by_type.fetch(ftype)] }
    @shared_field_ids = @shared_field_details.values.map { |sf| sf['id'] }

    text_label = @shared_field_details['text']['label'].to_s
    @fixture_time_string = text_label.match(/Text Shared Field (.+)/)&.[](1) || Time.zone.now.strftime('%H%M%S')
  end

  def create_shared_field_via_public_api!(label:, field_type:, placeholder: nil, choices: nil, additional_options: {})
    payload = generate_common_payload(label, field_type, placeholder, choices, additional_options)
    json = post_public_service_catalog_shared_fields_v2(
      workspace_id: @workspace_id,
      headers: v2_headers,
      root_json: { shared_field: payload }
    )
    expect(response).to have_http_status(:created)
    json.fetch('shared_field')
  end

  def create_service_category_via_api!(name_suffix:)
    cat = create_service_category(
      name: "Shared Fields Category #{name_suffix}",
      description: 'Category for service item + shared fields',
      ws_id: @workspace_id,
      headers: admin_cookie_headers
    )
    expect(response).to be_successful
    cat.dig('service_category', 'id').tap do |id|
      raise StandardError, "Category creation failed: #{response.body}" unless id
    end
  end

  def create_shared_fields_fixture_via_public_api!
    suffix = @fixture_time_string
    @shared_field_details = {}
    @shared_field_ids = []
    fixture_create_text_paragraph_dropdown_checkbox!(suffix)
    fixture_create_number_date_url_decimal!(suffix)
    fixture_create_multiselect_rich_text!(suffix)
  end

  def fixture_create_text_paragraph_dropdown_checkbox!(suffix)
    add_fixture_shared_field!(
      'text',
      label: "Text Shared Field #{suffix}",
      field_type: 'custom_text',
      placeholder: 'Enter text here'
    )
    add_fixture_shared_field!(
      'paragraph',
      label: "Paragraph Shared Field #{suffix}",
      field_type: 'custom_paragraph',
      placeholder: 'Enter paragraph here'
    )
    dropdown_choices = [
      { 'value' => "Dropdown Option 1 #{suffix}", 'position' => 1 },
      { 'value' => "Dropdown Option 2 #{suffix}", 'position' => 2 }
    ]
    add_fixture_shared_field!(
      'dropdown',
      label: "Dropdown Shared Field #{suffix}",
      field_type: 'custom_dropdown',
      choices: dropdown_choices
    )
    add_fixture_shared_field!(
      'checkbox',
      label: "Checkbox Shared Field #{suffix}",
      field_type: 'custom_checkbox'
    )
  end

  def fixture_create_number_date_url_decimal!(suffix)
    add_fixture_shared_field!(
      'number',
      label: "Number Shared Field #{suffix}",
      field_type: 'custom_big_number',
      placeholder: 'Enter number'
    )
    add_fixture_shared_field!(
      'date',
      label: "Date Shared Field #{suffix}",
      field_type: 'custom_date_time',
      additional_options: FIXTURE_DATE_ONLY_FIELD_OPTIONS
    )
    add_fixture_shared_field!(
      'url',
      label: "URL Shared Field #{suffix}",
      field_type: 'custom_url',
      placeholder: 'Enter URL'
    )
    add_fixture_shared_field!(
      'decimal',
      label: "Decimal Shared Field #{suffix}",
      field_type: 'custom_decimal',
      placeholder: 'Enter decimal'
    )
  end

  def fixture_create_multiselect_rich_text!(suffix)
    add_fixture_shared_field!(
      'multiselect',
      label: "Multiselect Shared Field #{suffix}",
      field_type: 'custom_multi_select_dropdown',
      choices: fixture_multiselect_choices(suffix)
    )
    add_fixture_shared_field!(
      'rich_text',
      label: "Rich Text Shared Field #{suffix}",
      field_type: 'custom_static_rich_text',
      additional_options: fixture_rich_text_additional_options(suffix)
    )
  end

  def fixture_multiselect_choices(suffix)
    [
      { 'value' => "Multi Option 1 #{suffix}", 'position' => 1 },
      { 'value' => "Multi Option 2 #{suffix}", 'position' => 2 },
      { 'value' => "Multi Option 3 #{suffix}", 'position' => 3 }
    ]
  end

  def fixture_rich_text_additional_options(suffix)
    {
      'field_options' => {
        'visible_in_portal' => true,
        'visible_in_agent_portal' => true,
        'displayed_to_requester' => true,
        'requester_can_edit' => true,
        'visible_in_public' => false,
        'required_for_create' => false,
        'required_for_closure' => false,
        'content_name' => "RichTextContent#{suffix}"
      }
    }
  end

  def add_fixture_shared_field!(detail_key, label:, field_type:, placeholder: nil, choices: nil, additional_options: {})
    sf = create_shared_field_via_public_api!(
      label: label,
      field_type: field_type,
      placeholder: placeholder,
      choices: choices,
      additional_options: additional_options
    )
    @shared_field_details[detail_key] = sf
    @shared_field_ids << sf['id']
  end

  def base_service_item_attrs(name, category_id)
    {
      'name' => name,
      'category_id' => category_id,
      'short_description' => 'Service item with shared fields',
      'description' => 'Testing shared field integration',
      'delivery_time' => 10,
      'cost' => '100',
      'visibility' => Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
    }
  end

  def create_catalog_item_body(service_item_attrs)
    {
      'service_item' => service_item_attrs,
      'workspace_id' => @workspace_id
    }
  end

  def fixture_shared_field_detail_for_catalog_custom_field(field)
    ref = field['reference'] || field[:reference]
    ref_id = ref && (ref['field_id'] || ref[:field_id])
    return @shared_field_details.values.find { |sf| sf['id'].to_s == ref_id.to_s } if ref_id.present?

    label = field['label'] || field[:label]
    @shared_field_details.values.find { |sf| sf['label'].to_s == label.to_s }
  end

  it 'creates a service item referencing all shared field types', testID: '61743739' do
    suffix = @fixture_time_string
    item_name = "Service Item with All Shared Fields #{suffix}"
    custom_fields = @shared_field_ids.map { |field_id| { 'reference' => { 'field_id' => field_id } } }
    body = create_catalog_item_body(
      base_service_item_attrs(item_name, @category_id).merge('custom_fields' => custom_fields)
    )

    json = create_service_catalog_item(body: body, headers: v2_headers)
    expect(response).to have_http_status(:ok)

    service_item = json['service_item']
    aggregate_failures do
      expect(service_item['name']).to eq(item_name)
      expect(service_item['category_id'].to_i).to eq(@category_id.to_i)
      expect(service_item['workspace_id'].to_i).to eq(@workspace_id.to_i)

      custom_fields_resp = service_item['custom_fields']
      expect(custom_fields_resp).to be_an(Array)
      expect(custom_fields_resp.length).to eq(@shared_field_ids.length)

      custom_fields_resp.each do |field|
        shared_field_detail = fixture_shared_field_detail_for_catalog_custom_field(field)
        expect(shared_field_detail).to be_present

        ref_id = field.dig('reference', 'field_id') || field.dig(:reference, :field_id)
        expect(ref_id.to_s).to eq(shared_field_detail['id'].to_s) if ref_id.present?

        if field['field_type'] == 'custom_static_rich_text'
          expect(field['label']).to eq("Rich Text Shared Field #{suffix}")
        else
          expect(field['label']).to eq(shared_field_detail['label'])
        end
        expect(field['required']).to eq(shared_field_detail['required'])
        expect(field['deleted']).to eq(false)
        expect(field['item_id']).to eq(service_item['id'])

        next unless field['field_type'] == 'custom_static_rich_text'

        cn = shared_field_detail.dig('field_options', 'content_name')
        expect(field.dig('field_options', 'content_name')).to eq(cn) if cn.present?
      end
    end
  end

  it 'creates a service item with shared field and inline custom static rich text', testID: '61743740' do
    suffix = @fixture_time_string
    text_shared = @shared_field_details['text']

    item_name = "Employee Form #{suffix}"
    bio_label = "Employee Bio #{suffix}"
    bio_content = "Bio Field #{suffix}"
    custom_fields = [
      { 'reference' => { 'field_id' => text_shared['id'] } },
      {
        'label' => bio_label,
        'required' => false,
        'field_options' => {
          'content_name' => bio_content,
          'displayed_to_requester' => true,
          'requester_can_edit' => true
        },
        'field_type' => 'custom_static_rich_text'
      }
    ]
    body = create_catalog_item_body(
      base_service_item_attrs(item_name, @category_id).merge(
        'short_description' => 'Employee Details Form',
        'description' => 'Employee Information Form',
        'cost' => '12',
        'custom_fields' => custom_fields
      )
    )

    json = create_service_catalog_item(body: body, headers: v2_headers)
    expect(response).to have_http_status(:ok)

    service_item = json['service_item']
    aggregate_failures do
      expect(service_item['name']).to eq(item_name)
      expect(service_item['category_id'].to_i).to eq(@category_id.to_i)
      expect(service_item['workspace_id'].to_i).to eq(@workspace_id.to_i)

      cfs = service_item['custom_fields']
      expect(cfs).to be_an(Array)
      expect(cfs.length).to eq(2)

      cfs.each do |field|
        if field.dig('reference', 'field_id').to_s == text_shared['id'].to_s
          expect(field['required']).to eq(text_shared['required'])
          expect(field['deleted']).to eq(false)
          expect(field['item_id']).to eq(service_item['id'])
        else
          expect(field['label']).to eq(bio_label)
          expect(field['required']).to eq(false)
          expect(field['deleted']).to eq(false)
          expect(field['item_id']).to eq(service_item['id'])
          expect(field['field_options']).to be_a(Hash)
          expect(field['field_options']['content_name']).to eq(bio_content)
        end
      end
    end
  end

  it 'returns bad request when shared field reference id is invalid', testID: '61743743' do
    suffix = @fixture_time_string
    item_name = "Service Item with Invalid Shared Field #{suffix}"
    body = create_catalog_item_body(
      base_service_item_attrs(item_name, @category_id).merge(
        'short_description' => 'Service item with invalid shared field',
        'description' => 'Testing error handling for invalid shared field ID',
        'delivery_time' => 5,
        'cost' => '25',
        'custom_fields' => [
          { 'reference' => { 'field_id' => 'invalid-field-id-12345' } }
        ]
      )
    )

    json = create_service_catalog_item(body: body, headers: v2_headers)
    expect(response).to have_http_status(:bad_request)
    expect(json['errors'][0]['message']).to eq('Invalid shared field id.')
  end
end
