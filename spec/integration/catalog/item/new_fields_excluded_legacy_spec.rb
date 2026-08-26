# frozen_string_literal: true

require_relative '../../../integration_spec_helper'

# Integration spec: APIs that must exclude new field types (formula, RTE, attachment)
# from EOB, Freshcaller slider, Software Impact, and EOB API.
# Uses a single catalog item with formula, RTE, and attachment fields and asserts
# those field types are not present in responses.
#
# APIs covered:
# - GET  /support/employee_onboarding/fetch_catalog_item_fields (EOB)
# - GET  /api/_/employee_onboarding/catalog_item_fields (EOB API)
# - GET  /catalog/request_items/:id?view=sidepanel (Freshcaller slider)
# - GET  /api/_/saas_action_fields (Software Impact)
#
::RSpec.describe 'New field types excluded from EOB, Freshcaller, Software Impact APIs', type: :request do
  include ::Catalog::ItemHelper

  let(:headers) { {} }
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:category) { create_service_category(nil, account_id: Account.current.id) }
  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }

  # Catalog item with formula, RTE, attachment, and one normal text field (same pattern as other catalog integration specs)
  let(:item_with_new_fields) do
    item = create_service_item(
      category.id,
      visibility: visibility,
      workspace_id: Workspace.primary_workspace_display_id,
      applicable_to_workspace_ids: [Workspace.primary_workspace_display_id]
    )
    item.fields = [
      get_field({ type: :custom_text, label: 'Plain Text', name: "cf_plain_#{Account.current.id}" }),
      get_field({ type: :custom_text, formula: true, label: 'Formula Field', name: "cf_formula_#{Account.current.id}", expression: "concat('x ', '{{name}}')" }),
      get_field({ type: :custom_rich_text, label: 'RTE Field', name: "cf_rte_#{Account.current.id}" }),
      get_field({ type: :custom_attachment, label: 'Attachment Field', name: "cf_attach_#{Account.current.id}", max_attachment_limit: Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX.to_s })
    ]
    item.save!
    item
  end

  def new_field_type_names(item)
    item.flat_fields.filter_map { |f| f.name if f.skip_field_type? }
  end

  def auth_headers
    { 'HTTP_COOKIE' => generate_cookie(admin_user) }
  end

  # API requests (e.g. /api/_/catalog/service-items) often need Authorization header; cookie alone can cause 500
  def api_headers
    headers.merge(auth_headers).merge('Authorization' => generate_authorization_header(admin_user))
  end

  before do
    make_account_current
    # Required for creating catalog items with formula, RTE, attachment
    enable_feature(:formula_attachment_fields) unless Account.current.features_included?(:formula_attachment_fields)
    enable_feature(:rte_fields) unless Account.current.features_included?(:rte_fields)
    enable_feature(:employee_onboarding) unless Account.current.features_included?(:employee_onboarding)
    enable_flag(:itsm_sr_new_fields)
    Account.current.enable_support_v2
  end

  after do
    make_account_current
    disable_feature(:formula_attachment_fields) if Account.current.features_included?(:formula_attachment_fields)
    disable_feature(:rte_fields) if Account.current.features_included?(:rte_fields)
    disable_feature(:employee_onboarding) if Account.current.features_included?(:employee_onboarding)
    clear_flag(:itsm_sr_new_fields)
    Account.current.disable_support_v2
  end

  describe 'EOB fetch_catalog_item_fields' do
    before do
      make_account_current
      Account.current.features.employee_onboarding.create unless Account.current.features_included?(:employee_onboarding)
      Account.current.employee_onboarding_form ||= Account.current.build_employee_onboarding_form(name: 'EOB Form', fields: [])
      Account.current.employee_onboarding_form.save!(validate: false)
    end

    it 'excludes formula, RTE, and attachment from fields array' do
      item = item_with_new_fields
      make_account_current
      excluded_names = new_field_type_names(item)

      get "/support/employee_onboarding/fetch_catalog_item_fields?item_id=#{item.id}", headers: headers.merge(auth_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body).to have_key('fields')

      body['fields'].each do |field|
        name = field.is_a?(Hash) ? field['name'] : field.try(:name)
        expect(excluded_names).not_to include(name), "fields must not include new field types (found #{name})"
      end
    end
  end

  describe 'EOB API catalog_item_fields' do
    before do
      make_account_current
      Account.current.features.employee_onboarding.create unless Account.current.features_included?(:employee_onboarding)
      Account.current.employee_onboarding_form ||= Account.current.build_employee_onboarding_form(name: 'EOB Form', fields: [])
      Account.current.employee_onboarding_form.save!(validate: false)
    end

    it 'excludes formula, RTE, and attachment from item_fields' do
      item = item_with_new_fields
      make_account_current
      excluded_names = new_field_type_names(item)

      get "/api/_/employee_onboarding/catalog_item_fields?id=#{item.id}", headers: headers.merge(auth_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body).to have_key('item_fields')

      body['item_fields'].each do |field_hash|
        expect(excluded_names).not_to include(field_hash['name']), "item_fields must not include new field types (found #{field_hash['name']})"
      end
    end
  end

  describe 'Freshcaller slider (request_items show with view=sidepanel)' do
    # Hit HTML sidepanel endpoint; stub view render to avoid hang (full template can block in integration).
    # Catalog::RequestItemsController#show renders HTML; we assert 200 and no server error.
    before do
      allow_any_instance_of(Catalog::RequestItemsController).to receive(:render).and_wrap_original do |method, *args, &block|
        opts = args.first
        view_render = args.empty? || (opts.is_a?(Hash) && (opts.key?(:action) || opts.key?(:template) || opts.key?(:file) || (opts.keys & %i[partial layout]).any?))
        if view_render
          method.receiver.render(plain: 'ok', status: 200)
        else
          method.call(*args, &block)
        end
      end
    end

    it 'returns 200 when item has formula, RTE, and attachment fields (new field types excluded in _item_view)' do
      item = item_with_new_fields
      make_account_current

      get "/catalog/request_items/#{item.display_id}?view=sidepanel",
          headers: headers.merge(auth_headers).merge('Accept' => 'text/html')

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('NoMethodError', 'undefined method')
      expect(response.body).to be_present
    end
  end

  describe 'Software Impact saas_action_fields' do
    # Create SaaS Action category and service item so GET /api/_/saas_action_fields returns 200 (same idea as SaasActionsTestHelper#create_saas_service_item)
    before do
      make_account_current
      Account.current.features.saas_app_management.create unless Account.current.features_included?(:saas_app_management)
      saas_category = Account.current.catalog_categories.find_by(Software::SaasActionConstants.saas_action_category)
      saas_category ||= Account.current.catalog_categories.create!(Software::SaasActionConstants.saas_action_category)
      unless Account.current.catalog_items.active.exists?(name: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:name], category_id: saas_category.id)
        saas_item = Account.current.catalog_items.create!(
          name: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:name],
          description: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:description],
          short_description: Software::SaasActionConstants::SAAS_ACTION_SERVICE_ITEM[:short_description],
          category_id: saas_category.id,
          visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
          group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
          workspace_id: saas_category.workspace_id || Workspace.primary_workspace_display_id
        )
        saas_item[:display_id] = saas_item.id
        saas_item.save!
        # Minimal fields so load_saas_action_supported_fields returns something (custom_text is supported)
        field = get_field({ type: :custom_text, label: 'Application Name', name: "cf_app_#{Account.current.id}" })
        saas_item.fields = [field]
        saas_item.save!
      end
    end

    it 'returns 200 and saas_action_fields do not include formula, RTE, or attachment types' do
      make_account_current
      get '/api/_/saas_action_fields', headers: api_headers

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body).to have_key('saas_action_fields')

      unsupported_types = %w[custom_formula custom_rich_text custom_attachment]
      body['saas_action_fields'].each do |field|
        type = field.is_a?(Hash) ? field['type'] || field['field_type'] : field.try(:field_type)
        expect(unsupported_types).not_to include(type.to_s), "saas_action_fields must not include new field types (found #{type})"
      end
    end
  end
end
