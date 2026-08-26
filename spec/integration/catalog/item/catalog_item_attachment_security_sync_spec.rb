# frozen_string_literal: true

# Same stack as spec/integration/catalog/item/catalog_item_v2_spec.rb (public + private catalog APIs).
require_relative '../../../integration_spec_helper'

# Integration coverage: service catalog attachment fields vs account global attachment whitelist
# (Config.whitelisted_attachment_extensions / Account#whitelisted_attachment_extensions?).
#
# - Private/admin APIs: PUT/POST /api/v2/service-catalog/items (see catalog_item_v2_spec.rb).
# - Public API: GET/POST /api/v2/service_catalog/items (underscore), place_request (see catalog_item_v2_spec.rb, requested_items_v2_spec.rb).
#   Public item JSON: service_item.custom_fields[] uses string keys and string field_type (e.g. 'custom_attachment'), not numeric type — same as catalog_item_v2_spec.rb assertions.
# - Agent SR UI fetches item via GET /api/_/catalog/service-items/:id (see catalog_item_service_request_formula_spec.rb, field_custom_validation_spec.rb).
#
# Related TCs: 61806091, 61806086, 61806076, 61806062, 61806061, 61805638–61805639, 61805636, 61805634–61805635.
RSpec.describe 'Service catalog attachment field and global security settings', type: :request do
  include ::Catalog::ItemHelper
  include AttachmentHelper

  # Align with catalog_item_v2_spec: fresh account context each example + avoid real CDN/asset work during blueprints.
  before(:each) do
    @account = make_account_current
    allow(AssetHelper).to receive(:cdn_url).and_return('https://cdn.example.test/asset.png')
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:agent_user) { create(:user_agent) }
  let(:workspace) { @account.workspaces.first }
  let(:category) { create_service_category(nil, account_id: @account.id) }
  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  # Agent portal catalog item fetch (SR create/edit) — see field_custom_validation_spec GET /api/_/catalog/service-items/:id
  let(:agent_catalog_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user)
    }
  end

  def clear_attachment_whitelist
    Config.clear_cache_for(:whitelisted_attachment_extensions)
    Config.destroy_whitelisted_attachment_extensions!
  end

  def set_attachment_whitelist(extensions)
    Config.clear_cache_for(:whitelisted_attachment_extensions)
    Config.whitelisted_attachment_extensions = {
      whitelisted_attachment_extensions: extensions,
      allow_empty_extension: false
    }
  end

  def base_item_payload(custom_fields)
    {
      name: Faker::Lorem.characters(number: 28),
      description: Faker::Lorem.paragraph,
      short_description: Faker::Lorem.sentence,
      category_id: category.id,
      visibility: visibility,
      custom_fields: custom_fields
    }
  end

  def attachment_custom_field(label:, allowed_file_types:, max: 5)
    {
      field_type: :custom_attachment,
      label: label,
      required: false,
      field_options: {
        visible_in_portal: true,
        displayed_to_requester: true,
        requester_can_edit: true,
        displayed_to_approver: false,
        max_attachment_limit: max,
        allowed_file_types: allowed_file_types
      }
    }
  end

  def parse_allowed_file_types(raw)
    return [] if raw.blank?
    return raw if raw.is_a?(Array)

    JSON.parse(raw)
  rescue JSON::ParserError
    []
  end

  # Finding attachment fields in parsed JSON:
  # - Public catalog API (v2) **responses** expose `field_type` as a string (e.g. "custom_attachment"); clients
  #   also send **only** `field_type` in request payloads — not numeric `type`.
  # - Private/agent catalog show (`custom_field_as_json_ember`) serializes legacy numeric `type` instead; there we
  #   match `Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]`.
  def attachment_legacy_type_id
    Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
  end

  def attachment_field_hash?(field_hash)
    return false unless field_hash.is_a?(Hash)

    # Public v2 shape (and request payloads): string field_type only
    ft = field_hash['field_type'] || field_hash[:field_type]
    return true if ft.to_s == 'custom_attachment'

    # Ember/private show shape: numeric type (not used in public API request bodies)
    t = field_hash['type'] || field_hash[:type]
    t.present? && t.to_i == attachment_legacy_type_id.to_i
  end

  def walk_custom_field_nodes(fields, &block)
    return enum_for(:walk_custom_field_nodes, fields) unless block

    nested_keys = %w[fields sections nested_fields]
    Array(fields).each do |node|
      next unless node.is_a?(Hash)

      yield node
      nested_keys.each do |key|
        nested = node[key] || node[key.to_sym]
        walk_custom_field_nodes(nested, &block)
      end
    end
  end

  def attachment_field_from_item_json(service_item_json)
    walk_custom_field_nodes(service_item_json.fetch('custom_fields', [])).find { |f| attachment_field_hash?(f) }
  end

  def fixture_upload(path, content_type = 'image/jpeg')
    Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files#{path}"), content_type)
  end

  def multipart_headers(user)
    {
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(user),
      'HTTP_COOKIE' => generate_cookie(user)
    }
  end

  def enable_sr_new_fields!
    make_account_current
    enable_feature(:formula_attachment_fields)
    enable_flag(:itsm_sr_new_fields)
    Account.current.enable_support_v2
  end

  def disable_sr_new_fields!
    make_account_current
    disable_feature(:formula_attachment_fields)
    clear_flag(:itsm_sr_new_fields)
    Account.current.disable_support_v2
  end

  around do |example|
    example.run
  ensure
    clear_attachment_whitelist
  end

  describe 'PUT /api/v2/service-catalog/items/:id (service item update API)' do
    before do
      make_account_current
      enable_feature(:formula_attachment_fields)
      enable_flag(:itsm_sr_new_fields)
      Account.current.enable_support_v2
    end

    after do
      make_account_current
      disable_feature(:formula_attachment_fields)
      clear_flag(:itsm_sr_new_fields)
      Account.current.disable_support_v2
    end

    it 'allows attachment field allowed_file_types that are within global security whitelist', testID: '61806091' do
      set_attachment_whitelist(%w[.pdf .jpg .png])
      item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
      at_field = item.flat_fields.find { |f| f.type_as_token == 'attachment' }

      update_payload = {
        name: item.name,
        description: item.description,
        short_description: item.short_description,
        category_id: item.category_id,
        visibility: item.visibility,
        custom_fields: [
          {
            id: at_field.id.to_s,
            field_type: at_field.field_type,
            name: at_field.name,
            label: at_field.label,
            required: false,
            field_options: {
              displayed_to_requester: true,
              requester_can_edit: true,
              displayed_to_approver: false,
              max_attachment_limit: 3,
              allowed_file_types: %w[.pdf .jpg]
            }
          }
        ]
      }

      put "/api/v2/service-catalog/items/#{item.display_id}",
          params: { service_item: update_payload, workspace_id: workspace.display_id },
          as: :json,
          headers: headers

      expect(response).to have_http_status(:success), -> { "status=#{response.status} body=#{response.body}" }
      body = JSON.parse(response.body).fetch('service_item')
      updated = attachment_field_from_item_json(body)
      expect(updated).to be_present
      allowed = parse_allowed_file_types(updated.dig('field_options', 'allowed_file_types'))
      expect(allowed).to match_array(%w[.pdf .jpg])
    end

    it 'returns error when saving attachment field with types not permitted by global security', testID: '61806086' do
      set_attachment_whitelist(%w[.jpg .pdf])
      item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)
      at_field = item.flat_fields.find { |f| f.type_as_token == 'attachment' }

      update_payload = {
        name: item.name,
        description: item.description,
        short_description: item.short_description,
        category_id: item.category_id,
        visibility: item.visibility,
        custom_fields: [
          {
            id: at_field.id.to_s,
            field_type: at_field.field_type,
            name: at_field.name,
            label: at_field.label,
            required: false,
            field_options: {
              displayed_to_requester: true,
              requester_can_edit: true,
              displayed_to_approver: false,
              max_attachment_limit: 3,
              allowed_file_types: %w[.exe .jpg]
            }
          }
        ]
      }

      put "/api/v2/service-catalog/items/#{item.display_id}",
          params: { service_item: update_payload, workspace_id: workspace.display_id },
          as: :json,
          headers: headers

      expect(response).not_to have_http_status(:success)
      err_body = response.body.to_s.downcase
      expect(err_body).to satisfy { |b| b.include?('exe') || b.include?('not permitted') || b.include?('invalid') }
    end
  end

  describe 'POST /api/v2/service-catalog/items + GET (create API and field_options display)' do
    before do
      make_account_current
      enable_feature(:formula_attachment_fields)
      enable_flag(:itsm_sr_new_fields)
      Account.current.enable_support_v2
    end

    after do
      make_account_current
      disable_feature(:formula_attachment_fields)
      clear_flag(:itsm_sr_new_fields)
      Account.current.disable_support_v2
    end

    it 'allows all file types on field when global whitelist is not configured', testID: '61806061' do
      clear_attachment_whitelist
      label = "attach_all_#{SecureRandom.hex(4)}"
      payload = base_item_payload([attachment_custom_field(label: label, allowed_file_types: [])])

      post '/api/v2/service-catalog/items',
           params: { service_item: payload, workspace_id: workspace.display_id },
           as: :json,
           headers: headers

      expect(response).to have_http_status(:success), -> { "status=#{response.status} body=#{response.body}" }
      created = JSON.parse(response.body).fetch('service_item')
      att = attachment_field_from_item_json(created)
      expect(att).to be_present
      allowed = parse_allowed_file_types(att.dig('field_options', 'allowed_file_types'))
      expect(allowed).to eq([])

      item_display_id = created['display_id'] || created['id']
      get "/api/v2/service_catalog/items/#{item_display_id}",
          params: { workspace_id: workspace.display_id },
          as: :json,
          headers: headers
      expect(response).to have_http_status(:success)
      shown = JSON.parse(response.body).fetch('service_item')
      att2 = attachment_field_from_item_json(shown)
      allowed2 = parse_allowed_file_types(att2.dig('field_options', 'allowed_file_types'))
      expect(allowed2).to eq([])
    end

    it 'persists selected allowed_file_types when global security allows all (no whitelist)', testID: '61806062' do
      clear_attachment_whitelist
      label = "attach_sel_#{SecureRandom.hex(4)}"
      payload = base_item_payload([attachment_custom_field(label: label, allowed_file_types: %w[.pdf .jpg])])

      post '/api/v2/service-catalog/items',
           params: { service_item: payload, workspace_id: workspace.display_id },
           as: :json,
           headers: headers

      expect(response).to have_http_status(:success), -> { "status=#{response.status} body=#{response.body}" }
      created = JSON.parse(response.body).fetch('service_item')
      att = attachment_field_from_item_json(created)
      allowed = parse_allowed_file_types(att.dig('field_options', 'allowed_file_types'))
      expect(allowed).to match_array(%w[.pdf .jpg])
    end

    it 'returns attachment field on GET when field allows all types and global uses selected whitelist', testID: '61806076' do
      set_attachment_whitelist(%w[.pdf .txt])
      label = "attach_sec_#{SecureRandom.hex(4)}"
      payload = base_item_payload([attachment_custom_field(label: label, allowed_file_types: [])])

      post '/api/v2/service-catalog/items',
           params: { service_item: payload, workspace_id: workspace.display_id },
           as: :json,
           headers: headers

      expect(response).to have_http_status(:success), -> { "status=#{response.status} body=#{response.body}" }
      created = JSON.parse(response.body).fetch('service_item')

      item_display_id = created['display_id'] || created['id']
      get "/api/v2/service_catalog/items/#{item_display_id}",
          params: { workspace_id: workspace.display_id },
          as: :json,
          headers: headers
      expect(response).to have_http_status(:success)
      shown = JSON.parse(response.body).fetch('service_item')
      att = attachment_field_from_item_json(shown)
      expect(att).to be_present
      allowed = parse_allowed_file_types(att.dig('field_options', 'allowed_file_types'))
      # Empty means "all" at field level; some APIs echo the global whitelist for display.
      expect(allowed.empty? || allowed.sort == %w[.pdf .txt].sort).to be(true)
    end
  end

  # Support portal / public API: same item shape as catalog_item_v2_spec GET /api/v2/service_catalog/items/:id
  describe 'GET /api/v2/service_catalog/items/:id — support portal catalog item (attachment field options)' do
    before do
      make_account_current
      enable_feature(:formula_attachment_fields)
      enable_flag(:itsm_sr_new_fields)
      Account.current.enable_support_v2
    end

    after do
      make_account_current
      disable_feature(:formula_attachment_fields)
      clear_flag(:itsm_sr_new_fields)
      Account.current.disable_support_v2
    end

    it 'exposes attachment allowed_file_types on public item show for SR flows', testID: '61806065' do
      clear_attachment_whitelist
      item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.txt .pdf).to_json)
      get "/api/v2/service_catalog/items/#{item.display_id}",
          params: { workspace_id: workspace.display_id },
          as: :json,
          headers: headers

      expect(response).to have_http_status(:success)
      body = JSON.parse(response.body).fetch('service_item')
      att = attachment_field_from_item_json(body)
      expect(att).to be_present
      allowed = parse_allowed_file_types(att.dig('field_options', 'allowed_file_types'))
      expect(allowed).to match_array(%w[.txt .pdf])
    end
  end

  # Agent portal fetches catalog item for SR via private API (different path than public v2).
  describe 'GET /api/_/catalog/service-items/:id — agent portal catalog item (attachment field options)' do
    before do
      make_account_current
      enable_feature(:formula_attachment_fields)
      enable_flag(:itsm_sr_new_fields)
      Account.current.enable_support_v2
    end

    after do
      make_account_current
      disable_feature(:formula_attachment_fields)
      clear_flag(:itsm_sr_new_fields)
      Account.current.disable_support_v2
    end

    it 'exposes attachment allowed_file_types on agent catalog item show for SR flows', testID: '61806064' do
      clear_attachment_whitelist
      item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.jpg).to_json)

      get "/api/_/catalog/service-items/#{item.display_id}", headers: agent_catalog_headers

      expect(response).to have_http_status(:ok)
      json = parsed_response
      expect(json['service_item']).to be_present
      body = json.fetch('service_item')
      att = attachment_field_from_item_json(body)
      expect(att).to be_present
      opts = att['field_options'] || att[:field_options] || {}
      allowed = parse_allowed_file_types(opts['allowed_file_types'] || opts[:allowed_file_types])
      expect(allowed).to match_array(%w[.jpg])
    end
  end

  describe 'POST /api/v2/service_catalog/items/:id/place_request (V2 SR creation)' do
    before { enable_sr_new_fields! }
    after { disable_sr_new_fields! }

    it 'honours field allowed_file_types when global whitelist is off (allow all at account level)', testID: '61805638' do
      clear_attachment_whitelist
      make_account_current
      item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.txt).to_json)
      field = item.flat_fields.find(&:attachment_field?)

      post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
           params: {
             email: agent_user.email,
             "custom_fields[#{field.api_name}][]" => fixture_upload('/attachment.txt', 'text/plain')
           },
           headers: multipart_headers(agent_user)

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json.dig('service_request', 'id')).to be_present

      post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
           params: {
             email: agent_user.email,
             "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
           },
           headers: multipart_headers(agent_user)

      expect(response).to have_http_status(:bad_request)
    end

    it 'honours global selected file types on V2 SR creation (upload + field subset)', testID: '61805636' do
      set_attachment_whitelist(%w[.jpg])
      make_account_current
      item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 2, allowed_file_types: %w(.jpg).to_json)
      field = item.flat_fields.find(&:attachment_field?)

      post "/api/v2/service_catalog/items/#{item.display_id}/place_request",
           params: {
             email: agent_user.email,
             "custom_fields[#{field.api_name}][]" => fixture_upload('/image33kb.jpg')
           },
           headers: multipart_headers(agent_user)

      expect(response).to have_http_status(:ok)
    end
  end

  describe 'PUT /api/v2/tickets/:id/requested_items/:id (V2 SR update)' do
    before { enable_sr_new_fields! }
    after { disable_sr_new_fields! }

    it 'honours field allowed_file_types on update when global whitelist is off', testID: '61805639' do
      clear_attachment_whitelist
      make_account_current
      item = create_service_item_with_attachment_field(category.id, max_attachment_limit: 3, allowed_file_types: %w(.txt).to_json)
      field = item.flat_fields.find(&:attachment_field?)
      service_request = create_service_request(requester_id: agent_user.id)
      requested_item = create_catalog_requested_item(service_request.id, item.id, 1)

      put "/api/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
          params: {
            "custom_fields[#{field.api_name}][]" => fixture_upload('/attachment.txt', 'text/plain')
          },
          headers: multipart_headers(agent_user)

      expect(response).to have_http_status(:ok)
    end
  end

  describe 'POST/PUT /api/_/ws/:workspace_id/service-catalog/shared-fields (shared fields API v2)' do
    before do
      make_account_current
      # SharedFieldsController#load_form uses workspace.service_catalog_reference_form; seeding only
      # creates it when :service_catalog is enabled (see Seeds::Helper::BaseScReferenceForms). Without
      # the form, the API returns head 404 with an empty body.
      enable_feature(:service_catalog)
      enable_feature(:rte_fields)
      enable_feature(:formula_attachment_fields)
      enable_flag(:itsm_sr_new_fields)
      Account.current.enable_support_v2
      workspace.reload
      if workspace.service_catalog_reference_form.blank?
        workspace.build_service_catalog_reference_form(
          name: "wrkspace_#{workspace.display_id}_service_catalog_reference_form",
          active: true
        ).save!
      end
    end

    after do
      make_account_current
      disable_feature(:rte_fields)
      disable_feature(:formula_attachment_fields)
      clear_flag(:itsm_sr_new_fields)
      Account.current.disable_support_v2
    end

    it 'rejects shared attachment field create when allowed_file_types are outside global whitelist', testID: '61805634' do
      set_attachment_whitelist(%w[.jpg .pdf])
      workspace_id = workspace.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      label = "shared_att_#{SecureRandom.hex(4)}"
      payload = {
        'shared_field' => {
          'field_type' => 'custom_attachment',
          'label' => label,
          'position' => 1,
          'field_options' => {
            'visible_in_portal' => true,
            'visible_in_agent_portal' => true,
            'displayed_to_requester' => true,
            'requester_can_edit' => true,
            'max_attachment_limit' => 4,
            'allowed_file_types' => %w[.exe]
          }
        }
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields",
           params: payload,
           as: :json,
           headers: headers

      expect(response).not_to have_http_status(:created)
      expect(response.body.to_s.downcase).to satisfy { |b| b.include?('exe') || b.include?('not permitted') || b.include?('invalid') }
    end

    it 'rejects shared attachment field update when allowed_file_types are outside global whitelist', testID: '61805635' do
      set_attachment_whitelist(%w[.jpg .pdf])
      workspace_id = workspace.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      label = "shared_att_ok_#{SecureRandom.hex(4)}"
      create_payload = {
        'shared_field' => {
          'field_type' => 'custom_attachment',
          'label' => label,
          'position' => 1,
          'field_options' => {
            'visible_in_portal' => true,
            'visible_in_agent_portal' => true,
            'displayed_to_requester' => true,
            'requester_can_edit' => true,
            'max_attachment_limit' => 4,
            'allowed_file_types' => %w[.jpg]
          }
        }
      }
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields",
           params: create_payload,
           as: :json,
           headers: headers
      expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
      field_id = JSON.parse(response.body).dig('shared_field', 'id')
      expect(field_id).to be_present

      put "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}",
          params: {
            shared_field: {
              field_options: {
                max_attachment_limit: 4,
                allowed_file_types: %w[.bat]
              }
            }
          },
          as: :json,
          headers: headers

      expect(response).not_to have_http_status(:ok)
      expect(response.body.to_s.downcase).to satisfy { |b| b.include?('bat') || b.include?('not permitted') || b.include?('invalid') }
    end
  end
end
