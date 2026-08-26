# frozen_string_literal: true

require_relative '../../../integration_spec_helper'
# Integration test for the Service Catalog Items API endpoint
# Tests the GET /ws/2/catalog/items endpoint with different user roles
# to verify proper access control and response handling
::RSpec.describe 'RTE fields feature Downgrade Integration', type: :request do
  include ::Catalog::ItemHelper
  # Test data setup
  let(:agent_user) { create(:user_agent) } # Regular agent user with limited permissions
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') } # Admin user with full access
  # HTTP headers for API requests
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }

  let(:category) { create_service_category(nil, account_id: ::Account.current.id) }

  # Setup method that runs before each test
  before do
    # Set the current account context for the test
    make_account_current
  end

  describe 'Account Downgrade to Growth Plan' do
    context 'when rte_fields feature is enabled and plan downgraded' do
      before do
        make_account_current
        Account.current.clear_account_features_cache
        Account.current.features.reload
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

      it 'archives custom RTE fields', testID: '61803088' do
        allow_any_instance_of(::Account).to receive(:features_included?).with(anything).and_call_original
        form_headers = {
          'HTTP_COOKIE' => generate_cookie(admin_user),
          'Content-Type' => 'application/x-www-form-urlencoded'
        }

        # 1. SETUP:
        # Create custom RTE fields
        custom_rte_label = "Custom RTE #{Time.now.to_i}"
        rt_field = get_field({label: custom_rte_label, type: :custom_rich_text})
        post '/catalog/items', params: {
          catalog_item: {
            name: ::Faker::Lorem.characters(number: 30),
            description: ::Faker::Lorem.paragraph(sentence_count: 3),
            short_description: ::Faker::Lorem.sentence(word_count: 3),
            category_id: category.id,
            visibility: visibility
          },
          jsonData: [rt_field].to_json
        }, headers: form_headers
        make_account_current
        service_item = assigns[:item]
        rich_text_field = service_item.flat_fields.find { |field| field.type_as_token == 'rich_text' }
        expect(rich_text_field.label).to eq(custom_rte_label)
        custom_field_id = rich_text_field.id

        # 2. TRIGGER DOWNGRADE
        allow_any_instance_of(::Account).to receive(:features_included?).with(:rte_fields).and_return(false)

        # Run the worker inline to process archival
        make_account_current
        Sidekiq::Testing.inline! do
          Catalog::RteDowngradeWorker.new.perform
        end

        # 3. VERIFY ARCHIVAL
        # Verify custom RTE field is archived
        make_account_current
        reloaded_item = Catalog::Item.find_by(id: service_item.id)
        archived_custom_field = reloaded_item.flat_fields.find { |f| f.id == custom_field_id }
        expect(archived_custom_field.field_options[:archived]).to eq('true')
      end

      it 'create NEW custom RTE field after downgrade', testID: '' do
        allow_any_instance_of(::Account).to receive(:features_included?).with(anything).and_call_original
        form_headers = {
          'HTTP_COOKIE' => generate_cookie(admin_user),
          'Content-Type' => 'application/x-www-form-urlencoded'
        }

        # 2. TRIGGER DOWNGRADE
        allow_any_instance_of(::Account).to receive(:features_included?).with(:rte_fields).and_return(false)

        # Run the worker inline to process archival
        make_account_current
        Sidekiq::Testing.inline! do
          Catalog::RteDowngradeWorker.new.perform
        end

        # Attempt to create NEW Shared RTE field (Should Fail)
        make_account_current
        new_custom_field_label = "New Custom RTE #{Time.now.to_i}"
        new_field = get_field(label: new_custom_field_label, type: :custom_rich_text)
        service_item = create_service_item(category.id)
        make_account_current
        post '/catalog/items', params: {
          catalog_item: {
            name: service_item.name,
            description: service_item.description,
            short_description: service_item.short_description,
            category_id: service_item.category_id,
            visibility: service_item.visibility,
          },
          jsonData: [new_field].to_json
        }, headers: form_headers
        make_account_current
        expect(flash[:warning]).to include('We are unable to save your change(s) as field type is invalid')
      end

      it 'create NEW shared RTE field after downgrade', testID: '' do
        allow_any_instance_of(::Account).to receive(:features_included?).with(anything).and_call_original
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        # 2. TRIGGER DOWNGRADE
        allow_any_instance_of(::Account).to receive(:features_included?).with(:rte_fields).and_return(false)

        # Run the worker inline to process archival
        make_account_current
        Sidekiq::Testing.inline! do
          Catalog::RteDowngradeWorker.new.perform
        end

        make_account_current
        new_shared_field_label = "New Shared RTE #{Time.now.to_i}"
        rte_field = {
          'field_type' => 'custom_rich_text',
          'label' => new_shared_field_label,
          'field_options' => {
            'visible_in_portal' => true,
            'visible_in_agent_portal' => true,
            'displayed_to_requester' => true,
            'requester_can_edit' => true,
            'prepopulation_value' => '{{requester.first_name}}'
          },
          'position' => 1
        }
        workspace_id = Account.current.workspaces.first.id

        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: {
          'shared_field' => rte_field }.to_json, headers: headers
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['description']).to eq('Validation failed')
        error_response = parsed_response['errors'].first
        expect(error_response['code']).to eq('invalid_value')
        expect(error_response['message']).to include('It should be one of these values: ')
      end

      it 'unarchive archived custom RTE fields', testID: '61803113' do
        allow_any_instance_of(::Account).to receive(:features_included?).with(anything).and_call_original
        form_headers = {
          'HTTP_COOKIE' => generate_cookie(admin_user),
          'Content-Type' => 'application/x-www-form-urlencoded'
        }

        service_item = create_service_item_with_rte_field(category.id)
        make_account_current

        # TRIGGER DOWNGRADE
        allow_any_instance_of(::Account).to receive(:features_included?).with(:rte_fields).and_return(false)

        # Run the worker inline to process archival
        make_account_current
        Sidekiq::Testing.inline! do
          Catalog::RteDowngradeWorker.new.perform
        end

        update_payload = service_item.fields.as_json
        field_to_update = update_payload.first
        field_to_update['modified'] = true

        # Set the archived option to false to trigger the "unarchive" logic
        field_to_update['field_options'] ||= {}
        field_to_update['field_options']['archived'] = false
        service_item.reload

        # Attempt to modify archived RTE field (Should Fail)
        put "/catalog/items/#{service_item.display_id}", params: {
          catalog_item: {
            name: service_item.name,
            description: service_item.description,
            short_description: service_item.short_description,
            category_id: service_item.category_id,
            visibility: service_item.visibility,
            version: service_item.version
          },
          jsonData: update_payload.to_json
        }, headers: form_headers
        expect(flash[:warning]).to eq(I18n.t('catalog.category.item.rte_field_unarchive_blocked'))
      end

      it 'unarchive archived shared RTE fields', testID: '' do
        allow_any_instance_of(::Account).to receive(:features_included?).with(anything).and_call_original
        request_headers = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))
        workspace_id = Account.current.workspaces.first.id

        # # Attempt to unarchive archived Shared RTE field (Should Fail)
        rte_field = {
          'field_type' => 'custom_rich_text',
          'label' => "Unarchive shared RTE #{Time.now.to_i}",
          'field_options' => {
            'visible_in_portal' => true,
            'visible_in_agent_portal' => true,
            'displayed_to_requester' => true,
            'requester_can_edit' => true,
            'prepopulation_value' => '{{requester.first_name}}'
          },
          'position' => 1
        }
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields",
             params: { 'shared_field' => rte_field }.to_json, headers: request_headers
        expect(response).to have_http_status(:created), response.body
        parsed_response = JSON.parse(response.body)
        shared_field_id = parsed_response.dig('shared_field', 'id')

        # 2. TRIGGER DOWNGRADE
        allow_any_instance_of(::Account).to receive(:features_included?).with(:rte_fields).and_return(false)

        # Run the worker inline to process archival
        make_account_current
        Sidekiq::Testing.inline! do
          Catalog::RteDowngradeWorker.new.perform
        end

        make_account_current
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/unarchive", headers: request_headers
        expect(response).to have_http_status(:bad_request)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response['description']).to eq('Validation failed')
        error_response = parsed_response['errors'].first
        expect(error_response['code']).to eq('feature_not_supported')
        expect(error_response['message']).to eq('Rich text Editor fields cannot be restored as the feature is not available in your current plan.')
      end

      it 'archives shared RTE fields', testID: '61803094' do
        allow_any_instance_of(::Account).to receive(:features_included?).with(anything).and_call_original
        request_headers = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))

        # 1. Create RTE shared field
        label = "Archive shared RTE #{Time.now.to_i}"
        rte_payload = {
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
        workspace_id = Account.current.workspaces.first.id

        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields",
             params: { 'shared_field' => rte_payload }.to_json, headers: request_headers
        expect(response).to have_http_status(:created), response.body
        shared_field_id = JSON.parse(response.body).dig('shared_field', 'id')

        # 2. TRIGGER DOWNGRADE
        allow_any_instance_of(::Account).to receive(:features_included?).with(:rte_fields).and_return(false)

        # Run the worker inline to process archival
        make_account_current
        Sidekiq::Testing.inline! do
          Catalog::RteDowngradeWorker.new.perform
        end

        # 3. VERIFY ARCHIVAL
        # Verify shared RTE field is archived
        reference_form = Account.current.workspaces.first.service_catalog_reference_form
        archived_shared_field = reference_form.flat_fields.find { |f| f.id == shared_field_id }
        expect(archived_shared_field.field_options[:archived]).to eq('true')
      end
    end
  end
end
