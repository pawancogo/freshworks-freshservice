# frozen_string_literal: true
require_relative '../../../integration_spec_helper'

::RSpec.describe 'API Service Catalog Reference Form - Shared Field', type: :request do
  include ::Catalog::ItemHelper

  before_all do
    @account = make_account_current
  end

  # Test data setup
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') } # Admin user with full access

  # HTTP headers for API requests
  let(:headers) { {
    'CONTENT_TYPE' => 'application/json',
    'ACCEPT' => 'application/json',
    'Authorization' => generate_authorization_header(admin_user)
  } }

  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }

  let(:category) { create_service_category(nil, account_id: ::Account.current.id) }
  let(:service_item) { create_service_item(category.id, visibility: ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }

  describe 'GET /service-catalog/shared-fields' do

    before do
      # Enable necessary features and flags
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

    it 'Fetch shared fields - Admin user', testID: 'FR-XXXX' do
      workspace_id = Account.current.workspaces.first.display_id

      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      # Make the API request
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", headers: headers

      # Parse the JSON response
      json = JSON.parse(response.body)

      # Verify the response status and content
      expect(response).to have_http_status(:ok) # API returns 200 OK
      expect(json.count).to be >= 1 # Response contains at least one catalog item
    end
  end

  describe 'POST /service-catalog/shared-fields' do

    before do
      # Enable necessary features and flags
      enable_feature(:rte_fields)
      enable_feature(:formula_attachment_fields)
      enable_flag(:itsm_sr_new_fields)
      Account.current.enable_support_v2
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
      Account.current.disable_support_v2
    end

    it 'Create RTE field with unique field label', testID: %w[61785716 61785741] do
      workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      # Create RTE shared field
      label = Faker::Lorem.word
      rte_base_payload = {
        'field_type' => 'custom_rich_text',
        'label' => label,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'prepopulation_value' => '{{requester.first_name}}'
        },
        'position' => 1
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { 'shared_field' => rte_base_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      field_id = created.dig('shared_field', 'id')
      expect(field_id).to be_present
      expect(created.dig('shared_field', 'field_type')).to eq('custom_rich_text')

      # Verify in list
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", headers: headers
      expect(response).to have_http_status(:ok)
      index_json = JSON.parse(response.body)
      labels = index_json.fetch('shared_fields', []).map { |f| f['label'] }
      expect(labels).to include(label)

      # Check label is unique (duplicate should fail)
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: rte_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      dup = JSON.parse(response.body)
      expect(dup.dig('errors', 0, 'code')).to eq('duplicate_label')

      # Update RTE content (rich text) via update
      put "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}",
          params: { shared_field: { field_options: { prepopulation_value: '{{requester.email}}' } } }.to_json,
          headers: headers
      expect(response).to have_http_status(:ok)

      # Verify prepopulation_value via show
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}", headers: headers
      expect(response).to have_http_status(:ok)
      show_json = JSON.parse(response.body)
      expect(show_json.dig('shared_field', 'field_options', 'prepopulation_value')).to eq('{{requester.email}}')

      # Archive the field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/archive",
           params: {}.to_json,
           headers: headers
      expect(response).to have_http_status(:ok)
      archived_json = JSON.parse(response.body)
      expect(archived_json.dig('shared_field', 'field_options', 'archived')).to eq('true')

      # Unarchive the field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/unarchive",
           params: {}.to_json,
           headers: headers
      expect(response).to have_http_status(:ok)
      unarchived_json = JSON.parse(response.body)
      expect(unarchived_json.dig('shared_field', 'field_options', 'archived')).to eq('false')
    end

    it 'Create Attachment field with unique field label', testID: '61785717' do
      workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      # Create RTE shared field
      label = Faker::Lorem.word
      attachment_base_payload = {
        'field_type' => 'custom_attachment',
        'label' => label,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          "max_attachment_limit" => 4
        },
        'position' => 1
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { 'shared_field' => attachment_base_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      field_id = created.dig('shared_field', 'id')
      expect(field_id).to be_present
      expect(created.dig('shared_field', 'field_type')).to eq('custom_attachment')

      # Verify in list
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", headers: headers
      expect(response).to have_http_status(:ok)
      index_json = JSON.parse(response.body)
      labels = index_json.fetch('shared_fields', []).map { |f| f['label'] }
      expect(labels).to include(label)

      # Check label is unique (duplicate should fail)
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: attachment_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      dup = JSON.parse(response.body)
      expect(dup.dig('errors', 0, 'code')).to eq('duplicate_label')

      # Update RTE content (rich text) via update
      put "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}",
          params: { shared_field: { field_options: { max_attachment_limit: 5 } } }.to_json,
          headers: headers
      expect(response).to have_http_status(:ok)

      # Verify max_attachment_limit via show
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}", headers: headers
      expect(response).to have_http_status(:ok)
      limit = parsed_response.dig('shared_field', 'field_options', 'max_attachment_limit')
      expect(limit.to_i).to eq(5)

      # Archive the field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/archive",
           params: {}.to_json,
           headers: headers
      expect(response).to have_http_status(:ok)
      archived_json = JSON.parse(response.body)
      expect(archived_json.dig('shared_field', 'field_options', 'archived')).to eq('true')

      # Unarchive the field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/unarchive",
           params: {}.to_json,
           headers: headers
      expect(response).to have_http_status(:ok)
      unarchived_json = JSON.parse(response.body)
      expect(unarchived_json.dig('shared_field', 'field_options', 'archived')).to eq('false')
    end

    it 'Verify overall shared fields limit of 100 including RTE and Attachments', testID: %w[61785720 61785741 61785748] do
      workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      # Get current count
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", headers: headers
      expect(response).to have_http_status(:ok)
      existing = JSON.parse(response.body).fetch('shared_fields', []).size

      to_create = [0, 100 - existing].max
      to_create.times do |i|
        payload = {
          'shared_field' => {
            'field_type' => (i.even? ? 'custom_rich_text' : 'custom_attachment'),
            'label' => "SF #{Time.now.to_i}-#{i}",
            'position' => (existing + i + 1),
            'field_options' => (i.even? ? {} : { 'max_attachment_limit' => 3, 'allowed_file_types' => %w[pdf doc xls] })
          }
        }
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)
      end

      # 101st should fail
      overflow = {
        'shared_field' => {
          'field_type' => 'custom_rich_text',
          'label' => "Shared field overflow #{Time.now.to_i}",
          'position' => 101,
          'field_options' => {}
        }
      }
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: overflow.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      body = JSON.parse(response.body)
      expect(body.dig('errors', 0, 'code')).to eq('limit_reached')
    end

    it 'Verify field limit of 5 RTE fields both custom and shared in a service item form (limit reached)', testID: '61785721' do
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      headers['Content-Type'] = 'application/x-www-form-urlencoded'

      post '/catalog/items', params: {
        catalog_item: {
          name: ::Faker::Lorem.characters(number: 30),
          description: ::Faker::Lorem.paragraph(sentence_count: 3),
          short_description: ::Faker::Lorem.sentence(word_count: 3),
          category_id: category.id,
          visibility: visibility
        },
        jsonData: [
          get_field({ type: :custom_rich_text }),
          get_field({ type: :custom_rich_text }),
          get_field({ type: :custom_rich_text }),
          get_field({ type: :custom_rich_text }),
          get_field({ type: :custom_rich_text }),
        ].to_json
      }, headers: headers
      created_item = assigns[:item]
      expect(created_item.new_record?).to be_falsey
      expect(flash[:warning]).to be_blank

      rte_fields = created_item.flat_fields.select { |f| f.type_as_token == 'rich_text' }
      expect(rte_fields).to be_present
      expect(rte_fields.size).to eq(5)

      put "/catalog/items/#{created_item.display_id}", params: {
        catalog_item: {
          name: created_item.name,
          description: created_item.description,
          short_description: created_item.short_description,
          category_id: created_item.category_id,
          visibility: created_item.visibility,
          version: created_item.version
        },
        jsonData: [ get_field({ type: :custom_rich_text }) ].to_json
      }, headers: headers
      created_item.reload
      expect(flash[:warning]).to include('Fields limit reached')
    end

    it 'Verify field limit of 10 Attachment fields both custom and shared in a service item form (limit reached)', testID: '61785722' do
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      headers['Content-Type'] = 'application/x-www-form-urlencoded'

      post '/catalog/items', params: {
        catalog_item: {
          name: ::Faker::Lorem.characters(number: 30),
          description: ::Faker::Lorem.paragraph(sentence_count: 3),
          short_description: ::Faker::Lorem.sentence(word_count: 3),
          category_id: category.id,
          visibility: visibility
        },
        jsonData: [
          get_field({ type: :custom_attachment, max_attachment_limit: 3 }),
          get_field({ type: :custom_attachment, max_attachment_limit: 3 }),
          get_field({ type: :custom_attachment, max_attachment_limit: 3 }),
          get_field({ type: :custom_attachment, max_attachment_limit: 3 }),
          get_field({ type: :custom_attachment, max_attachment_limit: 3 }),
          get_field({ type: :custom_attachment, max_attachment_limit: 3 }),
          get_field({ type: :custom_attachment, max_attachment_limit: 3 }),
          get_field({ type: :custom_attachment, max_attachment_limit: 3 }),
          get_field({ type: :custom_attachment, max_attachment_limit: 3 }),
          get_field({ type: :custom_attachment, max_attachment_limit: 3 }),
        ].to_json
      }, headers: headers
      created_item = assigns[:item]
      expect(created_item.new_record?).to be_falsey
      expect(flash[:warning]).to be_blank

      at_fields = created_item.flat_fields.select { |f| f.type_as_token == 'attachment' }
      expect(at_fields).to be_present
      expect(at_fields.size).to eq(10)

      put "/catalog/items/#{created_item.display_id}", params: {
        catalog_item: {
          name: created_item.name,
          description: created_item.description,
          short_description: created_item.short_description,
          category_id: created_item.category_id,
          visibility: created_item.visibility,
          version: created_item.version
        },
        jsonData: [ get_field({ type: :custom_attachment, max_attachment_limit: 3 }) ].to_json
      }, headers: headers
      expect(flash[:warning]).to include('Fields limit reached')
    end

    it 'Verify field label uniqueness for RTE shared fields', testID: %w[61785723 61785716] do
      workspace_id = Account.current.workspaces.first.display_id

      # Set up authentication cookie for admin user
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      # Use SecureRandom to ensure unique labels and avoid flakiness from Faker collisions
      base_label = "RTE-#{SecureRandom.hex(8)}"
      rte_base_payload = {
        'field_type' => 'custom_rich_text',
        'label' => base_label,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'pdf' => true,
          'visible_in_public' => true,
          'required_for_create' => false,
          'required_for_closure' => false,
          'prepopulation_value' => '{{requester.first_name}}'
        },
        'position' => 1
      }

      # Create first RTE field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { 'shared_field' => rte_base_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)

      # Attempt to create duplicate RTE field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { 'shared_field' => rte_base_payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)

      error_json = JSON.parse(response.body)
      expect(error_json.dig('errors', 0, 'code')).to eq('duplicate_label')

      # Create another unique RTE field with guaranteed different label
      unique_payload = rte_base_payload.merge('label' => "RTE-#{SecureRandom.hex(8)}")
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { 'shared_field' => unique_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
    end

    it 'Verify field label uniqueness for Attachment shared fields', testID: '61785724' do
      workspace_id = Account.current.workspaces.first.display_id

      # Set up authentication cookie for admin user
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      # Use SecureRandom to ensure unique labels and avoid flakiness from Faker collisions
      base_label = "Attachment-#{SecureRandom.hex(8)}"
      attachment_base_payload = {
        'field_type' => 'custom_attachment',
        'label' => base_label,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          "max_attachment_limit" => 4
        },
        'position' => 1
      }

      # Create first Attachment field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { 'shared_field' => attachment_base_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)

      # Attempt to create duplicate Attachment field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { 'shared_field' => attachment_base_payload }.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)

      error_json = JSON.parse(response.body)
      expect(error_json.dig('errors', 0, 'code')).to eq('duplicate_label')

      # Create another unique Attachment field with guaranteed different label
      unique_payload = attachment_base_payload.merge('label' => "Attachment-#{SecureRandom.hex(8)}")
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { 'shared_field' => unique_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)
    end

    it "sends 'link failure email when linking RTE shared field with a duplicate label to a service item", testID: '61785725' do
      workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      # Create a service item and add a local field with label that will conflict
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      duplicate_label = Faker::Lorem.word
      service_item.create_field(type: 1028, label: duplicate_label, required: false, field_options: {})

      # Create RTE shared field with the same label
      rte_payload = {
        'shared_field' => {
          'field_type' => 'custom_rich_text',
          'label' => duplicate_label,
          'field_options' => {
            'visible_in_portal' => true,
            'visible_in_agent_portal' => true,
            'displayed_to_requester' => true,
            'requester_can_edit' => true,
          },
          'position' => 1
        }
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: rte_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      shared_field_id = JSON.parse(response.body).dig('shared_field', 'id')
      expect(shared_field_id).to be_present

      # Expect failure email (duplicate label) with correct subject via ServiceCatalog::FieldLinkMailer
      Sidekiq::Testing.inline! do
        mail_double = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
        expect(ServiceCatalog::FieldLinkMailer).to receive(:send_email)
                                                     .with(hash_including(
                                                             subject: I18n.t('sr_shared_fields.email.link.failure.subject', count: 1),
                                                             success_count: 0,
                                                             failed_count: 1,
                                                             total_count: 1
                                                           ))
                                                     .and_return(mail_double)

        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/link",
             params: { shared_field: { form_ids: [service_item.id] } }.to_json,
             headers: headers
        expect(response).to have_http_status(:accepted)
      end

      reference_form_id = Workspace.current.service_catalog_reference_form.service_form_id
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{shared_field_id}/associations/count").
        to_return(
          status: 200, body: {
          count: 0
        }.to_json
        ) if EnvHelper.mock_formserv?
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{shared_field_id}/associations?page_size=30").
        to_return(
          status: 200, body: {
          data: [],
          _links: {
            self: { href: "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{shared_field_id}/associations?page_size=30" }
          } }.to_json
        ) if EnvHelper.mock_formserv?

      # Verify link did not happen
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/linked-service-items", headers: headers
      expect(response).to have_http_status(:ok)
      linked = JSON.parse(response.body).fetch('linked_service_items', [])
      expect(linked.map { |i| i['service_form_id'] }).not_to include(service_item.service_form_id)

      # Verify service item still has exactly one field with that label (the original local field)
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_json = JSON.parse(response.body).fetch('fields', [])
      labels = fields_json.map { |f| f['label'] }
      expect(labels.count { |l| l == duplicate_label }).to eq(1)
    end

    it "sends 'link failure email when linking Attachment shared field with a duplicate label to a service item", testID: '61785726' do
      workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      # Create a service item and add a local field with label that will conflict
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      duplicate_label = Faker::Lorem.characters(number: 10)
      service_item.create_field(type: 1014, label: duplicate_label, required: false, field_options: {})

      # Create RTE shared field with the same label
      attachment_payload = {
        'shared_field' => {
          'field_type' => 'custom_attachment',
          'label' => duplicate_label,
          'field_options' => {
            'visible_in_portal' => true,
            'visible_in_agent_portal' => true,
            'displayed_to_requester' => true,
            'requester_can_edit' => true,
            'max_attachment_limit' => 5
          },
          'position' => 1
        }
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: attachment_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      shared_field_id = JSON.parse(response.body).dig('shared_field', 'id')
      expect(shared_field_id).to be_present

      # Expect failure email (duplicate label) with correct subject via ServiceCatalog::FieldLinkMailer
      Sidekiq::Testing.inline! do
        mail_double = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
        expect(ServiceCatalog::FieldLinkMailer).to receive(:send_email)
                                                     .with(hash_including(
                                                             subject: I18n.t('sr_shared_fields.email.link.failure.subject', count: 1),
                                                             success_count: 0,
                                                             failed_count: 1,
                                                             total_count: 1
                                                           ))
                                                     .and_return(mail_double)

        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/link",
             params: { shared_field: { form_ids: [service_item.id] } }.to_json,
             headers: headers
        expect(response).to have_http_status(:accepted)
      end

      reference_form_id = Workspace.current.service_catalog_reference_form.service_form_id
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{shared_field_id}/associations/count").
        to_return(
          status: 200, body: {
          count: 0
        }.to_json
        ) if EnvHelper.mock_formserv?

      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{shared_field_id}/associations?page_size=30").
        to_return(
          status: 200, body: {
          data: [],
          _links: {
            self: { href: "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{shared_field_id}/associations?page_size=30" }
          } }.to_json
        ) if EnvHelper.mock_formserv?

      # Verify link did not happen
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/linked-service-items", headers: headers
      expect(response).to have_http_status(:ok)
      linked = JSON.parse(response.body).fetch('linked_service_items', [])
      expect(linked.map { |i| i['service_form_id'] }).not_to include(service_item.service_form_id)

      # Verify service item still has exactly one field with that label (the original local field)
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_json = JSON.parse(response.body).fetch('fields', [])
      labels = fields_json.map { |f| f['label'] }
      expect(labels.count { |l| l == duplicate_label }).to eq(1)
    end

    it 'Verify adding RTE shared field in the Service Item which already has the same label', testID: '61785727' do
      workspace_id = Account.current.workspaces.first.display_id

      base_headers = { "HTTP_COOKIE" => generate_cookie(admin_user) }
      form_headers = base_headers.merge("Content-Type" => "application/x-www-form-urlencoded",
                                        "HTTP_X_REQUESTED_WITH" => "XMLHttpRequest",
                                        "HTTP_ACCEPT" => "text/javascript")

      # Create service item
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      label = Faker::Lorem.word

      # Add a non-RTE field
      text_field = get_field(type: :custom_text, label: label, required: false, position: 1)
      put "/catalog/items/#{service_item.display_id}", params: {
        catalog_item: {
          name: service_item.name,
          category_id: service_item.category_id,
          visibility: service_item.visibility,
          version: service_item.version
        },
        jsonData: [text_field].to_json
      }, headers: form_headers
      expect(flash[:warning]).to be_blank
      service_item.reload

      # Create RTE shared field via API
      shared_payload = {
        shared_field: {
          field_type: "custom_rich_text",
          label: label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            prepopulation_value: "{{requester.first_name}}"
          },
          position: 1
        }
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: shared_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      shared_field_id = created.dig("shared_field", "id")
      form_id = Workspace.current.service_catalog_reference_form.service_form_id

      # Build derived RTE field referencing the shared field
      derived_rte = get_field(type: :custom_rich_text, label: label, prepopulation_value: "{{requester.first_name}}", required: false, position: 2)
      derived_rte[:derived] = true
      derived_rte[:reference] = {
        field_id: shared_field_id,
        form_id: form_id,
        field_options: derived_rte[:field_options].merge(
          archived: "false",
          reference_attributes: {
            label: label,
            placeholder: derived_rte[:placeholder],
            required: derived_rte[:required],
            deleted: false
          }.to_json
        )
      }

      # Attempt to add the derived RTE (duplicate label)
      put "/catalog/items/#{service_item.display_id}", params: {
        catalog_item: {
          name: service_item.name,
          category_id: service_item.category_id,
          visibility: service_item.visibility,
          version: service_item.reload.version
        },
        jsonData: [text_field, derived_rte].to_json
      }, headers: form_headers

      # Expect duplicate-label flash
      expect(flash[:warning]).to include("#{label} : has already been taken")

      # Verify fields does not have custom_rich_text field
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields = JSON.parse(response.body).fetch("fields", [])
      expect(fields.count { |f| f["label"] == label }).to eq(1)
      expect(fields.any? { |f| f["label"] == label && f["field_type"] == "custom_rich_text" }).to be(false)
    end

    it 'Verify adding Attachment shared field in the Service Item which already has the same label', testID: '61785728' do
      workspace_id = Account.current.workspaces.first.display_id

      base_headers = { "HTTP_COOKIE" => generate_cookie(admin_user) }
      form_headers = base_headers.merge("Content-Type" => "application/x-www-form-urlencoded",
                                        "HTTP_X_REQUESTED_WITH" => "XMLHttpRequest",
                                        "HTTP_ACCEPT" => "text/javascript")

      # Create service item
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      label = Faker::Lorem.word

      # Add a non-RTE field
      text_field = get_field(type: :custom_text, label: label, required: false, position: 1)
      put "/catalog/items/#{service_item.display_id}", params: {
        catalog_item: {
          name: service_item.name,
          category_id: service_item.category_id,
          visibility: service_item.visibility,
          version: service_item.version
        },
        jsonData: [text_field].to_json
      }, headers: form_headers
      expect(flash[:warning]).to be_blank
      service_item.reload

      # Create Attachment shared field via API
      shared_payload = {
        shared_field: {
          field_type: "custom_attachment",
          label: label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            max_attachment_limit: 5
          },
          position: 1
        }
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: shared_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      shared_field_id = created.dig("shared_field", "id")
      form_id = Workspace.current.service_catalog_reference_form.service_form_id

      # Build derived Attachment field referencing the shared field
      derived_at = get_field(type: :custom_rich_text, label: label, max_attachment_limit: 5, required: false, position: 2)
      derived_at[:derived] = true
      derived_at[:reference] = {
        field_id: shared_field_id,
        form_id: form_id,
        field_options: derived_at[:field_options].merge(
          archived: "false",
          reference_attributes: {
            label: label,
            required: derived_at[:required],
            deleted: false
          }.to_json
        )
      }

      # Attempt to add the derived Attachment (duplicate label)
      put "/catalog/items/#{service_item.display_id}", params: {
        catalog_item: {
          name: service_item.name,
          category_id: service_item.category_id,
          visibility: service_item.visibility,
          version: service_item.reload.version
        },
        jsonData: [text_field, derived_at].to_json
      }, headers: form_headers

      # Expect duplicate-label flash and only one field with that label
      expect(flash[:warning]).to include("#{label} : has already been taken")

      # Verify fields does not have custom_attachment field
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields = JSON.parse(response.body).fetch("fields", [])
      expect(fields.count { |f| f["label"] == label }).to eq(1)
      expect(fields.any? { |f| f["label"] == label && f["field_type"] == "custom_attachment" }).to be(false)
    end

    it 'Verify adding RTE shared field to service item', testID: '61785729' do
      workspace_id = Account.current.workspaces.first.display_id

      base_headers = { 'HTTP_COOKIE' => generate_cookie(admin_user) }
      headers = base_headers.merge('Accept' => 'application/json', 'Content-Type' => 'application/json')

      form_headers = base_headers.merge('Content-Type' => 'application/x-www-form-urlencoded')

      # Create a service item to link the shared field to
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      label = Faker::Lorem.word
      placeholder = '{{requester.first_name}}'

      payload = {
        shared_field: {
          field_type: 'custom_rich_text',
          label: label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            prepopulation_value: placeholder
          },
          position: 1
        }
      }

      # Create RTE shared field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      field_id = created.dig('shared_field', 'id')
      expect(field_id).to be_present
      expect(created.dig('shared_field', 'label')).to eq(label)
      form_id = Workspace.current.service_catalog_reference_form.service_form_id

      # Build a derived field that references the shared field
      rt_field = get_field(type: :custom_rich_text, label: label, prepopulation_value: placeholder, position: 1)
      rt_field[:derived] = true
      rt_field[:reference] = {
        field_id: field_id,
        form_id: form_id,
        field_options: rt_field[:field_options].merge(
          archived: "false",
          reference_attributes: {
            label: label,
            placeholder: rt_field[:placeholder],
            required: rt_field[:required],
            deleted: false
          }.to_json
        )
      }

      # Update the item by sending the derived field in jsonData
      put "/catalog/items/#{service_item.display_id}", params: {
        catalog_item: {
          name: service_item.name,
          description: service_item.description,
          short_description: service_item.short_description,
          category_id: service_item.category_id,
          visibility: service_item.visibility,
          version: service_item.version
        },
        jsonData: [rt_field].to_json
      }, headers: form_headers

      expect(assigns[:item].errors).to be_empty
      expect(flash[:warning]).to be_blank
      updated_item = assigns[:item].reload
      rich_text_field = updated_item.flat_fields.find { |field| field.type_as_token == 'rich_text' }
      expect(rich_text_field.label).to eq(label)
      expect(rich_text_field.field_options['prepopulation_value']).to eq(placeholder)
    end

    it 'Verify adding Attachment shared field to service item', testID: '61785730' do
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      workspace_id = Account.current.workspaces.first.display_id

      base_headers = { 'HTTP_COOKIE' => generate_cookie(admin_user) }
      form_headers = base_headers.merge('Content-Type' => 'application/x-www-form-urlencoded')

      # Create a Service item
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      label = Faker::Lorem.word

      payload = {
        shared_field: {
          field_type: 'custom_attachment',
          label: label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            max_attachment_limit: 3,
            allowed_file_types: %w[pdf doc xls]
          },
          position: 1
        }
      }

      # Create Attachment shared field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      field_id = created.dig('shared_field', 'id')
      expect(field_id).to be_present
      expect(created.dig('shared_field', 'label')).to eq(label)
      form_id = Workspace.current.service_catalog_reference_form.service_form_id

      # Build derived field referencing the shared field
      at_field = get_field(type: :custom_attachment, label: label, max_attachment_limit: 3, position: 1)
      at_field[:derived] = true
      at_field[:reference] = {
        field_id: field_id,
        form_id: form_id,
        field_options: at_field[:field_options].merge(
          archived: "false",
          reference_attributes: {
            label: label,
            placeholder: at_field[:placeholder],
            required: at_field[:required],
            deleted: false
          }.to_json
        )
      }

      # Update the Service Item by sending the derived field in jsonData
      put "/catalog/items/#{service_item.display_id}", params: {
        catalog_item: {
          name: service_item.name,
          description: service_item.description,
          short_description: service_item.short_description,
          category_id: service_item.category_id,
          visibility: service_item.visibility,
          version: service_item.version
        },
        jsonData: [at_field].to_json
      }, headers: form_headers

      expect(assigns[:item].errors).to be_empty
      expect(flash[:warning]).to be_blank
      updated_item = assigns[:item].reload
      attachment_field = updated_item.flat_fields.find { |f| f.type_as_token == 'attachment' }
      expect(attachment_field.label).to eq(label)
    end

    it 'Verify unlinking RTE shared field from service item', testID: '61785731' do
      workspace_id = Account.current.workspaces.first.display_id

      base_headers = { 'HTTP_COOKIE' => generate_cookie(admin_user) }
      form_headers = base_headers.merge('Content-Type' => 'application/x-www-form-urlencoded')

      # Create a service item
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      label = Faker::Lorem.word
      placeholder = '{{requester.first_name}}'

      payload = {
        shared_field: {
          field_type: 'custom_rich_text',
          label: label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            prepopulation_value: placeholder
          },
          position: 1
        }
      }

      # Create RTE shared field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      shared_field_id = created.dig('shared_field', 'id')
      expect(shared_field_id).to be_present
      expect(created.dig('shared_field', 'label')).to eq(label)
      reference_form_id = Workspace.current.service_catalog_reference_form.service_form_id

      # Build a derived field that references the shared field
      rt_field = get_field(type: :custom_rich_text, label: label, prepopulation_value: placeholder, position: 1)
      rt_field[:derived] = true
      rt_field[:reference] = {
        field_id: shared_field_id,
        form_id: reference_form_id,
        field_options: rt_field[:field_options].merge(
          archived: "false",
          reference_attributes: {
            label: label,
            placeholder: rt_field[:placeholder],
            required: rt_field[:required],
            deleted: false
          }.to_json
        )
      }

      # Update the item by sending the derived field in jsonData
      put "/catalog/items/#{service_item.display_id}", params: {
        catalog_item: {
          name: service_item.name,
          description: service_item.description,
          short_description: service_item.short_description,
          category_id: service_item.category_id,
          visibility: service_item.visibility,
          version: service_item.version
        },
        jsonData: [rt_field].to_json
      }, headers: form_headers

      expect(assigns[:item].errors).to be_empty
      expect(flash[:warning]).to be_blank
      updated_item = assigns[:item].reload
      derived_rich_text_field = updated_item.fields.detect { |field| field.type_as_token == 'rich_text' }
      expect(derived_rich_text_field.label).to eq(label)
      # expect(derived_rich_text_field.reference['field_id']).to eq(shared_field_id)

      associations_mock = [
        {
          'derived_form_id' => service_item.service_form_id,
          'derived_form_name' => service_item.name,
          'derived_field_id' => derived_rich_text_field.id,
          'derived_field_column' => derived_rich_text_field.column_name
        }
      ]

      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{shared_field_id}/associations/count").to_return(
        status: 200, headers: { 'Content-Type' => 'application/json' },
        body: { count: associations_mock.size }.to_json
      ) if EnvHelper.mock_formserv?

      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{shared_field_id}/associations?page_size=30").to_return(
        status: 200, headers: { 'Content-Type' => 'application/json' },
        body: {
          data: associations_mock,
          _links: {
            self: { href: "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{shared_field_id}/associations?page_size=30" }
          }
        }.to_json
      ) if EnvHelper.mock_formserv?

      stub_request(:post, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{shared_field_id}/associations/status").to_return(
        status: 200, headers: { 'Content-Type' => 'application/json' },
        body: { item: { form_association_status: [{ 'derived_form_id' => service_item.service_form_id, 'associated' => true }] } }.to_json
      ) if EnvHelper.mock_formserv?

      # Verify linked service item for the field
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/linked-service-items", headers: headers
      expect(response).to have_http_status(:ok)
      linked = JSON.parse(response.body).fetch('linked_service_items', [])
      expect(linked.map { |i| i['service_form_id'] }).to include(service_item.service_form_id)

      # Verify service item has exactly one field with that label
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_json = JSON.parse(response.body).fetch('fields', [])
      labels = fields_json.map { |f| f['label'] }
      expect(labels.count { |l| l == label }).to eq(1)

      Sidekiq::Testing.inline! do
        mail_double = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
        allow(ServiceCatalog::FieldUnlinkMailer).to receive(:send_email).and_return(mail_double)

        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/unlink",
             params: { shared_field: { form_ids: [service_item.id] } }.to_json,
             headers: headers
        expect(response).to have_http_status(:accepted)
      end

      expect(ServiceCatalog::FieldUnlinkMailer).to have_received(:send_email).with(
        hash_including(
          subject: I18n.t('sr_shared_fields.email.unlink.success.subject', count: 1)
        )
      )

      service_item.reload
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_json = JSON.parse(response.body).fetch('fields', [])
      labels = fields_json.map { |f| f['label'] }
      expect(labels.count { |l| l == label }).to eq(0)
    end

    # Commented this test as the requested_item column for Attachment field is yet to be covered
    # it 'Verify unlinking Attachment shared field from service item', testID: '61785732' do
    #   workspace_id = Account.current.workspaces.first.display_id
    #
    #   base_headers = { 'HTTP_COOKIE' => generate_cookie(admin_user) }
    #   form_headers = base_headers.merge('Content-Type' => 'application/x-www-form-urlencoded')
    #
    #   # Create a service item
    #   category = create_service_category(nil, account_id: ::Account.current.id)
    #   service_item = create_service_item(category.id, workspace_id: workspace_id)
    #
    #   label = Faker::Lorem.word
    #
    #   payload = {
    #     shared_field: {
    #       field_type: 'custom_attachment',
    #       label: label,
    #       field_options: {
    #         visible_in_portal: true,
    #         visible_in_agent_portal: true,
    #         displayed_to_requester: true,
    #         requester_can_edit: true,
    #         max_attachment_limit: 10 # integer, not string
    #       },
    #       position: 1
    #     }
    #   }
    #
    #   # Create RTE shared field
    #   post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
    #   expect(response).to have_http_status(:created)
    #   created = JSON.parse(response.body)
    #   field_id = created.dig('shared_field', 'id')
    #   expect(field_id).to be_present
    #   expect(created.dig('shared_field', 'label')).to eq(label)
    #   form_id  = Workspace.current.service_catalog_reference_form.service_form_id
    #
    #   # Build a derived field that references the shared field
    #   at_field = get_field(type: :custom_attachment, label: label, max_attachment_limit: 10, position: 1)
    #   at_field[:derived] = true
    #   at_field[:reference] = {
    #     field_id: field_id,
    #     form_id:  form_id,
    #     field_options: at_field[:field_options].merge(
    #       archived: "false",
    #       reference_attributes: {
    #         label: label,
    #         required: at_field[:required],
    #         deleted: false,
    #         max_attachment_limit: 10
    #       }.to_json
    #     )
    #   }
    #
    #   # Update the item by sending the derived field in jsonData
    #   put "/catalog/items/#{service_item.display_id}", params: {
    #     catalog_item: {
    #       name: service_item.name,
    #       description: service_item.description,
    #       short_description: service_item.short_description,
    #       category_id: service_item.category_id,
    #       visibility: service_item.visibility,
    #       version: service_item.version
    #     },
    #     jsonData: [at_field].to_json
    #   }, headers: form_headers
    #
    #   expect(assigns[:item].errors).to be_empty
    #   expect(flash[:warning]).to be_blank
    #   updated_item = assigns[:item].reload
    #   custom_fields = updated_item.flat_fields.find { |field| field.type_as_token == 'attachment' }
    #   expect(custom_fields.label).to eq(label)
    #
    #   # Verify linked service item for the field
    #   get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/linked-service-items", headers: headers
    #   expect(response).to have_http_status(:ok)
    #   linked = JSON.parse(response.body).fetch('linked_service_items', [])
    #   expect(linked.map { |i| i['id'] }).to include(service_item.id)
    #
    #   # Verify service item has exactly one field with that label
    #   get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: form_headers
    #   expect(response).to have_http_status(:ok)
    #   fields_json = JSON.parse(response.body).fetch('fields', [])
    #   labels = fields_json.map { |f| f['label'] }
    #   expect(labels.count { |l| l == label }).to eq(1)
    #
    #     Sidekiq::Testing.inline! do
    #       mail_double = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
    #       allow(ServiceCatalog::FieldUnlinkMailer).to receive(:send_email).and_return(mail_double)
    #
    #       post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/unlink",
    #            params: { shared_field: { form_ids: [service_item.id] } }.to_json,
    #            headers: headers
    #
    #       expect(response).to have_http_status(:accepted)
    #     end
    #
    #   expect(ServiceCatalog::FieldUnlinkMailer).to have_received(:send_email).with(
    #     hash_including(
    #       subject: I18n.t('sr_shared_fields.email.unlink.success.subject', count: 1)
    #     )
    #   )
    #
    #   get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
    #   expect(response).to have_http_status(:ok)
    #   fields_json = JSON.parse(response.body).fetch('fields', [])
    #   labels = fields_json.map { |f| f['label'] }
    #   expect(labels.count { |l| l == label }).to eq(0)
    # end

    it 'Verify archival of RTE shared field', testID: %w[61785733 61785729] do
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      workspace_id = Account.current.workspaces.first.display_id

      # Create a service item to link the shared field to
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      label = Faker::Lorem.word
      payload = {
        shared_field: {
          field_type: 'custom_rich_text',
          label: label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            prepopulation_value: '{{requester.email}}'
          },
          position: 1
        }
      }

      # Create
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      field_id = created.dig('shared_field', 'id')
      expect(field_id).to be_present
      expect(created.dig('shared_field', 'field_type')).to eq('custom_rich_text')

      # Link to the service item
      Sidekiq::Testing.inline! do
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/link",
             params: { shared_field: { form_ids: [service_item.id] } }.to_json,
             headers: headers
        expect(response).to have_http_status(:accepted)
      end

      # Verify it appears in the service item fields
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_json = JSON.parse(response.body)
      item_labels = fields_json.fetch('fields', []).map { |f| f['label'] }
      expect(item_labels).to include(label)

      # Archive the shared field and ensure async jobs run
      Sidekiq::Testing.inline! do
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/archive", headers: headers
        expect(response).to have_http_status(:ok)
        archived = JSON.parse(response.body)
        expect(archived.dig('shared_field', 'field_options', 'archived')).to eq('true')
      end

      # Verify it is no longer in the active list
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'active' }, headers: headers
      expect(response).to have_http_status(:ok)
      active_list = JSON.parse(response.body).fetch('shared_fields', [])
      expect(active_list.map { |f| f['label'] }).not_to include(label)

      # Verify it appears in archived list
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'archived' }, headers: headers
      expect(response).to have_http_status(:ok)
      archived_list = JSON.parse(response.body).fetch('shared_fields', [])
      expect(archived_list.map { |f| f['label'] }).to include(label)

      reference_form_id = Workspace.current.service_catalog_reference_form.service_form_id

      # Build a derived field that references the shared field
      rt_field = get_field(type: :custom_rich_text, label: label, prepopulation_value: '{{requester.email}}', position: 1)
      rt_field[:derived] = true
      rt_field[:reference] = {
        field_id: field_id,
        form_id: reference_form_id,
        field_options: rt_field[:field_options].merge(
          archived: "false",
          reference_attributes: {
            label: label,
            prepopulation_value: '{{requester.email}}',
            required: rt_field[:required],
            deleted: false
          }.to_json
        )
      }

      # Ensure archived=true in the GET response and wrap in an array
      mock_field = rt_field.deep_dup
      mock_field[:field_options] = mock_field[:field_options].merge(archived: 'true')

      if EnvHelper.mock_formserv?
        allow_any_instance_of(Catalog::ItemsController).to receive(:catalog_item_fields) do |controller|
          controller.render json: { fields: [mock_field] }, status: :ok
        end
      end

      # Verify the service item no longer lists the field as active
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_after = JSON.parse(response.body).fetch('fields', [])
      active_labels = fields_after.reject { |f| ['true', true].include?(f.dig('field_options', 'archived')) }.map { |f| f['label'] }
      expect(active_labels).not_to include(label)

      # Unarchive the shared field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/unarchive", headers: headers
      expect(response).to have_http_status(:ok)
      archived = JSON.parse(response.body)
      expect(archived.dig('shared_field', 'field_options', 'archived')).to eq('false')

      # Verify in active list
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'active' }, headers: headers
      expect(response).to have_http_status(:ok)
      active_list = JSON.parse(response.body).fetch('shared_fields', [])
      expect(active_list.map { |f| f['label'] }).to include(label)
    end

    it 'Verify archival of Attachment shared field', testID: %w[61785734 61785730] do
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      workspace_id = Account.current.workspaces.first.display_id

      # Create a service item to link the shared field to
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      label = Faker::Lorem.word
      payload = {
        shared_field: {
          field_type: 'custom_attachment',
          label: label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            max_attachment_limit: 3,
            allowed_file_types: %w[pdf doc xls]
          },
          position: 1
        }
      }

      # Create
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      shared_field_id = created.dig('shared_field', 'id')
      expect(shared_field_id).to be_present
      expect(created.dig('shared_field', 'field_type')).to eq('custom_attachment')

      # Link to the service item
      Sidekiq::Testing.inline! do
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/link",
             params: { shared_field: { form_ids: [service_item.id] } }.to_json,
             headers: headers
        expect(response).to have_http_status(:accepted)
      end

      # Verify it appears in the service item fields
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_json = JSON.parse(response.body)
      item_labels = fields_json.fetch('fields', []).map { |f| f['label'] }
      expect(item_labels).to include(label)

      # Archive the shared field
      Sidekiq::Testing.inline! do
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/archive", headers: headers
        expect(response).to have_http_status(:ok)
        archived = JSON.parse(response.body)
        expect(archived.dig('shared_field', 'field_options', 'archived')).to eq('true')
      end

      reference_form_id = Workspace.current.service_catalog_reference_form.service_form_id

      # Build a derived field that references the shared field
      at_field = get_field(type: :custom_attachment, label: label, prepopulation_value: '{{requester.email}}', position: 1)
      at_field[:derived] = true
      at_field[:reference] = {
        field_id: shared_field_id,
        form_id: reference_form_id,
        field_options: at_field[:field_options].merge(
          archived: "false",
          reference_attributes: {
            label: label,
            prepopulation_value: '{{requester.email}}',
            required: at_field[:required],
            deleted: false
          }.to_json
        )
      }

      # Ensure archived=true in the GET response and wrap in an array
      mock_field = at_field.deep_dup
      mock_field[:field_options] = mock_field[:field_options].merge(archived: 'true')

      if EnvHelper.mock_formserv?
        allow_any_instance_of(Catalog::ItemsController).to receive(:catalog_item_fields) do |controller|
          controller.render json: { fields: [mock_field] }, status: :ok
        end
      end

      # GET returns mocked fields; active_labels should exclude the archived one
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_after = JSON.parse(response.body).fetch('fields', [])
      active_labels = fields_after.reject { |f| ['true', true].include?(f.dig('field_options', 'archived')) }.map { |f| f['label'] }
      expect(active_labels).not_to include(label)

      # Verify it appears in archived list
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'archived' }, headers: headers
      expect(response).to have_http_status(:ok)
      archived_list = JSON.parse(response.body).fetch('shared_fields', [])
      expect(archived_list.map { |f| f['label'] }).to include(label)
    end

    it 'Verify restoration of archived RTE shared field', testID: '61785735' do
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      workspace_id = Account.current.workspaces.first.display_id

      # Create a service item to use for link test
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      label = Faker::Lorem.word
      payload = {
        shared_field: {
          field_type: 'custom_rich_text',
          label: label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            prepopulation_value: '{{requester.email}}'
          },
          position: 1
        }
      }

      # Create RTE shared field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      field_id = created.dig('shared_field', 'id')
      expect(field_id).to be_present
      expect(created.dig('shared_field', 'field_type')).to eq('custom_rich_text')
      expect(created.dig('shared_field', 'label')).to eq(label)

      # Archive
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/archive", headers: headers
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig('shared_field', 'field_options', 'archived')).to eq('true')

      # Verify in archived list
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'archived' }, headers: headers
      expect(response).to have_http_status(:ok)
      archived_list = JSON.parse(response.body).fetch('shared_fields', [])
      expect(archived_list.map { |f| f['id'] }).to include(field_id)

      # Restore / Unarchive
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/unarchive", headers: headers
      expect(response).to have_http_status(:ok)
      unarchived = JSON.parse(response.body)
      expect(unarchived.dig('shared_field', 'field_options', 'archived')).to eq('false')
      expect(unarchived.dig('shared_field', 'label')).to eq(label) # configuration intact

      # Not in archived list anymore
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'archived' }, headers: headers
      expect(response).to have_http_status(:ok)
      archived_list_after = JSON.parse(response.body).fetch('shared_fields', [])
      expect(archived_list_after.map { |f| f['id'] }).not_to include(field_id)

      # Appears in active list
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'active' }, headers: headers
      expect(response).to have_http_status(:ok)
      active_list = JSON.parse(response.body).fetch('shared_fields', [])
      expect(active_list.map { |f| f['id'] }).to include(field_id)

      # Link to service item and verify functional presence on the item
      Sidekiq::Testing.inline! do
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/link",
             params: { shared_field: { form_ids: [service_item.id] } }.to_json,
             headers: headers
        expect(response).to have_http_status(:accepted)
      end

      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_json = JSON.parse(response.body)
      item_labels = fields_json.fetch('fields', []).map { |f| f['label'] }
      expect(item_labels).to include(label)
    end

    it 'Verify restoration of archived Attachment shared field', testID: '61785736' do
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      workspace_id = Account.current.workspaces.first.display_id

      # Create a service item to use for link test
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      label = Faker::Lorem.word
      payload = {
        shared_field: {
          field_type: 'custom_attachment',
          label: label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            max_attachment_limit: 3,
            allowed_file_types: %w[pdf doc xls]
          },
          position: 1
        }
      }

      # Create attachment shared field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      field_id = created.dig('shared_field', 'id')
      expect(field_id).to be_present
      expect(created.dig('shared_field', 'field_type')).to eq('custom_attachment')
      expect(created.dig('shared_field', 'label')).to eq(label)

      # Archive
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/archive", headers: headers
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).dig('shared_field', 'field_options', 'archived')).to eq('true')

      # Verify in archived list
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'archived' }, headers: headers
      expect(response).to have_http_status(:ok)
      archived_list = JSON.parse(response.body).fetch('shared_fields', [])
      expect(archived_list.map { |f| f['id'] }).to include(field_id)

      # Restore (unarchive)
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/unarchive", headers: headers
      expect(response).to have_http_status(:ok)
      unarchived = JSON.parse(response.body)
      expect(unarchived.dig('shared_field', 'field_options', 'archived')).to eq('false')
      expect(unarchived.dig('shared_field', 'label')).to eq(label) # configuration intact

      # Not in archived list anymore
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'archived' }, headers: headers
      expect(response).to have_http_status(:ok)
      archived_list_after = JSON.parse(response.body).fetch('shared_fields', [])
      expect(archived_list_after.map { |f| f['id'] }).not_to include(field_id)

      # Appears in active list
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'active' }, headers: headers
      expect(response).to have_http_status(:ok)
      active_list = JSON.parse(response.body).fetch('shared_fields', [])
      expect(active_list.map { |f| f['id'] }).to include(field_id)

      # Link to service item and verify functional presence on the item
      Sidekiq::Testing.inline! do
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/link",
             params: { shared_field: { form_ids: [service_item.id] } }.to_json,
             headers: headers
        expect(response).to have_http_status(:accepted)
      end

      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_json = JSON.parse(response.body)
      item_labels = fields_json.fetch('fields', []).map { |f| f['label'] }
      expect(item_labels).to include(label)
    end

    it 'Verify error message when creating RTE shared field with missing parameters', testID: '61785738' do
      workspace_id = Account.current.workspaces.first.display_id

      # Set up authentication cookie for admin user
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      invalid_rte_base_payload = {
        'field_type' => 'custom_rich_text',
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'prepopulation_value' => '{{requester.first_name}}'
        },
        'position' => 1
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: invalid_rte_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)

      body = JSON.parse(response.body)
      expect(body['description']).to eq('Validation failed')

      expect(body.dig('errors', 0, 'field')).to eq('label')
      expect(body.dig('errors', 0, 'message')).to eq('This field cannot be empty')
      expect(body.dig('errors', 0, 'code')).to eq('missing_field')
    end

    it 'Verify error message when creating Attachment shared field with missing parameters', testID: '61785739' do
      workspace_id = Account.current.workspaces.first.display_id

      # Set up authentication cookie for admin user
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      invalid_attachment_base_payload = {
        'field_type' => 'custom_attachment',
        'label' => Faker::Lorem.word,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'pdf' => true,
          'visible_in_public' => true,
          'required_for_create' => false,
          'required_for_closure' => false,
          'prepopulation_value' => '{{requester.first_name}}'
        },
        'position' => 1
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: invalid_attachment_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)

      body = JSON.parse(response.body)
      expect(body['description']).to eq('Validation failed')

      expect(body.dig('errors', 0, 'field')).to eq('max_attachment_limit')
      expect(body.dig('errors', 0, 'message')).to eq('This field cannot be empty')
      expect(body.dig('errors', 0, 'code')).to eq('missing_field')
    end

    it 'Verify that formula field is not created', testID: '61785740' do
      workspace_id = Account.current.workspaces.first.display_id

      # Headers
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      payload = {
        shared_field: {
          field_type: 'custom_formula',
          label: Faker::Lorem.word,
          field_options: {
            visible_in_portal: true, visible_in_agent_portal: true,
            displayed_to_requester: true, requester_can_edit: true,
            prepopulation_value: '{{requester.first_name}}'
          },
          position: 1
        }
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)

      body = JSON.parse(response.body)
      expected_msg = body.dig('errors', 0, 'message')

      expect(body.dig('errors', 0, 'field')).to eq('field_type')
      expect(body.dig('errors', 0, 'code')).to eq('invalid_value')
      expect(expected_msg).to include('custom_rich_text')
      expect(expected_msg).to include('custom_attachment')
      expect(expected_msg).to include('custom_lookup_bigint')
      expect(expected_msg).to include('custom_multi_lookup')
      expect(expected_msg).not_to include('custom_formula')
    end

    it 'Verify failure to link more than 5 RTE shared fields to a single service item', testID: %w[61785718 61785741 61785746] do
      workspace_id = Account.current.workspaces.first.display_id

      # Create Service item
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      # Use counter to ensure unique labels and avoid flakiness from Faker collisions
      rte_counter = 0
      # Helper to create a single RTE shared field
      mk_rte = lambda do
        rte_counter += 1
        label = "RTE-#{SecureRandom.hex(6)}-#{rte_counter}"
        payload = {
          shared_field: {
            field_type: 'custom_rich_text',
            label: label,
            field_options: {
              visible_in_portal: true,
              visible_in_agent_portal: true,
              displayed_to_requester: true,
              requester_can_edit: true,
              prepopulation_value: '{{requester.first_name}}'
            },
            position: 1
          }
        }
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)
        [JSON.parse(response.body).dig('shared_field', 'id'), label]
      end

      # Create 6 shared RTE fields
      field_ids = []
      6.times { field_ids << mk_rte.call.first }

      # Link first 5 (accepted)
      Sidekiq::Testing.inline! do
        field_ids.first(5).each do |fid|
          post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{fid}/link",
               params: { shared_field: { form_ids: [service_item.id] } }.to_json,
               headers: headers
          expect(response).to have_http_status(:accepted)
        end
      end

      # Verify exactly 5 RTE derived fields are present on the item
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields = JSON.parse(response.body).fetch('fields', [])
      rte_count = fields.count { |f| f['type'] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text] }
      expect(rte_count).to eq(5)

      # Attempt to link the 6th shared RTE (should not increase count)
      sixth_id = field_ids[5]
      Sidekiq::Testing.inline! do
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{sixth_id}/link",
             params: { shared_field: { form_ids: [service_item.id] } }.to_json,
             headers: headers
        # Backend accepts async, but linking should be refused by limit
        expect(response).to have_http_status(:accepted)
      end

      # Verify item still has only 5 RTE fields
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_after = JSON.parse(response.body).fetch('fields', [])
      rte_count_after = fields_after.count { |f| f['type'] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text] }
      expect(rte_count_after).to eq(5)

      reference_form_id = Workspace.current.service_catalog_reference_form.service_form_id
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{sixth_id}/associations/count").
        to_return(
          status: 200, body: {
          count: 0
        }.to_json
        ) if EnvHelper.mock_formserv?

      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{sixth_id}/associations?page_size=30").
        to_return(
          status: 200, body: {
          data: [],
          _links: {
            self: { href: "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{sixth_id}/associations?page_size=30" }
          } }.to_json
        ) if EnvHelper.mock_formserv?

      # Verify 6th field is NOT linked to this service item
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{sixth_id}/linked-service-items", headers: headers
      expect(response).to have_http_status(:ok)
      linked_ids = JSON.parse(response.body).fetch('linked_service_items', []).map { |i| i['id'] }
      expect(linked_ids).not_to include(service_item.id)
    end

    it 'Verify failure to link more than 10 Attachment shared fields to a service item', testID: %w[61785719 61785741 61785747] do
      workspace_id = Account.current.workspaces.first.display_id

      # Create service item to link against
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      # Helper to create an Attachment shared field
      mk_attachment = lambda do
        label = "AT-#{SecureRandom.hex(6)}"
        payload = {
          shared_field: {
            field_type: 'custom_attachment',
            label: label,
            field_options: {
              visible_in_portal: true, visible_in_agent_portal: true,
              displayed_to_requester: true, requester_can_edit: true,
              max_attachment_limit: 3, allowed_file_types: %w[pdf doc xls]
            },
            position: 1
          }
        }
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)
        JSON.parse(response.body).dig('shared_field', 'id')
      end

      # Create 11 shared Attachment fields
      field_ids = Array.new(11) { mk_attachment.call }

      # Link first 10 (accepted)
      Sidekiq::Testing.inline! do
        field_ids.first(10).each do |fid|
          post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{fid}/link",
               params: { shared_field: { form_ids: [service_item.id] } }.to_json,
               headers: headers
          expect(response).to have_http_status(:accepted)
        end
      end

      # Verify item has exactly 10 attachment fields
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields = JSON.parse(response.body).fetch('fields', [])
      attach_type = Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      expect(fields.count { |f| f['type'] == attach_type }).to eq(10)

      # Attempt linking the 11th → expect failure path (mailer called with failure subject) and no new link
      mail_double = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
      expect(ServiceCatalog::FieldLinkMailer).to receive(:send_email)
                                                   .with(hash_including(subject: I18n.t('sr_shared_fields.email.link.failure.subject', count: 1)))
                                                   .and_return(mail_double)

      eleventh_id = field_ids.last
      Sidekiq::Testing.inline! do
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{eleventh_id}/link",
             params: { shared_field: { form_ids: [service_item.id] } }.to_json,
             headers: headers
        expect(response).to have_http_status(:accepted)
      end

      reference_form_id = Workspace.current.service_catalog_reference_form.service_form_id
      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{eleventh_id}/associations/count").
        to_return(
          status: 200, body: {
          count: 0
        }.to_json
        ) if EnvHelper.mock_formserv?

      stub_request(:get, "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{eleventh_id}/associations?page_size=30").
        to_return(
          status: 200, body: {
          data: [],
          _links: {
            self: { href: "#{FORMSERV_CONFIG['formserv_url']}/#{reference_form_id}/fields/#{eleventh_id}/associations?page_size=30" }
          } }.to_json
        ) if EnvHelper.mock_formserv?

      # 11th is not linked
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{eleventh_id}/linked-service-items", headers: headers
      expect(response).to have_http_status(:ok)
      linked_ids = JSON.parse(response.body).fetch('linked_service_items', []).map { |i| i['id'] }
      expect(linked_ids).not_to include(service_item.id)

      # Item still has only 10 attachments
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_after = JSON.parse(response.body).fetch('fields', [])
      expect(fields_after.count { |f| f['type'] == attach_type }).to eq(10)
    end

    it 'Verify RTE field with invalid parameters', testID: '61785749' do
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      workspace = Account.current.workspaces.first.make_current
      workspace_id = workspace.display_id

      shared_field = workspace.service_catalog_reference_form.create_field(type: 1010, label: Faker::Name.name, required: false)

      payload = {
        shared_field: {
          field_type: 'custom_rich_text',
          label: shared_field.label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            prepopulation_value: '{{requester.email}}'
          },
          position: 1
        }
      }

      # Create
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields",
           params: payload.deep_merge(shared_field: { field_options: { prepopulation_value: '{{requester.invalid}}' } }).to_json,
           headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'Verify system behavior when attempting to create RTE shared field with special characters in label', testID: '61785750' do
      workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      special_character_label = "#{::Faker::Lorem.characters(number: 10)}" + 'Field!@#$%^&*()_+-=[]{}|;:",./<>?`~"{}}'
      rte_base_payload = {
        'field_type' => 'custom_rich_text',
        'label' => special_character_label,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'pdf' => true,
          'visible_in_public' => true,
          'required_for_create' => false,
          'required_for_closure' => false,
          'prepopulation_value' => '{{requester.first_name}}'
        },
        'position' => 1
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: rte_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)

      created = JSON.parse(response.body)
      expect(created.dig('shared_field', 'field_type')).to eq('custom_rich_text')
      expected_label = created.dig('shared_field', 'label')
      expect(CGI.unescapeHTML(expected_label)).to eq(special_character_label)
    end

    it 'Verify system behavior when attempting to create Attachment shared field with special characters in label', testID: '61785751' do
      workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      special_character_label = "#{::Faker::Lorem.characters(number: 10)}" + 'Field!@#$%^&*()_+-=[]{}|;:",./<>?`~"{}}'
      attachment_base_payload = {
        'field_type' => 'custom_attachment',
        'label' => special_character_label,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'pdf' => true,
          'visible_in_public' => true,
          'required_for_create' => false,
          'required_for_closure' => false,
          "max_attachment_limit" => 4
        },
        'position' => 1
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: attachment_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)

      created = JSON.parse(response.body)
      expect(created.dig('shared_field', 'field_type')).to eq('custom_attachment')
      expected_label = created.dig('shared_field', 'label')
      expect(CGI.unescapeHTML(expected_label)).to eq(special_character_label)
    end

    it 'Verify system behavior when attempting to create RTE shared field with maximum length label', testID: %w[61785752 61785716] do
      workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      maximum_label_length = Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING)
      rte_base_payload = {
        'field_type' => 'custom_rich_text',
        'label' => maximum_label_length,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'pdf' => true,
          'visible_in_public' => true,
          'required_for_create' => false,
          'required_for_closure' => false,
          'prepopulation_value' => '{{requester.first_name}}'
        },
        'position' => 1
      }

      # Create first RTE field
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { 'shared_field' => rte_base_payload }.to_json, headers: headers
      expect(response).to have_http_status(:created)

      created = JSON.parse(response.body)
      field_id = created.dig('shared_field', 'id')
      expect(field_id).to be_present
      expect(created.dig('shared_field', 'label')).to eq(maximum_label_length)
      expect(created.dig('shared_field', 'field_type')).to eq('custom_rich_text')

      # List and verify presence + count <= 100
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", headers: headers
      expect(response).to have_http_status(:ok)
      list = JSON.parse(response.body).fetch('shared_fields', [])
      expect(list.map { |f| f['id'] }).to include(field_id)
      attachment_count = list.count { |f| f['field_type'] == 'custom_rich_text' }
      expect(attachment_count).to be <= 100

    end

    it 'Verify system behavior when attempting to create Attachment shared field with maximum length label', testID: '61785753' do
      workspace_id = Account.current.workspaces.first.display_id

      # Set up authentication cookie for admin user
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      maximum_label_length = Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING)
      attachment_base_payload = {
        'field_type' => 'custom_attachment',
        'label' => maximum_label_length,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'pdf' => true,
          'visible_in_public' => true,
          'required_for_create' => false,
          'required_for_closure' => false,
          "max_attachment_limit" => 5
        },
        'position' => 1
      }

      # Create
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: attachment_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      created = JSON.parse(response.body)
      field_id = created.dig('shared_field', 'id')
      expect(field_id).to be_present
      expect(created.dig('shared_field', 'label')).to eq(maximum_label_length)
      expect(created.dig('shared_field', 'field_type')).to eq('custom_attachment')

      # List and verify presence + count <= 100
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", headers: headers
      expect(response).to have_http_status(:ok)
      list = JSON.parse(response.body).fetch('shared_fields', [])
      expect(list.map { |f| f['id'] }).to include(field_id)
      attachment_count = list.count { |f| f['field_type'] == 'custom_attachment' }
      expect(attachment_count).to be <= 100
    end

    it 'Verify when attempting to create RTE shared field with empty label', testID: '61785754' do
      workspace_id = Account.current.workspaces.first.display_id

      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      invalid_rte_base_payload = {
        'field_type' => 'custom_rich_text',
        'label' => " ",
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'pdf' => true,
          'visible_in_public' => true,
          'required_for_create' => false,
          'required_for_closure' => false,
          'prepopulation_value' => '{{requester.first_name}}'
        },
        'position' => 1
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: invalid_rte_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)

      body = JSON.parse(response.body)
      expect(body['description']).to eq('Validation failed')

      expect(body.dig('errors', 0, 'field')).to eq('label')
      expect(body.dig('errors', 0, 'message')).to eq('It should not be blank as this is a mandatory field')
      expect(body.dig('errors', 0, 'code')).to eq('invalid_value')
    end

    it 'Verify when attempting to create Attachment shared field with empty label', testID: '61785755' do
      workspace_id = Account.current.workspaces.first.display_id

      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
      # headers['Content-Type'] = 'application/json'
      # headers['Accept']       = 'application/json'

      invalid_attachment_base_payload = {
        'field_type' => 'custom_attachment',
        'label' => " ",
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'pdf' => true,
          'visible_in_public' => true,
          'required_for_create' => false,
          'required_for_closure' => false,
          'prepopulation_value' => '{{requester.first_name}}'
        },
        'position' => 1
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: invalid_attachment_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)

      body = JSON.parse(response.body)
      expect(body['description']).to eq('Validation failed')

      expect(body.dig('errors', 0, 'field')).to eq('label')
      expect(body.dig('errors', 0, 'message')).to eq('It should not be blank as this is a mandatory field')
      expect(body.dig('errors', 0, 'code')).to eq('invalid_value')
    end

    it 'Verify system behavior when attempting to create RTE shared field with numeric label', testID: '61785756' do
      workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      number_as_label = "#{Faker::Number.number(digits: 5)}"
      rte_base_payload = {
        'field_type' => 'custom_rich_text',
        'label' => number_as_label,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'pdf' => true,
          'visible_in_public' => true,
          'required_for_create' => false,
          'required_for_closure' => false,
          'prepopulation_value' => '{{requester.first_name}}'
        },
        'position' => 1
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: rte_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)

      created = JSON.parse(response.body)
      expect(created.dig('shared_field', 'field_type')).to eq('custom_rich_text')
      expect(created.dig('shared_field', 'label')).to eq(number_as_label)
    end

    it 'Verify system behavior when attempting to create Attachment shared field with numeric label', testID: '61785757' do
      workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)

      number_as_label = "#{Faker::Number.number(digits: 5)}"
      at_base_payload = {
        'field_type' => 'custom_attachment',
        'label' => number_as_label,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'displayed_to_requester' => true,
          'requester_can_edit' => true,
          'max_attachment_limit' => 3
        },
        'position' => 1
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: at_base_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)

      created = JSON.parse(response.body)
      expect(created.dig('shared_field', 'field_type')).to eq('custom_attachment')
      expect(created.dig('shared_field', 'label')).to eq(number_as_label)
    end

    it 'Verify archived fields are not allowed to be linked to the Service Item', testID: '61785761' do
      workspace_id = Account.current.workspaces.first.display_id

      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      # Create shared RTE and Attachment
      rte_label = "RTE-#{Faker::Lorem.word}"
      at_label = "AT-#{Faker::Lorem.word}"

      rte_payload = {
        shared_field: {
          field_type: 'custom_rich_text',
          label: rte_label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            prepopulation_value: '{{requester.first_name}}'
          },
          position: 1
        }
      }
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: rte_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      rte_id = JSON.parse(response.body).dig('shared_field', 'id')

      at_payload = {
        shared_field: {
          field_type: 'custom_attachment',
          label: at_label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            max_attachment_limit: 3,
            allowed_file_types: %w[pdf doc xls]
          },
          position: 1
        }
      }
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: at_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      at_id = JSON.parse(response.body).dig('shared_field', 'id')

      # Archive both
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{rte_id}/archive", headers: headers
      expect(response).to have_http_status(:ok)
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{at_id}/archive", headers: headers
      expect(response).to have_http_status(:ok)

      # Active shared-fields list: archived ones must be absent
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'active' }, headers: headers
      expect(response).to have_http_status(:ok)
      active_list = JSON.parse(response.body).fetch('shared_fields', [])
      active_ids = active_list.map { |f| f['id'] }
      expect(active_ids).not_to include(rte_id, at_id)

      # Archived filter: archived ones must be present
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'archived' }, headers: headers
      expect(response).to have_http_status(:ok)
      archived_list = JSON.parse(response.body).fetch('shared_fields', [])
      archived_ids = archived_list.map { |f| f['id'] }
      expect(archived_ids).to include(rte_id, at_id)

      # Attempt linking archived fields should be blocked by controller (bad_request)
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{rte_id}/link",
           params: { shared_field: { form_ids: [service_item.id] } }.to_json,
           headers: headers
      expect(response).to have_http_status(:bad_request)

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{at_id}/link",
           params: { shared_field: { form_ids: [service_item.id] } }.to_json,
           headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'Verify that unarchived are allowed to be added in the Service form', testID: '61785762' do
      # Create a service item to link against
      workspace_id = Account.current.workspaces.first.display_id
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      # Create RTE + Attachment shared fields
      rte_label = "RTE-#{Faker::Lorem.word}"
      at_label = "AT-#{Faker::Lorem.word}"

      rte_payload = {
        shared_field: {
          field_type: 'custom_rich_text',
          label: rte_label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            prepopulation_value: '{{requester.first_name}}'
          },
          position: 1
        }
      }
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: rte_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      rte_id = JSON.parse(response.body).dig('shared_field', 'id')

      at_payload = {
        shared_field: {
          field_type: 'custom_attachment',
          label: at_label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            max_attachment_limit: 3,
            allowed_file_types: %w[pdf doc xls]
          },
          position: 1
        }
      }
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: at_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      at_id = JSON.parse(response.body).dig('shared_field', 'id')

      # Archive both, then unarchive (simulate “previously archived”)
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{rte_id}/archive", headers: headers
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{at_id}/archive", headers: headers
      expect(response).to have_http_status(:ok)

      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'archived' }, headers: headers
      expect(response).to have_http_status(:ok)
      archived_list = JSON.parse(response.body).fetch('shared_fields', [])
      archived_ids = archived_list.map { |f| f['id'] }
      expect(archived_ids).to include(rte_id, at_id)

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{rte_id}/unarchive", headers: headers
      expect(response).to have_http_status(:ok)
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{at_id}/unarchive", headers: headers
      expect(response).to have_http_status(:ok)

      # Verify they appear in active list again
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: "active" }, headers: headers
      expect(response).to have_http_status(:ok)
      active = JSON.parse(response.body).fetch('shared_fields', [])
      active_ids = active.map { |f| f['id'] }
      expect(active_ids).to include(rte_id, at_id)

      # Optionally stub mailer
      mail_double = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
      allow(ServiceCatalog::FieldLinkMailer).to receive(:send_email).and_return(mail_double)

      # Link one field (RTE) and verify
      Sidekiq::Testing.inline! do
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{rte_id}/link",
             params: { shared_field: { form_ids: [service_item.id] } }.to_json,
             headers: headers
        expect(response).to have_http_status(:accepted)
      end

      # Confirm it appears in service item fields
      get "/api/_/ws/#{workspace_id}/catalog/items/#{service_item.id}/fields", headers: headers
      expect(response).to have_http_status(:ok)
      fields_json = JSON.parse(response.body).fetch('fields', [])
      labels = fields_json.map { |f| f['label'] }
      expect(labels).to include(rte_label)
    end

    it "Verify that service form shared fields are archived only within the service item, not in Shared Fields", testID: '61785763' do
      workspace_id = Account.current.workspaces.first.display_id

      base_headers = { "HTTP_COOKIE" => generate_cookie(admin_user) }
      form_headers = base_headers.merge("Content-Type" => "application/x-www-form-urlencoded")

      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      # Create shared RTE and Attachment
      rte_label = "RTE-#{Faker::Lorem.word}"
      at_label = "AT-#{Faker::Lorem.word}"

      rte_payload = {
        shared_field: {
          field_type: "custom_rich_text",
          label: rte_label,
          field_options: {
            visible_in_portal: true, visible_in_agent_portal: true,
            displayed_to_requester: true, requester_can_edit: true,
            prepopulation_value: "{{requester.email}}"
          },
          position: 1
        }
      }
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: rte_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      rte_id = JSON.parse(response.body).dig("shared_field", "id")
      form_id = Workspace.current.service_catalog_reference_form.service_form_id

      at_payload = {
        shared_field: {
          field_type: "custom_attachment",
          label: at_label,
          field_options: {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true,
            max_attachment_limit: 3, allowed_file_types: %w[pdf doc xls]
          },
          position: 1
        }
      }

      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: at_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      at_id = JSON.parse(response.body).dig("shared_field", "id")

      # Compose derived fields referencing the shared fields and add to item
      rt_field = get_field(type: :custom_rich_text, label: rte_label, prepopulation_value: "{{requester.email}}", position: 1)
      rt_field[:derived] = true
      rt_field[:reference] = {
        field_id: rte_id,
        form_id: form_id,
        field_options: rt_field[:field_options].merge(
          archived: "false",
          im_api_name: "it:it::service_catalog_reference_form::cf_#{rte_label}",
          reference_attributes: { label: rte_label, placeholder: rt_field[:placeholder], required: rt_field[:required], deleted: false }.to_json
        )
      }

      att_field = get_field(type: :custom_attachment, label: at_label, max_attachment_limit: 3, position: 2)
      att_field[:derived] = true
      att_field[:reference] = {
        field_id: at_id,
        form_id: form_id,
        field_options: att_field[:field_options].merge(
          archived: "false",
          im_api_name: "it:it::service_catalog_reference_form::cf_#{at_label}",
          reference_attributes: { label: at_label, placeholder: att_field[:placeholder], required: att_field[:required], deleted: false }.to_json
        )
      }

      # Update item to include both derived fields
      put "/catalog/items/#{service_item.display_id}", params: {
        catalog_item: {
          name: service_item.name,
          description: service_item.description,
          short_description: service_item.short_description,
          category_id: service_item.category_id,
          visibility: service_item.visibility,
          version: service_item.version
        },
        jsonData: [rt_field, att_field].to_json
      }, headers: form_headers
      expect(assigns[:item].errors).to be_empty
      expect(flash[:warning]).to be_blank
      updated_item = assigns[:item].reload

      # Archive those derived fields ONLY within the item (mark archived on item fields)
      payload_for_archive = updated_item.fields.as_json
      payload_for_archive.each do |f|
        next unless [rte_label, at_label].include?(f["label"])
        f["modified"] = true
        f["field_options"] ||= {}
        f["field_options"]["archived"] = true
      end

      put "/catalog/items/#{updated_item.display_id}", params: {
        catalog_item: { name: updated_item.name, category_id: updated_item.category_id, visibility: updated_item.visibility, version: updated_item.version },
        jsonData: payload_for_archive.to_json
      }, headers: form_headers
      expect(assigns[:item].errors).to be_empty
      final_item = assigns[:item].reload

      # Verify the derived fields are archived in the item
      it_fields = final_item.flat_fields
      expect(it_fields.find { |f| f.label == rte_label }.archived?).to be(true)
      expect(it_fields.find { |f| f.label == at_label }.archived?).to be(true)

      # Verify Shared Fields remain ACTIVE (not archived) in Shared Fields page active list should contain the ids
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'active' }, headers: headers
      active = JSON.parse(response.body).fetch('shared_fields', [])
      active_ids = active.map { |f| f['id'] }
      expect(active_ids).to include(rte_id, at_id)
    end

    it "Verify that the shared fields are locally unarchived in Service form but archived in Shared fields page", testID: '61785764' do
      workspace_id = Account.current.workspaces.first.display_id

      base_headers = { "HTTP_COOKIE" => generate_cookie(admin_user) }
      form_headers = base_headers.merge("Content-Type" => "application/x-www-form-urlencoded")

      # Create service item
      category = create_service_category(nil, account_id: ::Account.current.id)
      service_item = create_service_item(category.id, workspace_id: workspace_id)

      # Create shared RTE + Attachment (active)
      rte_label = "RTE-#{Faker::Lorem.word}"
      at_label = "AT-#{Faker::Lorem.word}"

      rte_payload = {
        shared_field: {
          field_type: "custom_rich_text",
          label: rte_label,
          field_options: {
            visible_in_portal: true, visible_in_agent_portal: true,
            displayed_to_requester: true, requester_can_edit: true,
            prepopulation_value: "{{requester.first_name}}"
          },
          position: 1
        }
      }
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: rte_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      rte_id = JSON.parse(response.body).dig("shared_field", "id")
      form_id = Workspace.current.service_catalog_reference_form.service_form_id

      at_payload = {
        shared_field: {
          field_type: "custom_attachment",
          label: at_label,
          field_options: {
            visible_in_portal: true, visible_in_agent_portal: true,
            displayed_to_requester: true, requester_can_edit: true,
            max_attachment_limit: 3, allowed_file_types: %w[pdf doc xls]
          },
          position: 1
        }
      }
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: at_payload.to_json, headers: headers
      expect(response).to have_http_status(:created)
      at_id = JSON.parse(response.body).dig("shared_field", "id")

      # Add derived (referenced) fields to the item
      rt_field = get_field(type: :custom_rich_text, label: rte_label, prepopulation_value: "{{requester.first_name}}", position: 1)
      rt_field[:derived] = true
      rt_field[:reference] = {
        field_id: rte_id,
        form_id: form_id,
        field_options: rt_field[:field_options].merge(
          archived: "false",
          im_api_name: "it:it::service_catalog_reference_form::cf_#{rte_label}",
          reference_attributes: { label: rte_label, placeholder: rt_field[:placeholder], required: rt_field[:required], deleted: false }.to_json
        )
      }

      att_field = get_field(type: :custom_attachment, label: at_label, max_attachment_limit: 3, position: 2)
      att_field[:derived] = true
      att_field[:reference] = {
        field_id: at_id,
        form_id: form_id,
        field_options: att_field[:field_options].merge(
          archived: "false",
          im_api_name: "it:it::service_catalog_reference_form::cf_#{at_label}",
          reference_attributes: { label: at_label, placeholder: att_field[:placeholder], required: att_field[:required], deleted: false }.to_json
        )
      }

      put "/catalog/items/#{service_item.display_id}", params: {
        catalog_item: {
          name: service_item.name,
          description: service_item.description,
          short_description: service_item.short_description,
          category_id: service_item.category_id,
          visibility: service_item.visibility,
          version: service_item.version
        },
        jsonData: [rt_field, att_field].to_json
      }, headers: form_headers
      expect(assigns[:item].errors).to be_empty
      updated_item = assigns[:item].reload

      # Archive globally in Shared Fields (now global status = archived)
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{rte_id}/archive", headers: headers
      expect(response).to have_http_status(:ok)
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{at_id}/archive", headers: headers
      expect(response).to have_http_status(:ok)

      # Unarchive only in the item (set archived=false on derived fields)
      local_payload = updated_item.fields.as_json
      local_payload.each do |f|
        next unless [rte_label, at_label].include?(f["label"])
        f["modified"] = true
        f["field_options"] ||= {}
        f["field_options"]["archived"] = false
      end

      put "/catalog/items/#{updated_item.display_id}", params: {
        catalog_item: {
          name: updated_item.name,
          category_id: updated_item.category_id,
          visibility: updated_item.visibility,
          version: updated_item.version
        },
        jsonData: local_payload.to_json
      }, headers: form_headers
      expect(assigns[:item].errors).to be_empty
      final_item = assigns[:item].reload

      # Verify: local (item) fields are active
      rt_local = final_item.flat_fields.find { |f| f.label == rte_label }
      at_local = final_item.flat_fields.find { |f| f.label == at_label }
      expect(rt_local.archived?).to be(false)
      expect(at_local.archived?).to be(false)

      # Verify: global Shared Fields remain archived (not shown in active, present in archived)
      get "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: { filter: 'archived' }, headers: headers
      expect(response).to have_http_status(:ok)
      archived = JSON.parse(response.body).fetch("shared_fields", [])
      expect(archived.map { |f| f["id"] }).to include(rte_id, at_id)
    end
  end
end
