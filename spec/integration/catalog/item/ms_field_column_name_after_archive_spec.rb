# frozen_string_literal: true
# Integration tests: SR details page does not throw 500 when the catalog item has
# multiselect field for standard lookup (TC-61812581) or custom lookup (TC-61812580)
# after archiving an MS field and adding a new MS lookup field.
#
# Steps (per test case):
# 1. Create catalog item with a multi select field
# 2. Create SR (service request) for the item
# 3. Archive the MS field in service catalog
# 4. Create standard lookup (TC-61812581) or custom lookup (TC-61812580) multi select field
# 5. Open the already created SR
# Expected: SR details page opens without 500.
#
require_relative '../../../integration_spec_helper'
require Rails.root.join('spec/support/itil/catalog_item_helper')

::RSpec.describe 'SR details page with MS field after archive', type: :request do
  include ::Catalog::ItemHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }
  let(:headers) { {} }

  before do
    @account = make_account_current
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/x-www-form-urlencoded'
    headers['Accept'] = 'application/json'
  end

  let(:category) { create_service_category(nil, account_id: ::Account.current.id) }

  def build_field_for_put(field)
    h = case field
        when Hash then field.deep_stringify_keys
        when ->(f) { f.respond_to?(:to_h) } then field.to_h.deep_stringify_keys
        else build_field_hash_from_accessors(field)
    end
    h['field_options'] = (h['field_options'] || {}).stringify_keys
    h.merge!('custom' => true, 'visible' => true, 'action' => 'update', 'choices' => [])
  end

  # Catalog::ItemFormField has no .attributes; build hash from accessors
  def build_field_hash_from_accessors(field)
    keys = %w[id label name deleted field_type position required column_name form_id created_at updated_at]
    h = keys.each_with_object({}) { |key, acc| acc[key] = field.public_send(key) if field.respond_to?(key) }
    h['type'] = field.public_send(:type) if field.respond_to?(:type)
    h['item_id'] = field.public_send(:form_id) if field.respond_to?(:form_id)
    h['field_options'] = (field.field_options || {}).stringify_keys if field.respond_to?(:field_options)
    h.stringify_keys
  end

  def put_update_item(item, json_data)
    put "/catalog/items/#{item.display_id}", params: {
      catalog_item: {
        name: item.name,
        description: item.description,
        short_description: item.short_description,
        category_id: item.category_id,
        visibility: item.visibility,
        version: item.version
      },
      jsonData: json_data.to_s
    }, headers: headers
    item.reload
  end

  def build_new_lookup_field(ms_lookup_type)
    label = (ms_lookup_type == :standard_lookup) ? 'MS Standard Lookup' : 'MS Custom Lookup'
    new_lookup = get_field({ type: :custom_multi_lookup, label: label, generate_id: :true })
    new_lookup[:field_options] ||= {}
    new_lookup[:field_options].merge!(
      'link' => '/lookup',
      'conditions' => '[]'
    )
    if ms_lookup_type == :standard_lookup
      new_lookup[:field_options]['data_source'] = LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters].to_s
    else
      new_lookup[:field_options]['data_source'] = 'bo_1'
      new_lookup[:field_options]['bo_id'] = 1
    end
    new_lookup
  end

  def setup_item_with_ms_field
    item = create_service_item(category.id, visibility: visibility)
    item.fields = [get_field({ type: :custom_multi_select_dropdown, label: 'MS Original', generate_id: :true })]
    item.save!
    item.reload
    item
  end

  def archive_and_build_fields_payload(item, ms_lookup_type)
    ms_field = item.fields.first
    ms_field.field_options = (ms_field.field_options || {}).merge('archived' => 'true')
    [build_field_for_put(ms_field), build_field_for_put(build_new_lookup_field(ms_lookup_type))]
  end

  def run_sr_details_flow(ms_lookup_type:)
    item = setup_item_with_ms_field
    service_request = create_service_request
    create_catalog_requested_item(service_request.id, item.id, 1)

    item.fields = archive_and_build_fields_payload(item, ms_lookup_type)
    item.save!
    item.reload

    get "/api/_/tickets/#{service_request.display_id}", headers: headers
    response
  end

  describe 'SR details page with multiselect fields after archive' do
    it 'TC-61812581: Verify SR details page is not throwing 500 when the item has multiselect field for standard lookup' do
      response = run_sr_details_flow(ms_lookup_type: :standard_lookup)
      expect(response).not_to have_http_status(:internal_server_error),
        "Expected SR details page not to return 500, got #{response.status}"
    end

    it 'TC-61812580: Verify SR details page is not throwing 500 when the item has multiselect field for custom lookup' do
      response = run_sr_details_flow(ms_lookup_type: :custom_lookup)
      expect(response).not_to have_http_status(:internal_server_error),
        "Expected SR details page not to return 500, got #{response.status}"
    end
  end
end
