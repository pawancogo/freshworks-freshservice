# frozen_string_literal: true
require_relative '../../integration_spec_helper'

::RSpec.describe 'API Custom Objects - Service Catalog Shared Fields Integration', type: :request do
  include ::Itil::BoLegoHelper
  include ::Catalog::ItemHelper
  include ::Itil::BusinessObject::BoConstants

  before_all do
    @account = make_account_current
    @workspace = @account.workspaces.first
    @workspace.make_current
    @workspace_id = @workspace.display_id
    @admin_user = User.find_by(email: 'sample@freshservice.com')

    begin
      @account.features.business_object.create
    rescue
      # Ignore if feature already exists
    end

    begin
      @account.features.service_catalog.create
    rescue
      # Ignore if feature already exists
    end

    # Cleanup existing shared fields to prevent limit_reached errors
    begin
      reference_form = @workspace.service_catalog_reference_form
      if reference_form
        begin
          fields = reference_form.fields
          fields.each { |field| reference_form.delete_field(field.id) rescue nil }
        rescue
          # Ignore cleanup errors
        end
      end
    rescue
      # Ignore cleanup errors
    end
  end

  before do
    make_account_current
    @workspace.make_current

    allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(true)
    allow_any_instance_of(Account).to receive(:features_included?).with(:business_object).and_return(true)

    enable_flag(:itsm_custom_object_shared_fields)
    enable_flag(:itsm_sr_new_fields)
    Account.current.enable_support_v2
  end

  after do
    make_account_current
    clear_flag(:itsm_custom_object_shared_fields)
    clear_flag(:itsm_sr_new_fields)
    Account.current.disable_support_v2
  end

  after(:all) do
    begin
      make_account_current do |account|
        Itil::BusinessObject.delete_all
        disable_feature(:business_object) if account.features_included?(:business_object)
        disable_feature(:service_catalog) if account.features_included?(:service_catalog)
      end
    rescue
      # Ignore cleanup errors
    end
  end

  let(:admin_user) { @admin_user }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  def create_shared_field(suffix, field_type: 'custom_dropdown', choices: nil)
    test_headers = {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@admin_user),
      'HTTP_COOKIE' => generate_cookie(@admin_user)
    }

    default_choices = [
      { value: 'Option 1', position: 1 },
      { value: 'Option 2', position: 2 }
    ]

    payload = {
      shared_field: {
        field_type: field_type,
        label: "Test Shared Field #{suffix}",
        position: 1,
        choices: choices || default_choices,
        field_options: {
          visible_in_portal: true,
          visible_in_agent_portal: true
        }
      }
    }

    post "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields",
         params: payload.to_json,
         headers: test_headers

    expect(response).to have_http_status(:created)
    response_data = JSON.parse(response.body)['shared_field']
    deep_ostruct(response_data)
  end

  def shared_field_simple
    @shared_field_simple ||= begin
      unique_suffix = (Time.now.to_f * 1000000).to_i
      create_shared_field(unique_suffix)
    end
  end

  def shared_field_dependent
    @shared_field_dependent ||= begin
      unique_suffix = (Time.now.to_f * 1000000).to_i

      test_headers = {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(@admin_user),
        'HTTP_COOKIE' => generate_cookie(@admin_user)
      }

      payload = dependent_field_payload(unique_suffix)

      post "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields",
           params: payload.to_json,
           headers: test_headers

      expect(response).to have_http_status(:created)
      response_data = JSON.parse(response.body)['shared_field']
      deep_ostruct(response_data)
    end
  end

  def dependent_field_payload(suffix)
    {
      shared_field: {
        field_type: 'nested_field',
        label: "Test Dependent Field #{suffix}",
        position: 2,
        field_options: {
          visible_in_portal: true,
          visible_in_agent_portal: true,
          dependent: true
        },
        choices: [{ value: 'Level1 Opt1', position: 1, dependent_ids: { choice: [] } }],
        fields: [
          {
            label: 'Level 2',
            field_type: 'custom_dropdown',
            position: 1,
            choices: [{ value: 'Level2 Opt1', position: 1, dependent_ids: { choice: [] } }],
            fields: []
          }
        ]
      }
    }
  end

  def deep_ostruct(obj)
    case obj
    when Hash
      OpenStruct.new(obj.transform_values { |v| deep_ostruct(v) })
    when Array
      obj.map { |item| deep_ostruct(item) }
    else
      obj
    end
  end

  def create_business_object_with_shared_field(title, shared_field_id, shared_field_label)
    headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))

    bo_payload = {
      'business_object' => {
        'title' => title,
        'description' => 'Test BO with shared field',
        'fields' => [
          {
            'label' => shared_field_label,
            'name' => 'shared_dropdown_field',
            'type' => 'AUTO_COMPLETE',
            'required' => false,
            'field_options' => {
              'source_id' => '6',
              'field_type' => '2',
              'field_id' => shared_field_id
            },
            'position' => 1
          }
        ]
      }
    }

    post "/api/_/business_objects?workspace_id=#{@workspace_id}",
         params: bo_payload.to_json,
         headers: headers_with_cookie

    expect(response).to have_http_status(:created)
    json = JSON.parse(response.body)
    bo_id = json.dig('business_objects', 'id') || json['id']
    Itil::BusinessObject.find(bo_id)
  end

  context 'Direct Custom Object Integration with Shared Fields' do
    describe 'Case 1: Create Custom Object with shared field', testID: 'CO-SF-001' do
      it 'successfully creates a custom object with shared field reference' do
        simple_field = shared_field_simple
        make_account_current
        @workspace.make_current

        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))
        unique_title = "Test Custom Object #{Faker::Alphanumeric.alphanumeric(number: 6)}"

        bo_payload = {
          'business_object' => {
            'title' => unique_title,
            'description' => 'Test BO with shared field',
            'fields' => [
              {
                'label' => 'Shared Dropdown',
                'name' => 'shared_dropdown_field',
                'type' => 'AUTO_COMPLETE',
                'required' => false,
                'field_options' => {
                  'source_id' => '6',
                  'field_type' => '2',
                  'field_id' => simple_field.id
                },
                'position' => 1
              }
            ]
          }
        }

        post "/api/_/business_objects?workspace_id=#{@workspace_id}",
             params: bo_payload.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:created)
        bo_json = JSON.parse(response.body)
        bo_id = bo_json.dig('business_objects', 'id') || bo_json['id']
        expect(bo_id).to be_present
      end
    end

    describe 'Case 2: Create Custom Object with multiple fields', testID: 'CO-SF-002' do
      it 'successfully creates a custom object with both regular and shared fields' do
        simple_field = shared_field_simple
        make_account_current
        @workspace.make_current

        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))
        unique_title = "Test BO Multi-Field #{Faker::Alphanumeric.alphanumeric(number: 6)}"

        bo_payload = {
          'business_object' => {
            'title' => unique_title,
            'description' => 'Test BO with mixed field types',
            'fields' => [
              {
                'label' => 'Regular Text Field',
                'name' => 'regular_text',
                'type' => 'TEXT',
                'required' => false,
                'field_options' => {},
                'position' => 1
              },
              {
                'label' => 'Shared Dropdown Field',
                'name' => 'shared_dropdown_field',
                'type' => 'AUTO_COMPLETE',
                'required' => false,
                'field_options' => {
                  'source_id' => '6',
                  'field_type' => '2',
                  'field_id' => simple_field.id
                },
                'position' => 2
              }
            ]
          }
        }

        post "/api/_/business_objects?workspace_id=#{@workspace_id}",
             params: bo_payload.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:created)
      end
    end

    describe 'Case 3: Dependent shared fields', testID: 'CO-SF-010' do
      it 'returns dependent fields with nested structure in API' do
        dependent_field = shared_field_dependent
        make_account_current
        @workspace.make_current

        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))

        get "/api/_/business_objects/list_fields?workspace_id=#{@workspace_id}",
            headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)

        shared_fields_source = json['dropdown'].find { |s| s['name'] == 'service_catalog_shared_fields' }

        if shared_fields_source
          dependent_field_data = shared_fields_source['fields'].find { |f| f['id'] == dependent_field.id }
          expect(dependent_field_data).to be_present
          expect(dependent_field_data['is_dependent_field']).to eq(true)
        end
      end
    end

    describe 'Case 4: Create and fetch BO record with shared field', testID: 'CO-SF-004' do
      it 'successfully creates and retrieves record with shared field value' do
        bo = create_business_object_with_shared_field(
          'BO With Shared Data',
          shared_field_simple.id,
          'Test Shared Field'
        )

        bo_field = bo.lego_fields.find do |field|
          field.field_options&.dig('field_id') == shared_field_simple.id
        end

        expect(bo_field).to be_present
        field_name = bo_field.name

        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))
        choice_id = shared_field_simple.choices.first.id

        record_payload = {
          'data' => {
            'bo_display_id' => nil,
            field_name => choice_id
          }
        }

        post "/api/_/ws/#{@workspace_id}/custom_objects/#{bo.id}/add_record",
             params: record_payload.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        record_json = JSON.parse(response.body)
        record_data = record_json['business_object']
        field_data = record_data['data']
        saved_value = field_data[field_name]

        expect(saved_value).to eq(choice_id)
      end
    end

    describe 'Case 5: Feature flag disabled prevents BO creation', testID: 'CO-SF-011' do
      it 'returns error when creating BO with shared fields while flag is off' do
        clear_flag(:itsm_custom_object_shared_fields)

        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))

        bo_payload = {
          'business_object' => {
            'title' => 'BO Should Fail',
            'fields' => [
              {
                'label' => 'Shared Field',
                'name' => 'shared_dropdown_field',
                'field_type' => 'dropdown',
                'required' => false,
                'field_options' => {
                  'source_id' => '6',
                  'field_id' => shared_field_simple.id,
                  'field_type' => '2'  # FIELD_OPTIONS_FIELD_TYPE[:drop_down] = 2
                },
                'position' => 1
              }
            ]
          }
        }

        post "/api/_/business_objects?workspace_id=#{@workspace_id}",
             params: bo_payload.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:bad_request)

        make_account_current
        @workspace.make_current
        enable_flag(:itsm_custom_object_shared_fields)
      end
    end

    describe 'Case 6: Feature flag disabled allows existing fields to work', testID: 'CO-SF-012' do
      it 'allows records to be created for existing BOs when flag is off' do
        allow_any_instance_of(Itil::BusinessObject).to receive(:populate_lego_field_api_names).and_return(true)

        lego_records = {}
        allow_any_instance_of(Lego::LegoRecord).to receive(:save) do |record|
          unless record.id
            new_id = SecureRandom.alphanumeric(6)
            record.instance_variable_set(:@id, new_id)
            lego_records[new_id] = record
          end
          true
        end
        allow(Lego::LegoRecord).to receive(:find) { |record_id, _entity_id| lego_records[record_id] }

        bo = create_business_object_with_shared_field(
          'BO Created With Flag',
          shared_field_simple.id,
          'Test Shared Field'
        )

        make_account_current
        @workspace.make_current
        clear_flag(:itsm_custom_object_shared_fields)

        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))
        choice_id = shared_field_simple.choices.first.id

        record_payload = {
          'data' => {
            'bo_display_id' => nil,
            'shared_dropdown_field' => choice_id
          }
        }

        post "/api/_/ws/#{@workspace_id}/custom_objects/#{bo.id}/add_record",
             params: record_payload.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:ok)

        make_account_current
        @workspace.make_current
        enable_flag(:itsm_custom_object_shared_fields)
      end
    end

    describe 'Case 7: Feature flag disabled hides shared fields', testID: 'CO-SF-013' do
      it 'excludes service_catalog_shared_fields from dropdown sources list' do
        clear_flag(:itsm_custom_object_shared_fields)

        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))

        get "/api/_/business_objects/list_fields?workspace_id=#{@workspace_id}",
            headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)

        shared_fields_source = json['dropdown'].find { |s| s['name'] == 'service_catalog_shared_fields' }
        expect(shared_fields_source).to be_nil

        make_account_current
        @workspace.make_current
        enable_flag(:itsm_custom_object_shared_fields)
      end
    end

    describe 'Case 8: Update BO record with shared field value', testID: 'CO-SF-005' do
      it 'successfully updates record with new shared field value' do
        allow_any_instance_of(Itil::BusinessObject).to receive(:populate_lego_field_api_names).and_return(true)

        lego_records = {}
        allow_any_instance_of(Lego::LegoRecord).to receive(:save) do |record|
          unless record.id
            new_id = SecureRandom.alphanumeric(6)
            record.instance_variable_set(:@id, new_id)
            lego_records[new_id] = record
          end
          true
        end
        allow(Lego::LegoRecord).to receive(:find) { |record_id, _entity_id| lego_records[record_id] }

        bo = create_business_object_with_shared_field(
          'BO For Update',
          shared_field_simple.id,
          'Test Shared Field'
        )

        bo_field = bo.lego_fields.find do |field|
          field.field_options&.dig('field_id') == shared_field_simple.id
        end
        field_name = bo_field.name

        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))
        choice1_id = shared_field_simple.choices.first.id

        record_payload = {
          'data' => {
            'bo_display_id' => nil,
            field_name => choice1_id
          }
        }

        post "/api/_/ws/#{@workspace_id}/custom_objects/#{bo.id}/add_record",
             params: record_payload.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        record_json = JSON.parse(response.body)
        record_data = record_json['business_object']
        record_id = record_data['id']

        make_account_current
        @workspace.make_current

        choice2_id = shared_field_simple.choices.last.id
        current_data = record_data['data']
        system_fields = %w[bo_created_at bo_updated_at bo_created_by bo_updated_by]
        editable_data = current_data.reject { |key, _| system_fields.include?(key) }
        editable_data[field_name] = choice2_id

        update_payload = {
          'business_object' => {
            'id' => record_id,
            'data' => editable_data
          }
        }

        post "/api/_/ws/#{@workspace_id}/custom_objects/#{bo.id}/update_record",
             params: update_payload.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        updated_json = JSON.parse(response.body)
        updated_data = updated_json['business_object']['data']
        expect(updated_data[field_name]).to eq(choice2_id)
      end
    end

    describe 'Case 9: Delete BO with shared fields', testID: 'CO-SF-DELETE-BO' do
      it 'successfully deletes a custom object that includes shared fields' do
        allow_any_instance_of(Itil::BusinessObject).to receive(:populate_lego_field_api_names).and_return(true)

        bo = create_business_object_with_shared_field(
          'BO To Delete',
          shared_field_simple.id,
          'Test Shared Field'
        )

        bo_id = bo.id
        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))

        delete "/api/_/business_objects/#{bo_id}?workspace_id=#{@workspace_id}",
               headers: headers_with_cookie

        expect(response).to have_http_status(:no_content)
        expect { Itil::BusinessObject.find(bo_id) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    describe 'Case 10: Handle deleted shared fields', testID: 'CO-SF-006' do
      it 'removes deleted field from list_fields endpoint' do
        make_account_current
        @workspace.make_current
        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))

        # Step 1: Create a shared field
        shared_field_payload = {
          'shared_field' => {
            'field_type' => 'custom_dropdown',
            'label' => "Deletable Field #{Time.now.to_i}",
            'position' => 1,
            'choices' => [
              { 'value' => 'Option 1', 'position' => 1 },
              { 'value' => 'Option 2', 'position' => 2 }
            ],
            'field_options' => {
              'visible_in_portal' => true
            }
          }
        }

        post "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields",
             params: shared_field_payload.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:created)
        shared_field_response = JSON.parse(response.body)
        shared_field_id = shared_field_response['shared_field']['id']

        # Step 2: Verify field appears in list_fields before deletion
        get "/api/_/business_objects/list_fields?workspace_id=#{@workspace_id}",
            headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        shared_fields_source = json['dropdown']&.find { |s| s['name'] == 'service_catalog_shared_fields' }
        expect(shared_fields_source).to be_present
        field_before_delete = shared_fields_source['fields'].find { |f| f['id'] == shared_field_id }
        expect(field_before_delete).to be_present

        # Step 3: Delete the shared field
        delete "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields/#{shared_field_id}",
               headers: headers_with_cookie

        expect(response).to have_http_status(:no_content)

        # Step 4: Verify deleted field is removed from list_fields
        get "/api/_/business_objects/list_fields?workspace_id=#{@workspace_id}",
            headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        shared_fields_source = json['dropdown']&.find { |s| s['name'] == 'service_catalog_shared_fields' }
        field_after_delete = shared_fields_source&.dig('fields')&.find { |f| f['id'] == shared_field_id }
        expect(field_after_delete).to be_nil
      end
    end

    describe 'Case 11: Handle archived shared fields', testID: 'CO-SF-007' do
      it 'filters out archived field from list_fields endpoint' do
        make_account_current
        @workspace.make_current
        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))

        # Step 1: Create a shared field
        shared_field_payload = {
          'shared_field' => {
            'field_type' => 'custom_dropdown',
            'label' => "Archivable Field #{Time.now.to_i}",
            'position' => 1,
            'choices' => [
              { 'value' => 'Choice A', 'position' => 1 },
              { 'value' => 'Choice B', 'position' => 2 }
            ],
            'field_options' => {
              'visible_in_portal' => true
            }
          }
        }

        post "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields",
             params: shared_field_payload.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:created)
        shared_field_response = JSON.parse(response.body)
        shared_field_id = shared_field_response['shared_field']['id']

        # Step 2: Verify field appears in list_fields before archiving
        get "/api/_/business_objects/list_fields?workspace_id=#{@workspace_id}",
            headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        shared_fields_source = json['dropdown']&.find { |s| s['name'] == 'service_catalog_shared_fields' }
        expect(shared_fields_source).to be_present
        field_before_archive = shared_fields_source['fields'].find { |f| f['id'] == shared_field_id }
        expect(field_before_archive).to be_present

        # Step 3: Archive the shared field
        post "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields/#{shared_field_id}/archive",
             params: {}.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        archived_response = JSON.parse(response.body)
        expect(archived_response.dig('shared_field', 'field_options', 'archived')).to eq('true')

        # Step 4: Verify archived field is filtered out from list_fields (filter: active)
        get "/api/_/business_objects/list_fields?workspace_id=#{@workspace_id}",
            headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        shared_fields_source = json['dropdown']&.find { |s| s['name'] == 'service_catalog_shared_fields' }
        field_after_archive = shared_fields_source&.dig('fields')&.find { |f| f['id'] == shared_field_id }
        expect(field_after_archive).to be_nil
      end
    end

    describe 'Case 12: Destroy archived shared field (field_scoper in destroy)', testID: '61806093' do
      it 'allows destroying an archived shared field via DELETE' do
        make_account_current
        @workspace.make_current
        headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))

        # Step 1: Create a shared field
        shared_field_payload = {
          'shared_field' => {
            'field_type' => 'custom_dropdown',
            'label' => "Archived field to destroy #{Time.now.to_i}",
            'position' => 1,
            'choices' => [
              { 'value' => 'Choice A', 'position' => 1 },
              { 'value' => 'Choice B', 'position' => 2 }
            ],
            'field_options' => {
              'visible_in_portal' => true
            }
          }
        }

        post "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields",
             params: shared_field_payload.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:created)
        shared_field_response = JSON.parse(response.body)
        shared_field_id = shared_field_response['shared_field']['id']

        # Step 2: Archive the shared field
        post "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields/#{shared_field_id}/archive",
             params: {}.to_json,
             headers: headers_with_cookie

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body).dig('shared_field', 'field_options', 'archived')).to eq('true')

        # Step 3: Destroy the archived field (field_scoper in destroy_fields includes archived, so destroy succeeds)
        delete "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields/#{shared_field_id}",
               headers: headers_with_cookie

        expect(response).to have_http_status(:no_content)

        # Step 4: Verify field is gone via shared-fields GET (show)
        get "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields/#{shared_field_id}",
            headers: headers_with_cookie

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
