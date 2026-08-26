# frozen_string_literal: true

require 'spec_helper'
RSpec.describe WorkspaceFormFieldsController, type: :controller, v2_controller: true do
  include FormFieldTestHelper
  include ControllerTestHelper

  before do
    setup
    stub_private_api
    workspace_form_setup
  end

  def field_class_name
    :workspace_form_field
  end

  def request_params
    { version: '_', format: :json }
  end

  def workspace_form_setup
    @account.workspace_form.destroy if @account.workspace_form
    workspace_form = @account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
    workspace_form.save!
  end

  context 'when account mode is msp', account_mode: :msp do
    it 'index workspace default fields' do
      get(:index, **controller_params)
      assert_response(200)
      response = JSON.parse(@response.body)
      expect(FormService::ClientFields.get_default_fields.map { |x| x[:name] }).to(
        eq(response['workspace_form_fields'].map { |x| x['name'] })
      )
    end

    it 'index workspace fields for non-admin user' do
      allow(controller).to receive(:ember_source?).and_return(true)
      test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id)
      login_as(test_user)
      stub_private_api
      get(:index, **controller_params)
      assert_response(200)
    end

    it 'index workspace fields for non-admin user2' do
      allow(controller).to receive(:ember_source?).and_return(false)
      test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id)
      login_as(test_user)
      stub_private_api
      get(:index, **controller_params)
      assert_response(403)
    end

    it 'index workspace fields for non-admin user3' do
      allow(controller).to receive(:ember_source?).and_return(true)
      test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id)
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      login_as(test_user)
      stub_private_api
      get(:index, **controller_params)
      assert_response(403)
    end

    it 'update workspace fields for non-admin user should fail' do
      allow(controller).to receive(:ember_source?).and_return(true)
      test_user = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id)
      login_as(test_user)
      stub_private_api
      all_fields = workspace_fields
      all_fields[0][:fields].detect { |x| x[:name] == 'description' }[:required] = true
      put(:update, **construct_params(workspace_form_field: all_fields.to_json))
      assert_response(403)
    end

    it 'update workspace default fields' do
      all_fields = workspace_fields
      all_fields[0][:fields].detect { |x| x[:name] == 'description' }.merge!(required: true)
      put(:update, **construct_params(workspace_form_field: all_fields.to_json))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      updated_field = updated_response['workspace_form_fields'][0]['fields'].detect { |x| x['name'] == 'description' }
      expect(true).to(eq(updated_field['required']))
    end

    it 'create custom field' do
      create_opts = { label: Faker::Name.name, position: workspace_fields.length, type: 1004, required: true }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, **construct_params(custom_field_hash))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      new_field = updated_response['workspace_form_fields'].detect { |x| x['label'] == create_opts[:label] }
      expect(true).to(eq(new_field.present?))
      expect(create_opts[:type]).to(eq(new_field['type']))
      expect(create_opts[:required]).to(eq(new_field['required']))
    end

    it 'should calculate field count when index is loaded with custom fields' do
      Current.private_api = true
      allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
      create_custom_field(:string)
      get(:index, **controller_params)
      assert_response(200)
      response = JSON.parse(@response.body)
      expect(response['meta']['field_limit_by_type'].present?).to be true
    ensure
      set_public_api
    end

    it 'update custom field' do
      create_opts = { label: Faker::Name.name, position: workspace_fields.length, type: 1004 }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, **construct_params(custom_field_hash))
      assert_response(200)

      all_fields = workspace_fields
      update_opts = { label: Faker::Name.name, position: 1, required: true }
      all_fields.detect { |x| x[:label] == create_opts[:label] }.merge!(update_opts)
      put(:update, **construct_params(workspace_form_field: all_fields.to_json))
      assert_response(200)

      updated_response = JSON.parse(@response.body)
      updated_field = updated_response['workspace_form_fields'].detect { |x| x['label'] == update_opts[:label] }
      expect(true).to(eq(updated_field['required']))
      expect(1).to(eq(updated_field['position']))
    end

    it 'delete custom field' do
      allow(SidekiqWorker).to receive(:enqueue)
      create_opts = { label: Faker::Name.name, position: workspace_fields.length, type: 1004 }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, **construct_params(custom_field_hash))
      assert_response(200)

      all_fields = workspace_fields
      all_fields.detect { |x| x[:label] == create_opts[:label] }.merge!(deleted: true)
      put(:update, **construct_params(workspace_form_field: all_fields.to_json))
      assert_response(200)

      updated_response = JSON.parse(@response.body)
      deleted_field = updated_response['workspace_form_fields'].detect { |x| x['label'] == create_opts[:label] }
      expect(SidekiqWorker).to have_received(:enqueue).with(FormservFields::NullifyFormservFieldValue, anything)
      expect(true).to(eq(deleted_field['deleted']))
    end

    it 'uses the public_api view when private_api? is false' do
      stub_public_api
      get(:index, **controller_params[:params])
      expect(response).to have_http_status(:ok)
    end

    context 'when updating workspace form fields' do
      it 'handles invalid JSON in params' do
        invalid_json = '{"invalid": json'
        put(:update, **construct_params(workspace_form_field: invalid_json))
        assert_response(400)
      end

      it 'handles general form errors without specific field errors' do
        allow_any_instance_of(WorkspaceForm).to receive(:update).and_return(false)
        allow_any_instance_of(WorkspaceForm).to receive(:errors).and_return(
          double(messages: { save: [{ developerMessage: 'Generic error' }] })
        )

        put(:update, **construct_params(workspace_form_field: [].to_json))
        assert_response(400)
      end
    end

    context 'when the field is a dropdown' do
      # validate `choices_id_to_value` and `choices_value_to_id` are correct for a dropdown field
      it 'should return the correct choices_id_to_value and choices_value_to_id' do
        dropdown_field = form.fields[0].fields.find { |f| f.type == 1003 }
        expect(dropdown_field.choices_id_to_value).to eq(dropdown_field.choices_value_to_id.invert)
      end
    end

    context 'when field name has multiple segments' do
      it 'returns the name without the last segment' do
        form.fields[0].fields[0].name = 'updated_at'
        expect(form.fields[0].fields[0].field_display_name).to eq('updated_at')
      end
    end

    describe 'duplicate field error handling' do
      context 'when attempting to create a duplicate default field' do
        it 'returns default_field_update_error message' do
          # Get a default field and try to create another with the same name
          all_fields = workspace_fields
          default_field = all_fields[0][:fields].first
          default_field_label = default_field[:label]

          # Mock the form service to return a duplicate error for default field
          allow_any_instance_of(WorkspaceForm).to receive(:update).and_return(false)
          allow_any_instance_of(WorkspaceForm).to receive(:errors).and_return(
            double(messages: {
              fields: [
                {
                  status: 400,
                  code: 1015,
                  message: 'Multiple Fields with same attribute cannot be created',
                  link: '',
                  developerMessage: "attribute 'name' : '#{default_field_label}' already exists"
                }
              ]
            })
          )

          put(:update, **construct_params(workspace_form_field: all_fields.to_json))

          expect(response).to have_http_status(:bad_request)
          error_message = parsed_response.dig('message', 'error_msg')&.first

          # Should use the default_field_update_error translation
          expect(error_message).to eq(I18n.t('js_translations.employee_onboarding.errors.default_field_update_error', field_name: default_field_label))
        end
      end

      context 'when attempting to create a duplicate custom field' do
        let(:custom_field_label) { 'Unique Custom Field' }
        let(:custom_field_name) { 'cf_unique_custom_field' }

        before do
          # Create a custom field first
          create_opts = { label: custom_field_label, position: workspace_fields.length, type: 1004 }
          custom_field_hash = get_a_custom_field(create_opts)
          put(:update, **construct_params(custom_field_hash))
          expect(response).to have_http_status(:ok)
        end

        it 'returns name_already_exists error message with field label' do
          all_fields = workspace_fields
          custom_field = form.fields.detect { |f| f.label == custom_field_label }
          actual_field_name = custom_field.name

          # Mock the form service to return a duplicate error for the custom field
          allow_any_instance_of(WorkspaceForm).to receive(:update).and_return(false)
          allow_any_instance_of(WorkspaceForm).to receive(:errors).and_return(
            double(messages: {
              fields: [
                {
                  status: 400,
                  code: 1015,
                  message: 'Multiple Fields with same attribute cannot be created',
                  link: '',
                  developerMessage: "attribute 'name' : '#{actual_field_name}' already exists"
                }
              ]
            })
          )

          put(:update, **construct_params(workspace_form_field: all_fields.to_json))

          expect(response).to have_http_status(:bad_request)
          error_message = parsed_response.dig('message', 'error_msg')&.first

          # Should use the name_already_exists translation with the field label
          expect(error_message).to eq(I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: custom_field_label))
        end

        it 'handles duplicate error by field label' do
          all_fields = workspace_fields

          # Mock the form service to return a duplicate error using the label
          allow_any_instance_of(WorkspaceForm).to receive(:update).and_return(false)
          allow_any_instance_of(WorkspaceForm).to receive(:errors).and_return(
            double(messages: {
              fields: [
                {
                  status: 400,
                  code: 1015,
                  message: 'Multiple Fields with same attribute cannot be created',
                  link: '',
                  developerMessage: "attribute 'name' : '#{custom_field_label}' already exists"
                }
              ]
            })
          )

          put(:update, **construct_params(workspace_form_field: all_fields.to_json))

          expect(response).to have_http_status(:bad_request)
          error_message = parsed_response.dig('message', 'error_msg')&.first

          # Should still find the field and use its label
          expect(error_message).to eq(I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: custom_field_label))
        end
      end

      context 'when attempting to create a duplicate field inside a custom section' do
        let(:nested_field_label) { 'Nested Custom Field' }
        let(:nested_field_name) { 'cf_nested_custom' }

        before do
          # Create a custom section with a nested field
          all_fields = workspace_fields
          section_field = {
            label: 'Custom Section',
            position: all_fields.length,
            type: 1015, # custom_section type
            fields: [
              {
                label: nested_field_label,
                name: nested_field_name,
                type: 1004,
                required: false
              }
            ]
          }

          params_hash = { workspace_form_field: (all_fields + [section_field]).to_json }
          put(:update, **construct_params(params_hash))
          expect(response).to have_http_status(:ok)
        end

        it 'finds nested field by name and returns proper error' do
          all_fields = workspace_fields

          # Mock the form service to return a duplicate error for nested field by name
          allow_any_instance_of(WorkspaceForm).to receive(:update).and_return(false)
          allow_any_instance_of(WorkspaceForm).to receive(:errors).and_return(
            double(messages: {
              fields: [
                {
                  status: 400,
                  code: 1015,
                  message: 'Multiple Fields with same attribute cannot be created',
                  link: '',
                  developerMessage: "attribute 'name' : '#{nested_field_name}' already exists"
                }
              ]
            })
          )

          put(:update, **construct_params(workspace_form_field: all_fields.to_json))

          expect(response).to have_http_status(:bad_request)
          error_message = parsed_response.dig('message', 'error_msg')&.first

          # Should find the nested field and use its label
          expect(error_message).to eq(I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: nested_field_label))
        end

        it 'finds nested field by label and returns proper error' do
          all_fields = workspace_fields

          # Mock the form service to return a duplicate error for nested field by label
          allow_any_instance_of(WorkspaceForm).to receive(:update).and_return(false)
          allow_any_instance_of(WorkspaceForm).to receive(:errors).and_return(
            double(messages: {
              fields: [
                {
                  status: 400,
                  code: 1015,
                  message: 'Multiple Fields with same attribute cannot be created',
                  link: '',
                  developerMessage: "attribute 'name' : '#{nested_field_label}' already exists"
                }
              ]
            })
          )

          put(:update, **construct_params(workspace_form_field: all_fields.to_json))

          expect(response).to have_http_status(:bad_request)
          error_message = parsed_response.dig('message', 'error_msg')&.first

          # Should find the nested field and use its label
          expect(error_message).to eq(I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: nested_field_label))
        end
      end

      context 'when field is not found' do
        it 'returns error with nil field label' do
          all_fields = workspace_fields
          non_existent_field_name = 'non_existent_field_xyz'

          # Mock the form service to return a duplicate error for a non-existent field
          allow_any_instance_of(WorkspaceForm).to receive(:update).and_return(false)
          allow_any_instance_of(WorkspaceForm).to receive(:errors).and_return(
            double(messages: {
              fields: [
                {
                  status: 400,
                  code: 1015,
                  message: 'Multiple Fields with same attribute cannot be created',
                  link: '',
                  developerMessage: "attribute 'name' : '#{non_existent_field_name}' already exists"
                }
              ]
            })
          )

          put(:update, **construct_params(workspace_form_field: all_fields.to_json))

          expect(response).to have_http_status(:bad_request)
          error_message = parsed_response.dig('message', 'error_msg')&.first

          # Should return error with empty field name since field was not found
          expect(error_message).to eq(I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: nil))
        end
      end
    end
  end

  context 'when account mode is not msp' do
    it 'responds with not found' do
      expect(get: 'api/_/workspace_form_fields').to route_to(
                                                      controller: 'four_oh_four',
                                                      action: 'route_not_found',
                                                      version: 'v2',
                                                      format: 'json',
                                                      route_not_found: '_/workspace_form_fields'
                                                    )
    end
  end

  def workspace_fields
    WorkspaceFormFieldBlueprint.render_as_hash(form.fields, view: :private_api)
  end

  def form
    Account.current.workspace_form_from_cache
  end

  def field_class
    WorkspaceFormField
  end
end
