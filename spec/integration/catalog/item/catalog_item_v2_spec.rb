# frozen_string_literal: true
require_relative '../../../integration_spec_helper'

::RSpec.describe 'API Service Catalog V2', type: :request do
  include ::Catalog::ItemHelper

  before(:each) do
    @account = make_account_current
  end

  # Test data setup
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') } # Admin user with full access
  let(:agent_user) { create(:user_agent) }
  let(:workspace) { @account.workspaces.first }
  let(:private_api_headers) { {} }

  # HTTP headers for API requests
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }

  let(:category) { create_service_category(nil, account_id: @account.id) }
  let(:create_service_catalog) { create_service_item_payload }
  let(:create_rte_field) { create_rte_field_payload }
  let(:create_attachment_field) { create_attachment_field_payload }
  let!(:existing_item) { create_service_item(category.id) }

  def create_service_item_payload(custom_fields = [])
    {
      name: ::Faker::Lorem.characters(number: 30),
      description: ::Faker::Lorem.paragraph(sentence_count: 3),
      short_description: ::Faker::Lorem.sentence(word_count: 3),
      category_id: category.id,
      visibility: visibility,
      custom_fields: [custom_fields]
    }
  end

  def create_rte_field_payload(options = {})
    field_options = {
      visible_in_portal: options[:visible_in_portal] || true,
      displayed_to_requester: options[:displayed_to_requester] || true,
      displayed_to_approver: options[:displayed_to_approver] || true,
      requester_can_edit: options[:requester_can_edit] || true,
    }
    field_options[:prepopulation_value] = options[:prepopulation_value] if options[:prepopulation_value]
    {
      field_type: :custom_rich_text,
      label: options[:label] || Faker::Lorem.word,
      field_options: field_options,
      placeholder: options[:placeholder] || '',
      required: options[:required] || false
    }
  end

  def create_attachment_field_payload(options = {})
    field_options = {
      visible_in_portal: options[:visible_in_portal] || false,
      displayed_to_requester: options[:displayed_to_requester] || true,
      requester_can_edit: options[:requester_can_edit] || true,
      displayed_to_approver: options[:displayed_to_approver] || false,
      max_attachment_limit: options[:max_attachment_limit] || 3,
    }

    field_options[:allowed_file_types] = options[:allowed_file_types] || []
    {
      field_type: :custom_attachment,
      label: options[:label] || Faker::Lorem.word,
      field_options: field_options,
      required: options[:required] || false
    }
  end

  def create_formula_field_payload(options = {})
    field_options = {
      visible_in_portal: options[:visible_in_portal] || false,
      displayed_to_requester: options[:displayed_to_requester] || true,
      displayed_to_approver: options[:displayed_to_approver] || true,
      formula: true,
      expr: options[:expression]
    }
    field_options[:date_only] = options[:date_only] if options.key?(:date_only)
    {
      field_type: options[:field_type] || :custom_text,
      label: options[:label] || Faker::Lorem.word,
      field_options: field_options,
      required: options[:required] || false
    }
  end

  describe 'GET /service-catalog/items' do
    before do
      enable_feature(:rte_fields)
      enable_feature(:formula_attachment_fields)
      enable_flag(:itsm_sr_new_fields)
      Account.current.enable_support_v2
    end

    after do
      make_account_current
      disable_feature(:rte_fields)
      disable_feature(:formula_attachment_fields)
      clear_flag(:itsm_sr_new_fields)
      Account.current.disable_support_v2
    end

    context 'when the service item exists' do
      it 'should return the service item with rte field' do
        item_with_rte = create_service_item_with_rte_field(existing_item.category_id)
        get "/api/v2/service_catalog/items/#{item_with_rte.display_id}", params: { workspace_id: workspace.display_id }, headers: headers
        expect(response).to have_http_status(:success)
        rte_field = item_with_rte.flat_fields.find { |field| field.type_as_token == 'rich_text' }
        expect(rte_field).to be_present
      end

      it 'should return the service item with attachment field', testID: '61795501' do
        item_with_at = create_service_item_with_attachment_field(existing_item.category_id)
        get "/api/v2/service_catalog/items/#{item_with_at.display_id}", params: { workspace_id: workspace.display_id }, headers: headers
        expect(response).to have_http_status(:success)
        at_field = item_with_at.flat_fields.find { |field| field.type_as_token == 'attachment' }
        expect(at_field).to be_present
      end

      it 'should return the service item with formula field', testID: '61779844' do
        item_with_formula = create_service_item_with_formula_field(existing_item.category_id)
        get "/api/v2/service_catalog/items/#{item_with_formula.display_id}", params: { workspace_id: workspace.display_id }, headers: headers
        expect(response).to have_http_status(:success)
        formula_field = item_with_formula.flat_fields.find { |field| field.type_as_token == 'text' && field.field_options['formula'] == 'true' }
        expect(formula_field).to be_present
      end

      it 'should delete the rte field', testID: '61795554' do
        item_with_rte = create_service_item_with_rte_field(existing_item.category_id)
        rte_field = item_with_rte.flat_fields.find { |field| field.type_as_token == 'rich_text' }
        field_id = rte_field.id.to_s
        payload = {
          name: item_with_rte.name,
          description: item_with_rte.description,
          short_description: item_with_rte.short_description,
          category_id: item_with_rte.category_id,
          visibility: item_with_rte.visibility,
          custom_fields: [
            {
              id: field_id,
              deleted: true,
              field_type: rte_field.field_type,
              field_options: {
                visible_in_portal: rte_field.field_options['visible_in_portal'],
                displayed_to_requester: rte_field.field_options['displayed_to_requester'],
                requester_can_edit: rte_field.field_options['requester_can_edit'],
                displayed_to_approver: rte_field.field_options['displayed_to_approver']
              }
            }
          ]
        }
        put "/api/v2/service-catalog/items/#{item_with_rte.display_id}", params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        item_with_rte.reload

        get "/api/v2/service_catalog/items/#{item_with_rte.display_id}", params: { workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        updated = JSON.parse(response.body).fetch('service_item')
        rte_field_after_update = updated.fetch('custom_fields').find { |field|  field['id'] == field_id }
        expect(rte_field_after_update).not_to be_present
      end

      it 'should delete the attachment field', testID: '61795500' do
        item_with_at = create_service_item_with_attachment_field(existing_item.category_id)
        at_field = item_with_at.flat_fields.find { |field| field.type_as_token == 'attachment' }
        field_id = at_field.id.to_s
        payload = {
          name: item_with_at.name,
          description: item_with_at.description,
          short_description: item_with_at.short_description,
          category_id: item_with_at.category_id,
          visibility: item_with_at.visibility,
          custom_fields: [
            {
              id: field_id,
              field_type: at_field.field_type,
              deleted: true,
              field_options: {
                visible_in_portal: at_field.field_options['visible_in_portal'],
                displayed_to_requester: at_field.field_options['displayed_to_requester'],
                requester_can_edit: at_field.field_options['requester_can_edit'],
                displayed_to_approver: at_field.field_options['displayed_to_approver'],
                max_attachment_limit: at_field.field_options['max_attachment_limit'],
                allowed_file_types: []
              }
            }
          ]
        }
        put "/api/v2/service-catalog/items/#{item_with_at.display_id}", params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        item_with_at.reload

        get "/api/v2/service_catalog/items/#{item_with_at.display_id}", params: { workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        updated = JSON.parse(response.body).fetch('service_item')
        at_field_after_update = updated.fetch('custom_fields').find { |field|  field['id'] == field_id }
        expect(at_field_after_update).not_to be_present
      end

      it 'should delete the formula field', testID: '61798986' do
        item_with_formula = create_service_item_with_formula_field(existing_item.category_id)
        formula_field = item_with_formula.flat_fields.find { |field| field.type_as_token == 'text' && field.field_options['formula'] == 'true' }
        field_id = formula_field.id.to_s
        payload = {
          name: item_with_formula.name,
          description: item_with_formula.description,
          short_description: item_with_formula.short_description,
          category_id: item_with_formula.category_id,
          visibility: item_with_formula.visibility,
          custom_fields: [
            {
              id: field_id,
              field_type: formula_field.field_type,
              deleted: true,
              field_options: {
                visible_in_portal: formula_field.field_options['visible_in_portal'],
                displayed_to_requester: formula_field.field_options['displayed_to_requester'],
                requester_can_edit: formula_field.field_options['requester_can_edit'],
                displayed_to_approver: formula_field.field_options['displayed_to_approver']
              }
            }
          ]
        }
        put "/api/v2/service-catalog/items/#{item_with_formula.display_id}", params:
          { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        item_with_formula.reload

        get "/api/v2/service_catalog/items/#{item_with_formula.display_id}",
            params: { workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        updated = JSON.parse(response.body).fetch('service_item')
        formula_field_after_update = updated.fetch('custom_fields').find { |field|  field['id'] == field_id }
        expect(formula_field_after_update).not_to be_present
      end
    end

    context 'Validate central payload' do
      it 'model changes should have newly created fields', testID: %w[61774235 61795518] do
        item = create_service_item(category.id)
        rte_label = "RTE-#{Faker::Lorem.sentence(word_count: 3)}"
        at_label =  "AT-#{Faker::Lorem.sentence(word_count: 3)}"
        fields = [
          get_field( { type: :custom_rich_text, label: rte_label, required: true, visible_in_portal: true } ),
          get_field( { type: :custom_attachment, label: at_label, required: true, visible_in_portal: true } ),
        ]
        item.fields = fields
        item_model_changes = item.collect_model_changes_v2
        expect(item_model_changes.dig('custom_fields', 'created', 0, :label)).to be_eql([fields[0][:label]])
        expect(item_model_changes.dig('custom_fields', 'created', 1, :label)).to be_eql([fields[1][:label]])
      end
    end
  end

  describe 'POST /service-catalog/items' do
    context 'RTE field validation' do
      it 'should fail to create Service Item with rich text field when rte_fields feature is disabled', testID: '61795551' do
        disable_feature(:rte_fields)
        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          { custom_fields: [ create_rte_field_payload(label: field_label) ] }
        )

        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(::I18n.t('catalog.category.item.api_invalid_field_type', field_name: field_label))
      end

      it 'should fail to create Service Item with rich text field when support it is disabled', testID: '61795552' do
        enable_feature(:rte_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2

        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_rte_field_payload(label: field_label) ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(::I18n.t('catalog.category.item.api_invalid_field_type', field_name: field_label))
      end

      it 'should fail to create Service Item with rich text field when itsm_sr_new_fields is disabled', testID:'61795553' do
        enable_feature(:rte_fields)
        Account.current.enable_support_v2
        allow_any_instance_of(::Account).to receive(:itsm_sr_new_fields?).and_return(false)

        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_rte_field_payload(label: field_label) ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(::I18n.t('catalog.category.item.api_invalid_field_type', field_name: field_label))
      end
    end

    context 'when RTE feature is enabled ' do

      before do
        enable_feature(:rte_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
      end

      after do
        make_account_current
        disable_feature(:rte_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'Verify create Service Item with RTE field with placeholder and prepopulation_value', testID: %w[61774219 61795548 61795547] do
        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_rte_field_payload(label: field_label,
                                                    placeholder: 'RTE placeholder',
                                                    prepopulation_value: '{{requester.email}}') ]
        )

        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        created = JSON.parse(response.body).fetch('service_item')
        rte_field = created.fetch('custom_fields').find { |f| f['field_type'] == 'custom_rich_text' && f['label'] == field_label }

        expect(rte_field).to be_present
        expect(rte_field.dig('field_options', 'placeholder')).to eq('RTE placeholder')
        expect(rte_field.dig('field_options', 'prepopulation_value')).to eq('{{requester.email}}')
      end

      it 'Verify create Service Item with invalid RTE field' do
        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_rte_field_payload(label: field_label, prepopulation_value: '{{invalid.placeholder}}') ]
        )

        post '/api/v2/service-catalog/items',  params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response.dig('errors', 0, 'message')).to eq('Invalid pre population value provided')
      end

      it 'Verify create Service item creation with maximum allowed rich text fields', testID: '61795555' do
        labels = Array.new(5) { |i| "RTE #{i + 1}" }
        payload = create_service_catalog.deep_merge(
          custom_fields: labels.map do |label|
            create_rte_field_payload(label: label)
          end
        )

        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)

        created_item = JSON.parse(response.body).fetch('service_item')
        rte_fields = created_item.fetch('custom_fields').select { |f| f['field_type'] == 'custom_rich_text' }
        expect(rte_fields.map { |f| f['label'] }).to match_array(labels)
        expect(rte_fields.size).to eq(5)
      end

      it 'Verify create Service item creation exceeding maximum allowed rich text fields', testID: '61774245' do
        labels = Array.new(6) { |i| "RTE #{i + 1}" }
        payload = create_service_catalog.deep_merge(
          custom_fields: labels.map do |label|
            create_rte_field_payload(label: label)
          end
        )

        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['message']).to include('Fields limit reached')
      end

      it 'Verify create Service item with empty label', testID: '61774246' do
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_rte_field_payload(label: '') ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
      end

      it 'Verify RTE field creation with non english character in label', testID: '61774247' do
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_rte_field_payload(label: '非英文字符'),
            create_rte_field_payload(label: '标签中文'),
            create_rte_field_payload(label: 'العربية تسمية'),
            create_rte_field_payload(label: 'ラベル日本語'),
            create_rte_field_payload(label: '한국어 라벨')
          ]
        )

        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        created_item = JSON.parse(response.body).fetch('service_item')
        rte_fields = created_item.fetch('custom_fields').select { |f| f['field_type'] == 'custom_rich_text' }

        expect(response).to have_http_status(:success)
        expect(rte_fields.size).to eq(5)
      end

      it 'Verify RTE field creation with special character in label', testID: '61774248' do
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_rte_field_payload(label: "#{::Faker::Lorem.characters(number: 10)}" + 'Field!@#$%^&*()_+-=[]{}|;:",./<>?`~"{}}') ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
      end

      it 'Verify create Service Item with RTE having required, display_to_requester, requester_can_edit, display_to_approver', testID: '61774264' do
        label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_rte_field_payload(
              label: label,
              visible_in_portal: true,
              displayed_to_requester: true,
              requester_can_edit: true
            ).tap { |f| f[:required] = true; f[:field_options][:displayed_to_approver] = true }
          ]
        )

        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)

        created = JSON.parse(response.body).fetch('service_item')
        at = created.fetch('custom_fields').find { |f| f['field_type'] == 'custom_rich_text' && f['label'] == label }
        expect(at).to be_present
        expect(at['required']).to eq(true)
        expect(at.dig('field_options', 'displayed_to_requester')).to eq('true')
        expect(at.dig('field_options', 'requester_can_edit')).to eq('true')
        expect(at.dig('field_options', 'displayed_to_approver')).to eq('true')
      end

      it 'Verify create service item with custom and shared rte fields', testID: '61795554' do
        unique = SecureRandom.hex(8)
        shared_field_label = "Shared-RTE-#{unique}"
        custom_field_label = "Custom-RTE-#{unique}"
        rte_shared_field = create_rte_field_payload(label: shared_field_label, prepopulation_value: '{{requester.email}}')
        shared_field_header = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))

        post "/api/_/ws/#{workspace.display_id}/service-catalog/shared-fields", params: rte_shared_field, as: :json, headers: shared_field_header
        expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
        created = JSON.parse(response.body)
        shared_field_id = created.dig('shared_field', 'id')

        form_id = workspace.service_catalog_reference_form.service_form_id

        rte_custom_field = create_rte_field_payload(label: custom_field_label, prepopulation_value: '{{requester.first_name}}')
        rte_derived_field = create_rte_field_payload(prepopulation_value: '{{requester.email}}', position: 2)
        rte_derived_field.delete(:label) # Delete the label to ensure it is derived
        rte_derived_field[:derived] = true
        rte_derived_field[:reference] = {
          field_id: shared_field_id,
          form_id: form_id,
        }

        payload = {
          name: ::Faker::Lorem.characters(number: 30),
          description: ::Faker::Lorem.paragraph(sentence_count: 3),
          short_description: ::Faker::Lorem.sentence(word_count: 3),
          category_id: category.id,
          visibility: visibility,
          custom_fields: [
            rte_custom_field,
            rte_derived_field
          ]
        }

        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)

        created = JSON.parse(response.body).fetch('service_item')
        rte_fields = created.fetch('custom_fields').select { |f| f['field_type'] == 'custom_rich_text' }

        expect(rte_fields).to be_present
        expect(rte_fields.first['label']).to eq(custom_field_label)
        expect(rte_fields.second['label']).to eq(shared_field_label)
        expect(rte_fields.second['reference']).to be_present
      end

      it 'Verify XSS attack prevention during service item creation', testID: %w[61795549 61774221] do
        xss_label = '<script>alert(0)</script>'
        xss_expression = '<script>alert(1)</script>'
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_rte_field_payload(label: xss_label, placeholder: xss_expression) ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)

        created = JSON.parse(response.body).fetch('service_item')
        rte_field = created.fetch('custom_fields').select { |f| f['field_type'] == 'custom_rich_text' }
        expect(rte_field).to be_present
        expect(rte_field.first['label']).to eq('alert(0)')
        expect(rte_field.first['field_options']['placeholder']).to eq('alert(1)')
      end
    end

    context 'Attachment field validation' do
      it 'should fail to create Service Item with attachment field when formula_attachment_fields feature is disabled', testID: '61795543' do
        disable_feature(:formula_attachment_fields)

        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_attachment_field_payload(label: field_label) ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(::I18n.t('catalog.category.item.api_invalid_field_type', field_name: field_label))
      end

      it 'should fail to create Service Item with attachment field when support v2 is disabled', testID: '61795544' do
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2

        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_attachment_field_payload(label: field_label) ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(::I18n.t('catalog.category.item.api_invalid_field_type', field_name: field_label))
      end

      it 'should fail to create Service Item with attachment field when itsm_sr_new_fields is disabled', testID: '61795545' do
        enable_feature(:formula_attachment_fields)
        Account.current.enable_support_v2
        allow_any_instance_of(::Account).to receive(:itsm_sr_new_fields?).and_return(false)

        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_attachment_field_payload(label: field_label) ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(::I18n.t('catalog.category.item.api_invalid_field_type', field_name: field_label))
      end
    end

    context 'when formula_attachment_fields feature is enabled' do
      let(:real_item) do
        create_service_item(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
      end

      before do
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

      it 'Verify successful creation of attachment field', testID: %w[61795495 61795496 61795498] do
        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_attachment_field_payload(label: field_label, max_attachment_limit: 10, allowed_file_types: [' PDF ']) ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        created = JSON.parse(response.body).fetch('service_item')
        attachment_field = created.fetch('custom_fields').find { |f| f['field_type'] == 'custom_attachment' && f['label'] == field_label }
        expect(attachment_field).to be_present
        expect(attachment_field.dig('field_options', 'max_attachment_limit').to_i).to eq(10)
        allowed = attachment_field.dig('field_options', 'allowed_file_types')
        allowed = JSON.parse(allowed) if allowed.is_a?(String)
        expect(allowed).to eq(%w[.pdf])
      end

      it 'Verify attachment field created with duplicated file types', testID: '61795497' do
        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_attachment_field_payload(label: field_label, max_attachment_limit: 3, allowed_file_types: [' PDF ', '.pdf']) ]
        )

        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        created = JSON.parse(response.body).fetch('service_item')

        attachment_field = created.fetch('custom_fields').find { |f| f['field_type'] == 'custom_attachment' && f['label'] == field_label }
        expect(attachment_field).to be_present
        allowed = attachment_field.dig('field_options', 'allowed_file_types')
        allowed = JSON.parse(allowed) if allowed.is_a?(String)
        expect(allowed).to eq(%w[.pdf])
      end

      it 'Verify create Service Item with the attachment field exceeding attachment limit', testID: '61795499' do
        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_attachment_field_payload(label: field_label, max_attachment_limit: 11, allowed_file_types: ['.pdf']) ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(I18n.t('catalog.category.item.invalid_max_attachment_limit_service_item', field_name: field_label))
      end

      it 'Verify create Service Item with attachment field invalid attachment limit (zero)', testID: '61795499' do
        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_attachment_field_payload(label: field_label, max_attachment_limit: 0, allowed_file_types: ['.pdf']) ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(I18n.t('catalog.category.item.invalid_max_attachment_limit_service_item', field_name: field_label))
      end

      it 'Verify create Service Item with attachment field invalid attachment limit (negative)', testID: '61795499' do
        field_label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_attachment_field_payload(label: field_label, max_attachment_limit: -1, allowed_file_types: ['.pdf']) ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(I18n.t('catalog.category.item.invalid_max_attachment_limit_service_item', field_name: field_label))
      end

      it 'Verify attachment field creation with empty label', testID: '61795502' do
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_attachment_field_payload(label: '') ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
      end

      it 'Verify attachment field creation with non english character in label', testID: '61795503' do
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_attachment_field_payload(label: '非英文字符') ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers

        created_item = JSON.parse(response.body).fetch('service_item')
        attachment_field = created_item.fetch('custom_fields').select { |f| f['field_type'] == 'custom_attachment' }
        expect(response).to have_http_status(:success)
        expect(attachment_field).to be_present
      end

      it 'Verify attachment field creation with special character in label', testID: '61795504' do
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_attachment_field_payload(label: "#{::Faker::Lorem.characters(number: 10)}" + 'Field!@#$%^&*()_+-=[]{}|;:",./<>?`~"{}}') ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
      end

      it 'Verify create attachment with required, display_to_requester, requester_can_edit, display_to_approver', testID: %w[61795505 61795506 61795507 61795508] do
        label = Faker::Lorem.word
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_attachment_field_payload(
              label: label,
              visible_in_portal: true,
              displayed_to_requester: true,
              requester_can_edit: true
            ).tap { |f| f[:required] = true; f[:field_options][:displayed_to_approver] = true }
          ]
        )

        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)

        created = JSON.parse(response.body).fetch('service_item')
        at = created.fetch('custom_fields').find { |f| f['field_type'] == 'custom_attachment' && f['label'] == label }
        expect(at).to be_present
        expect(at['required']).to eq(true)
        expect(at.dig('field_options', 'displayed_to_requester')).to eq('true')
        expect(at.dig('field_options', 'requester_can_edit')).to eq('true')
        expect(at.dig('field_options', 'displayed_to_approver')).to eq('true')
      end

      it 'Verify create Service item creation with maximum allowed attachment fields' do
        labels = Array.new(10) { |i| "Attachment #{i + 1}" }
        payload = create_service_catalog.deep_merge(
          custom_fields: labels.map do |label|
            create_attachment_field_payload(label: label, max_attachment_limit: 3)
          end
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)

        created_item = JSON.parse(response.body).fetch('service_item')
        attachment_fields = created_item.fetch('custom_fields').select { |f| f['field_type'] == 'custom_attachment' }
        expect(attachment_fields.map { |f| f['label'] }).to match_array(labels)
        expect(attachment_fields.size).to eq(10)
      end

      it 'Verify create Service item creation exceeding maximum allowed attachment fields', testID: '61795520' do
        labels = Array.new(11) { |i| "AT #{i + 1}" }
        payload = create_service_catalog.deep_merge(
          custom_fields: labels.map do |label|
            create_attachment_field_payload(label: label, max_attachment_limit: 3)
          end
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        parsed = JSON.parse(response.body)
        expect(parsed['message']).to include('Fields limit reached')
      end

      it 'Verify XSS attack prevention during service item creation', testID: '61795541' do
        xss_label = '<script>alert(0)</script>'
        payload = create_service_catalog.deep_merge(
          custom_fields: [
            create_attachment_field_payload(label: xss_label, max_attachment_limit: 3, allowed_file_types: ['.pdf'])
          ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)

        created = JSON.parse(response.body).fetch('service_item')
        attachment_field = created.fetch('custom_fields').select { |f| f['field_type'] == 'custom_attachment' }
        expect(attachment_field).to be_present
        expect(attachment_field.first['label']).to eq('alert(0)')
      end

      it 'Verify create service item with custom and shared fields', testID: '61795546' do
        unique = SecureRandom.hex(8)
        shared_field_label = "Shared-AT-#{unique}"
        custom_field_label = "Custom-AT-#{unique}"
        shared_field = create_attachment_field_payload(label: shared_field_label, max_attachment_limit: 3, allowed_file_types: ['.pdf'])

        post "/api/_/ws/#{workspace.id}/service-catalog/shared-fields", params: shared_field, as: :json, headers: headers
        expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }
        created = JSON.parse(response.body)
        shared_field_id = created.dig('shared_field', 'id')

        form_id = workspace.service_catalog_reference_form.service_form_id

        at_custom_field = create_attachment_field_payload(label:custom_field_label , max_attachment_limit: 3, allowed_file_types: ['.pdf'])
        at_derived_field = create_attachment_field_payload(label: shared_field_label, max_attachment_limit: 1, allowed_file_types: ['.pps'], position: 2)
        at_derived_field.delete(:label)
        at_derived_field[:derived] = true
        at_derived_field[:reference] = {
          field_id: shared_field_id,
          form_id: form_id,
        }

        payload = {
          name: ::Faker::Lorem.characters(number: 30),
          description: ::Faker::Lorem.paragraph(sentence_count: 3),
          short_description: ::Faker::Lorem.sentence(word_count: 3),
          category_id: category.id,
          visibility: visibility,
          custom_fields: [
            at_custom_field,
            at_derived_field
          ]
        }

        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)

        created = JSON.parse(response.body).fetch('service_item')
        attachment_fields = created.fetch('custom_fields').select { |f| f['field_type'] == 'custom_attachment' }

        expect(attachment_fields).to be_present
        expect(attachment_fields.first['label']).to eq(custom_field_label)
        expect(attachment_fields.second['label']).to eq(shared_field_label)
        expect(attachment_fields.second['reference']).to be_present
      end

      it 'forbids update for user without add Service Item permissions' do
        headers.delete('Authorization')
        headers['Authorization'] = generate_authorization_header(agent_user)
        payload = create_service_catalog.deep_merge(
          custom_fields: [ create_attachment_field ]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:forbidden)
      end

      # Formula field Tests
      it 'Verify if formula text field cannot be created in a service item' do
        label = ::Faker::Lorem.word
        formula_field = create_formula_field_payload(label: label, field_type: :custom_text, expression: "concat('Hello ', {{name}})")
        payload = create_service_catalog.deep_merge(
          custom_fields: [formula_field]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        error_message = parsed_response['message'] || parsed_response['errors']&.first&.dig('message')
        expect(error_message).to include('cannot be created via public API.')
      end

      it 'Verify if formula decimal field cannot be created in a service item', testID: '61798979' do
        label = ::Faker::Lorem.word
        formula_field = create_formula_field_payload(label: label, field_type: :custom_decimal, expression: '123.45')
        payload = create_service_catalog.deep_merge(
          custom_fields: [formula_field]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        error_message = parsed_response['message'] || parsed_response['errors']&.first&.dig('message')
        expect(error_message).to include('cannot be created via public API.')
      end

      it 'Verify if formula boolean field cannot be created in a service item', testID: '61798980' do
        label = ::Faker::Lorem.word
        formula_field = create_formula_field_payload(label: label, field_type: :custom_checkbox, expression: 'true')
        payload = create_service_catalog.deep_merge(
          custom_fields: [formula_field]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        error_message = parsed_response['message'] || parsed_response['errors']&.first&.dig('message')
        expect(error_message).to include('cannot be created via public API.')
      end

      it 'Verify if formula date field cannot be created in a service item', testID: '61798981' do
        label = ::Faker::Lorem.word
        formula_field = create_formula_field_payload(label: label, field_type: :custom_date_time, expression: "'2024-09-10'")
        payload = create_service_catalog.deep_merge(
          custom_fields: [formula_field]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        error_message = parsed_response['message'] || parsed_response['errors']&.first&.dig('message')
        expect(error_message).to include('cannot be created via public API.')
      end

      it 'Verify if formula date_time field cannot be created in a service item', testID: '61798982' do
        label = ::Faker::Lorem.word
        formula_field = create_formula_field_payload(label: label, field_type: :custom_date_time, expression: "'2024-09-10'")
        payload = create_service_catalog.deep_merge(
          custom_fields: [formula_field]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        error_message = parsed_response['message'] || parsed_response['errors']&.first&.dig('message')
        expect(error_message).to include('cannot be created via public API.')
      end

      it 'Verify if formula number field cannot be created in a service item', testID: '61798983' do
        label = ::Faker::Lorem.word
        formula_field = create_formula_field_payload(label: label, field_type: :custom_big_number, expression: '12')
        payload = create_service_catalog.deep_merge(
          custom_fields: [formula_field]
        )
        post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        error_message = parsed_response['message'] || parsed_response['errors']&.first&.dig('message')
        expect(error_message).to include('cannot be created via public API.')
      end

      it 'Verify archived formula fields are NOT retrieved in the service item', testID: '61779845' do
        formula_label = "Formula-#{Faker::Lorem.word}"
        item_with_formula = create_service_item_with_formula_field(existing_item.category_id, { label_value: formula_label })

        # Verify the formula field exists and is active before archiving
        formula_field = item_with_formula.flat_fields.find { |field| field.type_as_token == 'text' && field.field_options['formula'] == 'true' }
        expect(formula_field).to be_present
        expect(formula_field.archived?).to be_falsey
        formula_field_id = formula_field.id.to_s

        # Archive the formula field via direct update
        formula_field.field_options['archived'] = 'true'
        item_with_formula.save!
        item_with_formula.reload

        # Confirm the field is now archived in the database
        archived_field = item_with_formula.flat_fields.find { |f| f.id.to_s == formula_field_id }
        expect(archived_field.archived?).to be_truthy

        # Make GET request to public API V2
        get "/api/v2/service_catalog/items/#{item_with_formula.display_id}", params: { workspace_id: workspace.display_id }, headers: headers

        expect(response).to have_http_status(:success)

        # Parse response and verify archived formula field is NOT present
        response_body = JSON.parse(response.body)
        service_item = response_body.fetch('service_item')
        custom_fields = service_item.fetch('custom_fields')

        # Archived formula field should NOT be in the API response
        archived_formula_in_response = custom_fields.find { |f| f['id'] == formula_field_id && f.dig('field_options', 'formula') == 'true' }
        expect(archived_formula_in_response).to be_blank
      end
    end
  end

  describe "'PUT /service-catalog/items/:id" do
    context 'Rich text field validation' do
      let!(:existing_item) { create_service_item(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

      context 'when rte_fields feature, itsm_sr_new_fields and support_v2 are disabled' do
        before do
          disable_feature(:rte_fields)
          clear_flag(:itsm_sr_new_fields)
          Account.current.disable_support_v2
        end

        it 'Verify update Service item rejecting RTE field' do
          field_label = Faker::Lorem.word
          rte_field = create_rte_field_payload(label: field_label) # ensures field_type is 'custom_rich_text' (String)

          put "/api/v2/service-catalog/items/#{existing_item.display_id}",
              params: {
                service_item: {
                  name: existing_item.name,
                  description: existing_item.description,
                  short_description: existing_item.short_description,
                  category_id: existing_item.category_id,
                  visibility: existing_item.visibility,
                  custom_fields: [rte_field]
                },
                workspace_id: workspace.display_id
              }, as: :json, headers: headers

          expect(response).to have_http_status(:bad_request)
          expect(response.body).to include(::I18n.t('catalog.category.item.api_invalid_field_type', field_name: field_label))
        end
      end
    end

    context 'when rte_fields feature is enabled' do
      let!(:existing_item) { create_service_item_with_rte_field(category.id) }

      before do
        enable_feature(:rte_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
      end

      after do
        make_account_current
        disable_feature(:rte_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'update RTE field in a service item', testID: '61774220' do
        item_with_rte = create_service_item_with_rte_field(existing_item.category_id, prepopulation_value: '{{requester.first_name}}')
        rte_field = item_with_rte.flat_fields.find { |field| field.type_as_token == 'rich_text' }
        field_id = rte_field.id.to_s
        payload = {
          name: item_with_rte.name,
          description: item_with_rte.description,
          short_description: item_with_rte.short_description,
          category_id: item_with_rte.category_id,
          visibility: item_with_rte.visibility,
          custom_fields: [
            {
              id: field_id,
              label: rte_field.label,
              name: rte_field.name,
              column_name: rte_field.column_name,
              field_type: rte_field.field_type,
              position: rte_field.position,
              field_options: {
                prepopulation_value: '{{requester.email}}',
                visible_in_portal: rte_field.field_options['visible_in_portal'],
                displayed_to_requester: rte_field.field_options['displayed_to_requester'],
                requester_can_edit: rte_field.field_options['requester_can_edit'],
                displayed_to_approver: rte_field.field_options['displayed_to_approver']
              }
            }
          ]
        }
        put "/api/v2/service-catalog/items/#{item_with_rte.display_id}", params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
        expect(response).to have_http_status(:success)
        item_with_rte.reload
        updated_item = JSON.parse(response.body).fetch('service_item')
        updated_rte_field = updated_item.fetch('custom_fields').find { |f| f['id'] == field_id }
        expect(updated_rte_field.dig('field_options', 'prepopulation_value')).to eq('{{requester.email}}')
      end

      it 'update Service Item with RTE field having invalid data' do
        existing_service_item = create_service_item_with_rte_field(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], prepopulation_value: '{{requester.first_name}}')
        field_label = Faker::Lorem.word
        put "/api/v2/service-catalog/items/#{existing_service_item.display_id}",
            params: {
              service_item: {
                name: ::Faker::Lorem.characters(number: 30),
                description: ::Faker::Lorem.paragraph(sentence_count: 3),
                short_description: ::Faker::Lorem.sentence(word_count: 3),
                category_id: category.id,
                visibility: visibility,
                custom_fields: [create_rte_field_payload(label: field_label, prepopulation_value: '{{invalid.placeholder}}')]
              },
              workspace_id: workspace.display_id
            }, as: :json,
            headers: headers

        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response.dig('errors', 0, 'message')).to eq('Invalid pre population value provided')
      end

      it 'Verify XSS attack prevention during service item update', testID: %w[61795550 61774222] do
        xss_label = '<script>alert(0)</script>'
        xss_expression = '<script>alert(1)</script>'
        rte_field = create_rte_field_payload(label: xss_label, placeholder: xss_expression)
        payload = {
          name: existing_item.name,
          description: existing_item.description,
          short_description: existing_item.short_description,
          category_id: existing_item.category_id,
          visibility: existing_item.visibility,
          custom_fields: [rte_field]
        }
        put "/api/v2/service-catalog/items/#{existing_item.display_id}",
            params: { service_item: payload, workspace_id: workspace.display_id },
            as: :json, headers: headers
        expect(response).to have_http_status(:success)

        updated = JSON.parse(response.body).fetch('service_item')
        rte_field = updated.fetch('custom_fields').select { |f| f['field_type'] == 'custom_rich_text' }
        expect(rte_field).to be_present
        expect(rte_field.second['label']).to eq('alert(0)')
        expect(rte_field.second['field_options']['placeholder']).to eq('alert(1)')
      end
    end

    context 'when formula_attachment_fields feature is enabled' do
      let!(:existing_item_with_at) { create_service_item_with_attachment_field(category.id) }

      before do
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

      it 'Verify update Service item with maximum allowed attachment fields' do
        existing_item_test = create_service_item(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        labels = Array.new(10) { |i| "AT #{i + 1}" }

        update_payload = {
          name: existing_item_test.name,
          description: existing_item_test.description,
          short_description: existing_item_test.short_description,
          category_id: existing_item_test.category_id,
          visibility: existing_item_test.visibility,
          custom_fields:
            labels.map do |label|
              create_attachment_field_payload(label: label, max_attachment_limit: 3)
            end
        }
        put "/api/v2/service-catalog/items/#{existing_item_test.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers
        expect(response).to have_http_status(:success)
      end

      it 'Verify update Service item exceeding maximum allowed attachment fields', testID: '61795520' do
        existing_item_test = create_service_item(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        labels = Array.new(11) { |i| "AT #{i + 1}" }
        update_payload = {
          name: existing_item_test.name,
          description: existing_item_test.description,
          short_description: existing_item_test.short_description,
          category_id: existing_item_test.category_id,
          visibility: existing_item_test.visibility,
          custom_fields: labels.map do |label|
            create_attachment_field_payload(label: label, max_attachment_limit: 3)
          end
        }

        put "/api/v2/service-catalog/items/#{existing_item_test.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include('Fields limit reached')
      end

      it 'Verify attachment field update exceeding the maximum allowed attachment limit', testID: '61795499' do
        existing_item_test = create_service_item(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        at_field_label = Faker::Lorem.word
        update_payload = {
          name: existing_item_test.name,
          description: existing_item_test.description,
          short_description: existing_item_test.short_description,
          category_id: existing_item_test.category_id,
          visibility: existing_item_test.visibility,
          custom_fields: [ create_attachment_field_payload(label: at_field_label, max_attachment_limit: 11) ]
        }

        put "/api/v2/service-catalog/items/#{existing_item_test.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(I18n.t('catalog.category.item.invalid_max_attachment_limit_service_item', field_name: at_field_label))
      end

      it 'Verify attachment field update with invalid attachment limit (zero)', testID: '61795499' do
        existing_item_test = create_service_item(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        at_field_label = Faker::Lorem.word
        update_payload = {
          name: existing_item_test.name,
          description: existing_item_test.description,
          short_description: existing_item_test.short_description,
          category_id: existing_item_test.category_id,
          visibility: existing_item_test.visibility,
          custom_fields: [ create_attachment_field_payload(label: at_field_label, max_attachment_limit: 0) ]
        }

        put "/api/v2/service-catalog/items/#{existing_item_test.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(I18n.t('catalog.category.item.invalid_max_attachment_limit_service_item', field_name: at_field_label))
      end

      it 'Verify attachment field update with invalid attachment limit (negative)', testID: '61795499' do
        existing_item_test = create_service_item(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
        at_field_label = Faker::Lorem.word
        update_payload = {
          name: existing_item_test.name,
          description: existing_item_test.description,
          short_description: existing_item_test.short_description,
          category_id: existing_item_test.category_id,
          visibility: existing_item_test.visibility,
          custom_fields: [ create_attachment_field_payload(label: at_field_label, max_attachment_limit: -1) ]
        }

        put "/api/v2/service-catalog/items/#{existing_item_test.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers
        expect(response).to have_http_status(:bad_request)
        expect(response.body).to include(I18n.t('catalog.category.item.invalid_max_attachment_limit_service_item', field_name: at_field_label))
      end

      it 'Verify XSS attack prevention during service item update', testID: '61795542'  do
        xss_label = '<script>alert(3)</script>'
        at_field = existing_item_with_at.flat_fields.find { |field| field.type_as_token == 'attachment' }
        at_field_id = at_field.id.to_s
        attachment_field = create_attachment_field_payload(label: xss_label).merge(id: at_field_id)

        update_payload = {
          name: existing_item_with_at.name,
          description: existing_item_with_at.description,
          short_description: existing_item_with_at.short_description,
          category_id: existing_item_with_at.category_id,
          visibility: existing_item_with_at.visibility,
          custom_fields: [attachment_field]
        }
        put "/api/v2/service-catalog/items/#{existing_item_with_at.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers
        expect(response).to have_http_status(:success)

        created = JSON.parse(response.body).fetch('service_item')
        attachment_field = created.fetch('custom_fields').select { |f| f['field_type'] == 'custom_attachment' && f['id'] == at_field_id }
        expect(attachment_field).to be_present
        expect(attachment_field.first['label']).to eq('alert(3)')
      end

      it 'Verify if formula field can be updated in a service item', testID: '61798984' do
        service_item_with_formula_field = create_service_item_with_formula_field(existing_item_with_at.category_id)
        formula_field = service_item_with_formula_field.flat_fields.find { |field| field.field_options[:formula] == 'true' }
        formula_field_id = formula_field.id.to_s

        formula_field_payload = create_formula_field_payload(label: "Formula-#{formula_field.label}",
                                                             expression: "concat('Hello ', {{name}})").merge(id: formula_field_id)

        update_payload = {
          name: service_item_with_formula_field.name,
          description: service_item_with_formula_field.description,
          short_description: service_item_with_formula_field.short_description,
          category_id: service_item_with_formula_field.category_id,
          visibility: service_item_with_formula_field.visibility,
          custom_fields: [formula_field_payload]
        }

        put "/api/v2/service-catalog/items/#{service_item_with_formula_field.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers

        expect(response).to have_http_status(:success)
        created = JSON.parse(response.body).fetch('service_item')
        formula_field = created.fetch('custom_fields').find { |f| f['field_options']['formula'] == 'true' }
        expect(formula_field).to be_present
        expect(formula_field['label']).to eq(formula_field['label'])
        expect(formula_field['field_options']['formula']).to eq('true')
        expect(formula_field['field_options']['expr']).to eq("concat('Hello ', {{name}})")
      end

      it 'Verify role-based access control for attachment access through API for the user with add/edit service item permissions' do
        attachment_field = create_attachment_field
        headers.delete('Authorization')
        headers['Authorization'] = generate_authorization_header(agent_user)
        new_item = create_service_item(category.id, visibility: visibility)
        update_payload = {
          name: new_item.name,
          description: new_item.description,
          short_description: new_item.short_description,
          category_id: new_item.category_id,
          visibility: new_item.visibility,
          custom_fields: [ attachment_field ]
        }
        put "/api/v2/service-catalog/items/#{new_item.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers
        expect(response).to have_http_status(:forbidden)
      end

      it 'Verify update attachment with required, display_to_requester, requester_can_edit, display_to_approver', testID: %w[61795505 61795506 61795507 61795508] do
        item_with_at = create_service_item_with_attachment_field(existing_item.category_id)
        at_field = item_with_at.flat_fields.find { |field| field.type_as_token == 'attachment' }
        at_field_id = at_field.id.to_s

        # valid update: displayed_to_requester=false with requester_can_edit=false; required=false; displayed_to_approver=false
        update_payload = {
          name: item_with_at.name,
          description: item_with_at.description,
          short_description: item_with_at.short_description,
          category_id: item_with_at.category_id,
          visibility: item_with_at.visibility,
          custom_fields: [
            id: at_field_id,
            field_type: at_field.field_type,
            name: at_field.name,
            label: at_field.label,
            required: false,
            field_options: {
              displayed_to_requester: false,
              requester_can_edit: false,
              displayed_to_approver: false,
              max_attachment_limit: at_field.field_options[:max_attachment_limit],
              allowed_file_types: []
            }
          ]
        }

        put "/api/v2/service-catalog/items/#{item_with_at.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers
        expect(response).to have_http_status(:success)
        updated_item = JSON.parse(response.body).fetch('service_item')
        updated_at_field = updated_item['custom_fields'].find { |f| f['id'] == at_field_id }
        expect(updated_at_field['required']).to eq(false)
        expect(updated_at_field.dig('field_options', 'displayed_to_requester')).to eq('false')
        expect(updated_at_field.dig('field_options', 'requester_can_edit')).to eq('false')
        expect(updated_at_field.dig('field_options', 'displayed_to_approver')).to eq('false')
      end

      it 'Verify fields that are parametrised inside formula fields cannot be deleted in service item, but deleted after dereferencing the field in Formula field', testID: %w[61779855 61779858] do
        item_with_referenced_formula = create_service_item_with_referenced_formula_field(existing_item.category.id)

        text_field = item_with_referenced_formula.flat_fields.find { |f| !f.formula_field? }
        formula_field = item_with_referenced_formula.flat_fields.find(&:formula_field?)

        expect(text_field).to be_present
        expect(formula_field).to be_present

        update_payload = {
          name: item_with_referenced_formula.name,
          description: item_with_referenced_formula.description,
          short_description: item_with_referenced_formula.short_description,
          category_id: item_with_referenced_formula.category_id,
          visibility: item_with_referenced_formula.visibility,
          custom_fields: [
            {
              id: text_field.id.to_s,
              deleted: true,
              field_type: text_field.field_type,
              name: text_field.name,
              label: text_field.label,
              field_options: {
                visible_in_portal: text_field.field_options['visible_in_portal'],
                displayed_to_requester: text_field.field_options['displayed_to_requester'],
                requester_can_edit: text_field.field_options['requester_can_edit'],
                displayed_to_approver: text_field.field_options['displayed_to_approver']
              }
            }
          ]
        }

        put "/api/v2/service-catalog/items/#{item_with_referenced_formula.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers

        # Should fail with bad_request status
        expect(response).to have_http_status(:bad_request)

        # Verify error message indicates the field cannot be deleted due to formula dependency
        parsed_response = JSON.parse(response.body)
        error_message = parsed_response.dig('errors', 0, 'message')
        expect(error_message).to include("Referenced Field field can't be deleted/archived since it's used in 1 or more formula fields. Review them and try again.")

        # Step 2: De-parameterize - update formula to NOT reference the text field
        deparameterized_payload = {
          name: item_with_referenced_formula.name,
          description: item_with_referenced_formula.description,
          short_description: item_with_referenced_formula.short_description,
          category_id: item_with_referenced_formula.category_id,
          visibility: item_with_referenced_formula.visibility,
          custom_fields: [
            {
              id: formula_field.id.to_s,
              field_type: formula_field.field_type,
              name: formula_field.name,
              label: formula_field.label,
              field_options: {
                visible_in_portal: formula_field.field_options['visible_in_portal'],
                displayed_to_requester: formula_field.field_options['displayed_to_requester'],
                requester_can_edit: formula_field.field_options['requester_can_edit'],
                displayed_to_approver: formula_field.field_options['displayed_to_approver'],
                formula: true,
                expr: "concat('Static Value: ', 'No Reference')"
              }
            }
          ]
        }

        put "/api/v2/service-catalog/items/#{item_with_referenced_formula.display_id}",
            params: { service_item: deparameterized_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers

        expect(response).to have_http_status(:bad_request)
        response_body = JSON.parse(response.body)
        error_message = response_body.dig('errors', 0, 'message')
        expect(error_message).to include('Formula expression cannot be modified.')

        # Update Formula field via private API
        private_api_headers['HTTP_COOKIE'] = generate_cookie(admin_user)
        private_api_headers['Content-Type'] = 'application/x-www-form-urlencoded'

        update_payload = item_with_referenced_formula.fields.as_json
        formula_field_payload = update_payload.find { |f| f['field_options']['formula'] == 'true' }
        formula_field_payload['field_options']['expr'] = "concat('Updated: ', 'No reference')"
        formula_field_payload['action'] = 'update'

        put "/catalog/items/#{item_with_referenced_formula.display_id}", params: {
          catalog_item: {
            name: item_with_referenced_formula.name,
            description: item_with_referenced_formula.description,
            short_description: item_with_referenced_formula.short_description,
            version: item_with_referenced_formula.version,
            category_id: item_with_referenced_formula.category_id,
            visibility: item_with_referenced_formula.visibility,
            outdate_translation: true
          },
          jsonData: update_payload.to_json
        }, headers: private_api_headers
        expect(assigns[:item].errors).to be_empty
        expect(flash[:warning]).to be_blank
        updated_item = assigns[:item].reload
        updated_formula_field = updated_item.flat_fields.find(&:formula_field?)
        expect(updated_formula_field.field_options['expr']).to eq("concat('Updated: ', 'No reference')")

        # Step 3: Now delete the text field - should SUCCEED since it's no longer referenced
        final_delete_payload = {
          name: item_with_referenced_formula.name,
          description: item_with_referenced_formula.description,
          short_description: item_with_referenced_formula.short_description,
          category_id: item_with_referenced_formula.category_id,
          visibility: item_with_referenced_formula.visibility,
          custom_fields: [
            {
              id: text_field.id.to_s,
              deleted: true,
              field_type: text_field.field_type,
              name: text_field.name,
              label: text_field.label,
              field_options: text_field.field_options
            }
          ]
        }

        put "/api/v2/service-catalog/items/#{item_with_referenced_formula.display_id}",
            params: { service_item: final_delete_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers

        # Verify the field was deleted
        expect(response).to have_http_status(:success)
        response_body = JSON.parse(response.body)
        custom_fields = response_body.fetch('service_item').fetch('custom_fields')
        deleted_field_in_response = custom_fields.find { |f| f['id'] == text_field.id.to_s }
        expect(deleted_field_in_response).not_to be_present
      end

      it 'Verify fields parameterized inside formula fields cannot be archived in service item, but archived after dereferencing the field in Formula field', testID: %w[61779857 61780188] do
        item_with_referenced_formula = create_service_item_with_referenced_formula_field(existing_item.category.id)

        text_field = item_with_referenced_formula.flat_fields.find { |f| !f.formula_field? }
        formula_field = item_with_referenced_formula.flat_fields.find(&:formula_field?)

        expect(text_field).to be_present
        expect(formula_field).to be_present

        update_payload = {
          name: item_with_referenced_formula.name,
          description: item_with_referenced_formula.description,
          short_description: item_with_referenced_formula.short_description,
          category_id: item_with_referenced_formula.category_id,
          visibility: item_with_referenced_formula.visibility,
          custom_fields: [
            {
              id: text_field.id.to_s,
              field_type: text_field.field_type,
              label: text_field.label,
              name: text_field.name,
              field_options: {
                archived: true,
                visible_in_portal: text_field.field_options['visible_in_portal'],
                displayed_to_requester: text_field.field_options['displayed_to_requester'],
                requester_can_edit: text_field.field_options['requester_can_edit'],
                displayed_to_approver: text_field.field_options['displayed_to_approver']
              }
            }
          ]
        }

        put "/api/v2/service-catalog/items/#{item_with_referenced_formula.display_id}",
            params: { service_item: update_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers

        # Should fail with bad_request status
        expect(response).to have_http_status(:bad_request)

        # Verify error message indicates the field cannot be archived due to formula dependency
        parsed_response = JSON.parse(response.body)
        error_message = parsed_response.dig('errors', 0, 'message')
        expect(error_message).to include("Referenced Field field can't be deleted/archived since it's used in 1 or more formula fields. Review them and try again.")

        # Step 2: De-parameterize - update formula to NOT reference the text field
        deparameterized_payload = {
          name: item_with_referenced_formula.name,
          description: item_with_referenced_formula.description,
          short_description: item_with_referenced_formula.short_description,
          category_id: item_with_referenced_formula.category_id,
          visibility: item_with_referenced_formula.visibility,
          custom_fields: [
            {
              id: formula_field.id.to_s,
              field_type: formula_field.field_type,
              name: formula_field.name,
              label: formula_field.label,
              field_options: {
                visible_in_portal: formula_field.field_options['visible_in_portal'],
                displayed_to_requester: formula_field.field_options['displayed_to_requester'],
                requester_can_edit: formula_field.field_options['requester_can_edit'],
                displayed_to_approver: formula_field.field_options['displayed_to_approver'],
                formula: true,
                expr: "concat('Static Value: ', 'No Reference')"
              }
            }
          ]
        }

        put "/api/v2/service-catalog/items/#{item_with_referenced_formula.display_id}",
            params: { service_item: deparameterized_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers

        expect(response).to have_http_status(:bad_request)
        response_body = JSON.parse(response.body)
        error_message = response_body.dig('errors', 0, 'message')
        expect(error_message).to include('Formula expression cannot be modified.')

        # Update Formula field via private API
        private_api_headers['HTTP_COOKIE'] = generate_cookie(admin_user)
        private_api_headers['Content-Type'] = 'application/x-www-form-urlencoded'

        update_payload = item_with_referenced_formula.fields.as_json
        formula_field_payload = update_payload.find { |f| f['field_options']['formula'] == 'true' }
        formula_field_payload['field_options']['expr'] = "concat('Updated: ', 'No reference')"
        formula_field_payload['action'] = 'update'

        put "/catalog/items/#{item_with_referenced_formula.display_id}", params: {
          catalog_item: {
            name: item_with_referenced_formula.name,
            description: item_with_referenced_formula.description,
            short_description: item_with_referenced_formula.short_description,
            version: item_with_referenced_formula.version,
            category_id: item_with_referenced_formula.category_id,
            visibility: item_with_referenced_formula.visibility,
            outdate_translation: true
          },
          jsonData: update_payload.to_json
        }, headers: private_api_headers
        expect(assigns[:item].errors).to be_empty
        expect(flash[:warning]).to be_blank
        updated_item = assigns[:item].reload
        updated_formula_field = updated_item.flat_fields.find(&:formula_field?)
        expect(updated_formula_field.field_options['expr']).to eq("concat('Updated: ', 'No reference')")

        # Step 3: Now archive the text field - should SUCCEED since it's no longer referenced
        final_archive_payload = {
          name: item_with_referenced_formula.name,
          description: item_with_referenced_formula.description,
          short_description: item_with_referenced_formula.short_description,
          category_id: item_with_referenced_formula.category_id,
          visibility: item_with_referenced_formula.visibility,
          custom_fields: [
            {
              id: text_field.id.to_s,
              field_type: text_field.field_type,
              name: text_field.name,
              label: text_field.label,
              field_options: text_field.field_options.merge('archived' => true)
            }
          ]
        }

        put "/api/v2/service-catalog/items/#{item_with_referenced_formula.display_id}",
            params: { service_item: final_archive_payload, workspace_id: workspace.display_id },
            as: :json, headers: headers

        # Verify the field was deleted
        expect(response).to have_http_status(:success)
        response_body = JSON.parse(response.body)
        custom_fields = response_body.fetch('service_item').fetch('custom_fields')
        archived_field_in_response = custom_fields.find { |f| f['id'] == text_field.id.to_s }
        expect(archived_field_in_response).not_to be_present
      end
    end

    context 'Attachment field validation' do
      let!(:existing_item) { create_service_item(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

      context 'when formula_attachment_fields feature, itsm_sr_new_fields and support_v2 are disabled' do
        before do
          disable_feature(:formula_attachment_fields)
          clear_flag(:itsm_sr_new_fields)
          Account.current.disable_support_v2
        end

        it 'Verify update Service item adding attachment field' do
          field_label = Faker::Lorem.word
          attachment_field = create_attachment_field_payload(label: field_label) # field_type as String

          put "/api/v2/service-catalog/items/#{existing_item.display_id}",
            params: {
              service_item: {
                name: existing_item.name,
                description: existing_item.description,
                short_description: existing_item.short_description,
                category_id: existing_item.category_id,
                visibility: existing_item.visibility,
                custom_fields: [attachment_field]
              }, workspace_id: workspace.display_id
            }, as: :json, headers: headers

          expect(response).to have_http_status(:bad_request)
          expect(response.body).to include(I18n.t('catalog.category.item.api_invalid_field_type', field_name: field_label))
        end
      end
    end

    context 'Formula field validation' do
      let!(:existing_item) { create_service_item(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

      context 'when formula_attachment_fields feature, itsm_sr_new_fields and support_v2 are disabled' do
        before do
          disable_feature(:formula_attachment_fields)
          clear_flag(:itsm_sr_new_fields)
          Account.current.disable_support_v2
        end

        it 'Verify update Service item adding formula field' do
          field_label = Faker::Lorem.word
          formula_field = create_formula_field_payload(label: field_label, formula: true, expr: "concat('Hello ', {{name}})") # field_type as String

          put "/api/v2/service-catalog/items/#{existing_item.display_id}",
            params: {
              service_item: {
                name: existing_item.name,
                description: existing_item.description,
                short_description: existing_item.short_description,
                category_id: existing_item.category_id,
                visibility: existing_item.visibility,
                custom_fields: [formula_field]
              }, workspace_id: workspace.display_id
            }, as: :json, headers: headers

          expect(response).to have_http_status(:bad_request)
          expect(response.body).to include(I18n.t('catalog.category.item.api_invalid_field_type', field_name: field_label))
        end
      end
    end
  end

  describe 'Custom validation keys: public v2 service items and workspace shared-fields API' do
    # Shared-field GET/POST JSON returns many field_options as strings ("true"/"false"); PUT validation expects booleans.
    def expect_no_validation_keys_in_v2_field_options!(field_options)
      fo = field_options || {}
      expect(fo['validation_type']).to be_blank
      expect(fo['validation_constraint']).to be_blank
      expect(fo['validation_error_message']).to be_blank
    end

    before do
      enable_feature(:rte_fields)
      enable_feature(:formula_attachment_fields)
      enable_flag(:itsm_sr_new_fields)
      enable_flag(:service_catalog_custom_validation)
      Account.current.enable_support_v2
      workspace.make_current
      if Workspace.current.service_catalog_reference_form.blank?
        Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        Workspace.current.service_catalog_reference_form.save
      end
    end

    after do
      make_account_current do |_account|
        ws = Account.current.workspaces.first.make_current
        form = ws.service_catalog_reference_form
        form&.fields&.dup&.each { |f| form.delete_field(f.id) }
      end
      make_account_current
      disable_feature(:rte_fields)
      disable_feature(:formula_attachment_fields)
      clear_flag(:itsm_sr_new_fields)
      clear_flag(:service_catalog_custom_validation)
      Account.current.disable_support_v2
    end

    it 'POST /api/v2/service-catalog/items accepts payload with validation keys but strips them from stored custom_fields', testID: '61815938' do
      label = "ValText-#{Faker::Lorem.word}"
      text_with_validation = {
        field_type: 'custom_text',
        label: label,
        required: true,
        field_options: {
          displayed_to_requester: true,
          requester_can_edit: true,
          validation_type: 'regex',
          validation_constraint: '^[A-Za-z]+$',
          validation_error_message: 'Letters only'
        }
      }
      payload = {
        name: Faker::Lorem.characters(number: 24),
        description: Faker::Lorem.paragraph(sentence_count: 2),
        short_description: Faker::Lorem.sentence(word_count: 4),
        category_id: category.id,
        visibility: visibility,
        custom_fields: [text_with_validation]
      }

      post '/api/v2/service-catalog/items', params: { service_item: payload, workspace_id: workspace.display_id }, as: :json, headers: headers
      expect(response).to have_http_status(:success)

      created = JSON.parse(response.body).fetch('service_item')
      field = created.fetch('custom_fields').find { |f| f['label'] == label }
      expect(field).to be_present
      fo = field['field_options'] || {}
      expect_no_validation_keys_in_v2_field_options!(fo)
    end

    it 'PUT /api/v2/service-catalog/items/:id updates an existing custom_text with validation keys; response omits them', testID: '61815940' do
      item = create_service_item(category.id, visibility: visibility)
      text_label = "ExistingText-#{Faker::Lorem.word}"
      cf_name = "cf_put_val_#{SecureRandom.hex(4)}"
      item.fields = [
        get_field(type: :custom_text, label: text_label, name: cf_name, required: true)
      ]
      item.save!
      item.reload

      f = item.flat_fields.find { |f| f.label == text_label }
      expect(f).to be_present

      put "/api/v2/service-catalog/items/#{item.display_id}",
          params: {
            service_item: {
              name: item.name,
              description: item.description,
              short_description: item.short_description,
              category_id: item.category_id,
              visibility: item.visibility,
              custom_fields: [
                {
                  id: f.id.to_s,
                  label: f.label,
                  name: f.name,
                  column_name: f.column_name,
                  field_type: f.field_type,
                  position: f.position,
                  required: f.required,
                  field_options: f.field_options.merge(
                    'validation_type' => 'regex',
                    'validation_constraint' => '^[A-Za-z]+$',
                    'validation_error_message' => 'Invalid format'
                  )
                }
              ]
            },
            workspace_id: workspace.display_id
          },
          as: :json,
          headers: headers

      expect(response).to have_http_status(:success)
      body = JSON.parse(response.body).fetch('service_item')
      text_field = body.fetch('custom_fields').find { |cf| cf['label'] == text_label }
      expect(text_field).to be_present
      tfo = text_field['field_options'] || {}
      expect_no_validation_keys_in_v2_field_options!(tfo)
    end

    # POST /api/v2/service-catalog/shared-fields?workspace_id=… — JSON root must include `shared_field` (see describe comment above).
    it 'POST /api/v2/service-catalog/shared-fields accepts validation keys in field_options but strips them from response', testID: '61815947' do
      office_label = "Office Location #{SecureRandom.hex(2)}"
      post '/api/v2/service-catalog/shared-fields',
           params: {
             workspace_id: workspace.display_id,
             shared_field: {
               label: office_label,
               field_type: 'custom_dropdown',
               required: true,
               position: 1,
               choices: [
                 { value: 'New York', position: 1 },
                 { value: 'San Francisco', position: 2 },
                 { value: 'Remote', position: 3 }
               ],
               field_options: {
                 visible_in_portal: true,
                 visible_in_agent_portal: true,
                 displayed_to_requester: true,
                 requester_can_edit: true,
                 validation_type: 'regex',
                 validation_constraint: '^[A-Za-z0-9]+$',
                 validation_error_message: 'Alphanumeric only'
               }
             }
           },
           as: :json,
           headers: headers
      expect(response).to have_http_status(:created), -> { "status=#{response.status} body=#{response.body}" }

      parsed = JSON.parse(response.body)
      expect(parsed.dig('shared_field', 'label')).to eq(office_label)
      expect(parsed.dig('shared_field', 'field_type')).to eq('custom_dropdown')
      fo = parsed.dig('shared_field', 'field_options') || {}
      expect_no_validation_keys_in_v2_field_options!(fo)
    end

    it 'PUT /api/v2/service-catalog/shared-fields/:id merges validation into field_options; response omits them', testID: '61815948' do
      base_label = "SharedText Upd #{SecureRandom.hex(2)}"
      form = workspace.reload.service_catalog_reference_form
      shared_field = form.create_field(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
        label: base_label,
        required: true,
        position: 1,
        field_options: {
          visible_in_portal: true,
          visible_in_agent_portal: true,
          displayed_to_requester: true,
          requester_can_edit: true
        }
      )
      expect(shared_field.errors).to be_empty

      field_id = shared_field.id
      expect(field_id).to be_present

      put "/api/v2/service-catalog/shared-fields/#{field_id}",
          params: {
            workspace_id: workspace.display_id,
            shared_field: {
              # FieldValidation expects booleans; persisted field_options may stringify flags or add keys.
              field_options: {
                'visible_in_portal' => true,
                'visible_in_agent_portal' => true,
                'displayed_to_requester' => true,
                'requester_can_edit' => true,
                'validation_type' => 'regex',
                'validation_constraint' => '^[A-Za-z0-9]+$',
                'validation_error_message' => 'Alphanumeric only'
              }
            }
          },
          as: :json,
          headers: headers

      expect(response).to have_http_status(:success)
      updated = JSON.parse(response.body)
      expect(updated.dig('shared_field', 'id').to_s).to eq(field_id.to_s)
      expect(updated.dig('shared_field', 'field_type')).to eq('custom_text')
      ufo = updated.dig('shared_field', 'field_options') || {}
      expect_no_validation_keys_in_v2_field_options!(ufo)
    end

    it 'GET /api/v2/service_catalog/items/:id omits validation keys from custom_fields even when stored on the item', testID: '61815939' do
      item = create_service_item(category.id, visibility: visibility)
      cf_name = "cf_get_val_#{SecureRandom.hex(4)}"
      text_label = "GetVal-#{Faker::Lorem.word}"
      text_field = get_field(
        type: :custom_text,
        label: text_label,
        name: cf_name
      )
      text_field[:field_options][:validation_type] = 'regex'
      text_field[:field_options][:validation_constraint] = '^[A-Za-z]+$'
      text_field[:field_options][:validation_error_message] = 'Letters only'
      item.fields = [text_field]
      item.save!
      item.reload

      stored = item.flat_fields.find { |f| f.name == cf_name }
      expect(stored.field_options['validation_constraint']).to be_present

      get "/api/v2/service_catalog/items/#{item.display_id}",
          params: { workspace_id: workspace.display_id },
          headers: headers
      expect(response).to have_http_status(:success)

      service_item = JSON.parse(response.body).fetch('service_item')
      field = service_item.fetch('custom_fields').find { |f| f['label'] == text_label }
      expect_no_validation_keys_in_v2_field_options!(field['field_options'])
    end

    it 'GET /api/v2/service-catalog/shared-fields/:id?workspace_id= omits validation keys when field has validation in FormServ', testID: '61815949' do
      base_label = "SharedField Get #{SecureRandom.hex(2)}"
      form = workspace.reload.service_catalog_reference_form
      field = form.create_field(
        type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
        label: base_label,
        required: true,
        position: 1,
        field_options: {
          visible_in_portal: true,
          visible_in_agent_portal: true,
          displayed_to_requester: true,
          requester_can_edit: true
        }
      )
      expect(field.errors).to be_empty

      field_id = field.id
      expect(field_id).to be_present

      merged_options = field.field_options.stringify_keys.merge(
        'validation_type' => 'regex',
        'validation_constraint' => '^[0-9]+$',
        'validation_error_message' => 'Digits only'
      )
      updated = form.update_field(field_id, { field_options: merged_options })
      expect(updated.errors).to be_empty

      get "/api/v2/service-catalog/shared-fields/#{field_id}",
          params: { workspace_id: workspace.display_id },
          headers: headers
      expect(response).to have_http_status(:success)

      shared_field = JSON.parse(response.body).fetch('shared_field')
      expect(shared_field['id'].to_s).to eq(field_id.to_s)
      expect_no_validation_keys_in_v2_field_options!(shared_field['field_options'])
    end
  end
end
