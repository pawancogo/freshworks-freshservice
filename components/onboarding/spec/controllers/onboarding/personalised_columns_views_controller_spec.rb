# frozen_string_literal: true

require 'spec_helper'

module Onboarding
  RSpec.describe PersonalisedColumnsViewsController, type: :controller, v2_controller: true do
    routes { Onboarding::Engine.routes }
    include ControllerTestHelper
    include FormFieldTestHelper
    include OnboardingFormsHelper
    include EmployeeOnboardingHelper
    include Catalog::ItemHelper

    before { setup }

    describe '#show' do
      before(:each) do
        stub_private_api
      end

      after(:each) do
        stub_public_api
      end

      def form
        Account.current.reload.employee_onboarding_form || build_form
      end

      def parse_nested_field_names(field_data)
        field_data.select { |field| field['nested'] }.map { |field| field['nested'].map { |nf| nf['name'] } }.flatten
      end

      def parsed_field_data_response
        JSON.parse(response.body)['headers']
      end

      it 'fetches default onboarding headers' do
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        get :show, controller_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expected_header_columns = Onboarding::ApiOnboardingConstants::TABLE_UI_COLUMNS.map { |x| x[:name].to_s }
        expect(parsed_field_data_response.map { |field| field['name'] }.take(6)).to eq(expected_header_columns)
      end

      it 'fetches onboarding headers with nested custom fields' do
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        custom_field = EmployeeOnboardingFormField.new(name: 'cf_street_name', label: 'street_name', type: 1001)
        nested_pincode_field = EmployeeOnboardingFormField.new(name: 'cf_pincode')
        personalised_columns_view = instance_double(
          Wf::PersonalisedColumnsView,
          filter_type_id: Onboarding::ApiOnboardingConstants::FILTER_TYPE[:default_onboarding_request_filter]
        )
        customised_column_config = { columns: { subject: 1, display_id: 2, cf_street_name: 3, cf_pincode: 4 } }.stringify_keys

        allow(controller).to(receive(:load_personalised_columns).and_return(personalised_columns_view))
        controller.instance_variable_set(:@personalised_columns_view, personalised_columns_view)
        allow(custom_field).to(receive(:fields).and_return([nested_pincode_field]))
        allow(personalised_columns_view).to(receive(:data_set).and_return(customised_column_config))
        allow(controller).to(receive(:table_custom_fields).and_return([custom_field], []))

        get :show, controller_params
        expect(parse_nested_field_names(parsed_field_data_response)).to(include('cf_pincode'))
      end

      context 'with actor form' do
        before_all do
          actor_field_exists = field_id_by_name('actor_1').present?
          unless  actor_field_exists
            actor_field_props = get_field_template_eob(
              label: 'HR',
              type: :custom_section,
              field_class: 'employee_onboarding_form',
              name: 'actor_1'
            )
            form.create_field(actor_field_props)
          end
        end

        it 'fetches onboarding headers with active fields' do
          @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
          field_properties = get_field_template_eob(
            field_class: form.actor_form.name,
            parent_form_id: form.actor_form.id,
            label: 'check1'
          )
          field = form.create_field(field_properties)
          get :show, controller_params
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_field_data_response.map { |x| x['name'] }).to include('cf_check1')
          form.delete_field(field.id)
        end

        it 'fetches onboarding headers for nested fields' do
          @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
          nf_properties = get_field_eob({ type: :nested_field })
          nf_properties[:label] = 'address'
          form.create_field(nf_properties)
          get :show, controller_params
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(parse_nested_field_names(parsed_field_data_response)).to(eq(%w[cf_city cf_town]))
          delete_field_by_name('cf_address')
          form.delete_field(field_id_by_name('cf_address'))
        end
      end
    end

    describe '#save' do
      before(:each) do
        stub_private_api
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      end

      after(:each) do
        stub_public_api
      end

      it 'should throw error when empty params are sent' do
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        post :save, construct_params( { columns: {} } )
        assert_response 400
      end

      it 'should save onboarding personalised columns' do
        @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
        request_params = { columns: { subject: 1, display_id: 2, status: 3 } }
        post :save, construct_params(request_params)
        assert_response 200
        expect(User.current.send(:onboarding_request_personalised_columns_view).first.data_set.deep_symbolize_keys).to eq(request_params)
      end

      it 'restricts user without permission to save' do
        user = instance_double(User, onboarding_user?: false)
        allow(controller).to(receive(:current_user)).and_return(user)
        allow(user).to(receive(:user_workspaces).with(:view_all_onboarding_requests)).and_return([])
        request_params = { columns: { subject: 1, display_id: 2, status: 3 } }
        post :save, construct_params(request_params)
        assert_response(403)
      end

      it 'restricts when user have not logged in' do
        allow(controller).to(receive(:current_user)).and_return(nil)
        request_params = { columns: { subject: 1, display_id: 2, status: 3 } }
        post :save, construct_params(request_params)
        assert_response(403)
      end

      context 'when validating customized columns list' do

        let(:dummy_state_field) { EmployeeOnboardingFormField.new(name: :cf_state) }

        it 'throws validation error when unknown columns sent in request' do
          @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
          params = construct_params( { columns: { id: 1 , reporting_manager_id: 2, onb_form: 3 } } )
          post :save, params
          assert_response(400)
        end

        it 'restricts columns list exceeding defined limit' do
          @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
          request_params = { columns: { subject: 1, display_id: 2 } }
          Onboarding::ApiOnboardingConstants::ONBOARDING_COLUMNS_LIMIT.times do |i|
            request_params[:columns]["column_#{i}".to_sym] = i + 2
          end
          post :save, construct_params(request_params)
          assert_response(400)
        end

        it 'allows column list with valid custom fields' do
          @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
          allow(controller).to(receive(:table_custom_fields).and_return([dummy_state_field], []))
          params = construct_params( { columns:  { subject: 1, display_id: 2, cf_state: 3 } } )
          post :save, params
          assert_response(200)
        end

        it 'allows column list with valid nested fields' do
          @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
          allow(controller).to(receive(:table_nested_fields).and_return([dummy_state_field]))
          params = construct_params( { columns:  { subject: 1, display_id: 2, cf_state: 3 } } )
          post :save, params
          assert_response(200)
        end

        it 'validates column list when custom fields does not exists' do
          @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
          allow(controller).to(receive(:table_custom_fields).and_return(nil, []))
          params = construct_params( { columns:  { subject: 1, display_id: 2 } } )
          post :save, params
          assert_response(200)
        end

        it 'validates column list when nested fields does not exists' do
          @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
          allow(controller).to(receive(:table_nested_fields).and_return(nil))
          params = construct_params( { columns:  { subject: 1, display_id: 2 } } )
          post :save, params
          assert_response(200)
        end
      end
    end

    describe 'sanitize_columns' do
      let(:nested_field1) { double('NestedField1', fields: [], name: 'Field 1') }
      let(:nested_field2) { double('NestedField2', fields: [nested_field3], name: 'Field 2') }
      let(:nested_field3) { double('NestedField3', fields: [], name: 'Field 3') }
      let(:field) { double('Field', fields: nested_fields) }
      let(:nested_fields_list) { [] }
      let(:nested_fields) { [nested_field1, nested_field2] }

      it 'should sanitize_columns for onboarding personalised columns with eob form as nil' do
        allow_any_instance_of(Account).to receive(:employee_onboarding_form).and_return(nil)
        controller_instance = Onboarding::PersonalisedColumnsViewsController.new
        controller_instance.params = { columns: { subject: 1, display_id: 2, status: 3 } }
        result = controller_instance.send(:sanitize_columns)
        expect(result).to be_present
        assert_response 200
      end

      it 'should sanitize_columns for onboarding personalised columns with nested fields' do
        request_params = { columns: { subject: 1, display_id: 2, status: 3 } }
        controller_instance = Onboarding::PersonalisedColumnsViewsController.new
        controller_instance.params = request_params
        allow(Onboarding::TableViewMethods).to receive(:exclude_custom_fields).and_return(nested_fields)
        result = controller_instance.send(:sanitize_columns)
        expect(result).to be_present
        expect(controller_instance.params[:columns].to_h.symbolize_keys).to eq(request_params[:columns])
        assert_response 200
      end

      it 'should sanitize_columns for onboarding personalised columns' do
        delete_all_actors_with_forms
        create_v2_fields_and_actors
        create_onboarding_lookup_field
        existing_field_names = load_actor_form.fields.collect(&:name)
        formserv_create_field(existing_field_names, [get_field_eob({ type: :nested_field })])
        controller_instance = Onboarding::PersonalisedColumnsViewsController.new
        controller_instance.params = { columns: { subject: 1, display_id: 2, status: 3 } }
        result = controller_instance.send(:sanitize_columns)
        expect(result).to be_present
        assert_response 200
      end
    end

    describe 'TableViewMethods' do
      let(:table_view_instance) { Class.new { include Onboarding::TableViewMethods }.new }

      it 'should return customized columns' do
        expected_columns = Onboarding::ApiOnboardingConstants.default_column_names
        expect(table_view_instance.customized_columns).to eq(expected_columns)
      end

      it 'should return table name' do
        expect(table_view_instance.table_name).to eq('onboarding_requests')
      end

      it 'should return filter name' do
        expect(table_view_instance.filter_name).to eq('all')
      end

      it 'should return failed_ids' do
        params = { failed_ids: '["id1", "id2"]' }
        allow(table_view_instance).to receive(:params).and_return(params)
        expect(table_view_instance.failed_ids).to eq(%w(id1 id2))
      end

      it 'returns 403 when onboarding feature is not enabled' do
        controller_instance = Onboarding::PersonalisedColumnsViewsController.new
        allow_any_instance_of(Account).to receive(:features_included?).with(:employee_onboarding).and_return(false)
        expect(controller_instance).to receive(:render_request_error)
          .with(:require_feature, 403, feature: 'Employee Onboarding')
        controller_instance.require_feature
      end
    end
  end
end
