# frozen_string_literal: true
require_relative '../../../spec_helper'
require_relative '../../../offboarding_helper'

require 'spec_helper'

module Offboarding
  module Api
    RSpec.describe RequestsController, type: :controller, v2_controller: true do
      include TicketHelper
      include EmployeeOnboardingHelper

      routes { Offboarding::Engine.routes }
      include(ResponseFormatHelper)
      include(JsonPattern)
      include ::OffboardingHelper
      include ::WorkspaceHelper
      include APIAuthHelper
      setup :activate_authlogic
      before { setup }
      after { teardown }

      def setup
        super
        @account.reload
        enable_offboarding_feature_and_flags
        @account.reload
        @account.make_current
        delete_all_actors_with_forms
        create_v2_fields_and_actors
        request.headers['X-Run-As-Requester'] = nil
        @test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        @initiator_id = Offboarding::Constants::INITIATOR
        @account.employee_offboarding_form.update_active(true)
        valid_eof_setup?
        stub_public_api
      end

      def teardown
        disable_offboarding_feature_and_flags
      end

      it 'To get Offboarding Requests create status 403' do
        login_admin
        Account.current.features.offboarding.create
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        allow_any_instance_of(User).to receive(:offboarding_user?).and_return(false)
        post(:create, construct_params(fields: ({})))
        assert_response(400)
        Account.current.features.offboarding.destroy
      end

      it 'Offboarding Requests form with super user' do
        login_admin
        Account.current.features.offboarding.create
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        get(:form, controller_params)
        assert_response(200)
        Account.current.features.offboarding.destroy
      end

      it 'Offboarding Requests index status 200' do
        login_admin
        Account.current.features.offboarding.create
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        get(:index, controller_params)
        assert_response(200)
        Account.current.features.offboarding.destroy
      end

      it 'Offboarding Requests show status 200' do
        login_admin
        Account.current.features.offboarding.create
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @user = @test_agent
        form = @account.employee_offboarding_form.actor_form
        form_data = construct_form_data(form.fields)
        create_offboarding_request(form_data.to_json)
        get(:show, construct_params(id: account.offboarding_requests.last.display_id))
        assert_response(200)
        Account.current.features.offboarding.destroy
      end

      it 'Offboarding Requests show for data_source_hash false case when lookup_data doesnot match with the field data' do
        login_admin
        Account.current.features.offboarding.create
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @user = @test_agent
        form = @account.employee_offboarding_form.actor_form
        form_data = construct_form_data(form.fields)
        form_data['field_data'][3][:name] = 'department_name123456789'
        create_offboarding_request(form_data.to_json)
        get(:show, construct_params(id: account.offboarding_requests.last.display_id))
        assert_response(200)
        Account.current.features.offboarding.destroy
      end

      it 'Offboarding Requests get_lookup_source_values for data_source_hash value_hash value_id is nil' do
        login_admin
        Account.current.features.offboarding.create
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @user = @test_agent
        allow_any_instance_of(LookupFields::HandlerMethods).to receive(:requestable).and_return(account.offboarding_requests.last)
        test_instance = Object.new.extend(LookupFields::HandlerMethods)
        datasource_value_hash = {departments: {'department_name123456789' => nil}, all_users: {'actor_2' => 1, 'msf_reporting_managers' => [5, 7]}}
        test_instance.get_lookup_source_values(datasource_value_hash)
        assert_response(200)
      end

      it 'Offboarding Requests get_lookup_source_values for data_source_hash value_hash value_id is nil without requestable' do
        login_admin
        Account.current.features.offboarding.create
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @user = @test_agent
        test_instance = Object.new.extend(LookupFields::HandlerMethods)
        datasource_value_hash = {departments: {'department_name123456789' => nil}, all_users: {'actor_2' => 1, 'msf_reporting_managers' => [5, 7]}}
        test_instance.get_lookup_source_values(datasource_value_hash)
        assert_response(200)
      end

      it 'Offboarding Requests construct_lookup_value_array handle for result is empty' do
        login_admin
        Account.current.features.offboarding.create
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @user = @test_agent
        test_instance = Object.new.extend(LookupFields::HandlerMethods)
        lookup_data = {'actor_2' => [nil]}
        datasource = :departments
        value_hash = {'actor_2' => 1}
        meta_info = [:id, :name, :description]
        test_instance.construct_lookup_value_array(lookup_data, datasource, value_hash, meta_info)
        assert_response(200)
      end

      it 'Offboarding request show with bo_lookup fields' do
        login_admin
        delete_all_actors_with_forms
        create_v2_fields_and_actors_with_bo_lookup
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @user = @test_agent
        form = @account.employee_offboarding_form.actor_form
        form_data = construct_form_data(form.fields)
        create_offboarding_request(form_data.to_json)
        field_types = %i(text)
        lego_entity = LegoEntityFaker.lego_entity(field_types)
        class DummyLegoRecord; attr_accessor :data; def initialize(args); @data = [DummyLegoRecordData.new(args)]; end; end
        class DummyLegoRecordData; attr_accessor :id, :entity_id, :data, :version; def initialize(args); args.each { |k, v| instance_variable_set("@#{k}", v) }; end; end
        records = DummyLegoRecord.new({id: '12-1', entity_id: lego_entity.id, data: {bo_created_by: '6', bo_display_id: 1, test: 'pavan', bo_updated_at: '2024-09-04T14:18:31.096Z', bo_updated_by: '6', bo_created_at: '2024-09-04T14:18:31.096Z'}, version: 1})
        allow_any_instance_of(OffboardingLookupHelper).to receive(:load_bo).and_return(lego_entity)
        allow_any_instance_of(OffboardingLookupHelper).to receive(:fetch_entity_id_field).and_return('test')
        allow_any_instance_of(OffboardingLookupHelper).to receive(:fetch_multiple_lego_records).and_return(records)
        get(:show, construct_params(id: account.offboarding_requests.last.display_id))
        assert_response(200)
      end

      it 'Offboarding request show with bo_lookup fields and enity_field is empty' do
        login_admin
        delete_all_actors_with_forms
        create_v2_fields_and_actors_with_bo_lookup
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @user = @test_agent
        form = @account.employee_offboarding_form.actor_form
        form_data = construct_form_data(form.fields)
        create_offboarding_request(form_data.to_json)
        field_types = %i(text)
        lego_entity = LegoEntityFaker.lego_entity(field_types)
        class DummyLegoRecord; attr_accessor :data; def initialize(args); @data = [DummyLegoRecordData.new(args)]; end; end
        class DummyLegoRecordData; attr_accessor :id, :entity_id, :data, :version; def initialize(args); args.each { |k, v| instance_variable_set("@#{k}", v) }; end; end
        records = DummyLegoRecord.new({id: '12-1', entity_id: lego_entity.id, data: {bo_created_by: '6', bo_display_id: 1, test: 'pavan', bo_updated_at: '2024-09-04T14:18:31.096Z', bo_updated_by: '6', bo_created_at: '2024-09-04T14:18:31.096Z'}, version: 1})
        allow_any_instance_of(OffboardingLookupHelper).to receive(:load_bo).and_return(lego_entity)
        allow_any_instance_of(OffboardingLookupHelper).to receive(:fetch_entity_id_field).and_return(nil)
        allow_any_instance_of(OffboardingLookupHelper).to receive(:fetch_multiple_lego_records).and_return(records)
        get(:show, construct_params(id: account.offboarding_requests.last.display_id))
        assert_response(200)
      end

      it 'Offboarding request show with with lego entity nil' do
        login_admin
        delete_all_actors_with_forms
        create_v2_fields_and_actors_with_bo_lookup
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @user = @test_agent
        form = @account.employee_offboarding_form.actor_form
        form_data = construct_form_data(form.fields)
        create_offboarding_request(form_data.to_json)
        allow_any_instance_of(OffboardingLookupHelper).to receive(:load_bo).and_return(nil)
        get(:show, construct_params(id: account.offboarding_requests.last.display_id))
        assert_response(200)
      end

      it 'Offboarding request preload when actor_form is nil' do
        delete_all_actors_with_forms
        account.employee_offboarding_form.destroy
        account.reload.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.reload.employee_offboarding_form.blank?
        test_instance = Object.new.extend(OffboardingLookupHelper)
        test_instance.safe_send(:build_lookup_hash, {}, [], {})
        assert_response(200)
      end

      it 'Offboarding request build_initiator_fields_cache perload when actor_forms are nil' do
        delete_all_actors_with_forms
        account.employee_offboarding_form.destroy
        account.reload.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.reload.employee_offboarding_form.blank?
        test_instance = Object.new.extend(OffboardingLookupHelper)
        test_instance.safe_send(:build_initiator_fields_cache, [])
        assert_response(200)
      end

      describe 'Create Offboarding Requests with 201 status' do
        before do
          Offboarding::Api::RequestsController.prepend(Module.new {
            def construct_field_data
              OffboardingRequestBuilder.instance_method(:construct_field_data).bind(self).call
            end
            def build_offboarding_request
              OffboardingRequestBuilder.instance_method(:build_offboarding_request).bind(self).call
            end
          })
        end

        it 'To get Offboarding Requests create status 201' do
          login_admin
          account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
          @account.employee_offboarding_form.actor_form(@initiator_id)
          off_count = account.offboarding_requests.count
          Sidekiq::Testing.inline! do
            allow_any_instance_of(Offboarding::TicketWorker).to receive(:process_cmdb_attributes).and_return(true)
            # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
            post(:create, construct_params( 'fields': {
                                               actor_2: @test_agent.email,
                                              cf_employee_name: 'Andrea',
                                              cf_employee_email: 'andrea@freshservice.com',
                                              msf_reporting_managers: @test_agent.email
                                              }))
            assert_response(201)
            # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
            (account.offboarding_requests.count).should be(off_count + 1)
          end
          get(:tickets, controller_params(id: account.offboarding_requests.last.display_id, version: 'v2'))
          assert_response(200)
        end

        it 'To get Offboarding Requests create status 201 with initiator_id' do
          login_admin
          account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
          account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
          account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
          @account.employee_offboarding_form.actor_form(@initiator_id)
          off_count = account.offboarding_requests.count
          @requester = add_new_user(@account, email: 'testuseronboardingapi@yopmail.com')
          allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
          post(:create, construct_params("initiator_id": @test_agent.id, "fields": {
                                            "actor_2": @requester.email,
                                            "cf_employee_name": 'Andrea',
                                            "cf_employee_email": 'andrea@freshservice.com',
                                            "msf_reporting_managers": @test_agent.email
                                            }))
          assert_response(201)
          (off_count + 1).should be(account.offboarding_requests.count)
        end
      end

      it 'should not create offboarding request with invalid data in multiselect_dropdown_choices' do
        login_admin
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @account.employee_offboarding_form.actor_form(@initiator_id)
        create_v2_fields_and_actors_with_amp_value_choices
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        sample_req = create_req_data(form.fields)
        @requester = add_new_user(@account, email: 'testuseronboardingapi@yopmail.com')
        allow_any_instance_of(User).to receive(:offboarding_user?).and_return(true)
        post(:create, construct_params('initiator_id': @test_agent.id, 'fields': {
                                            'actor_3' => @requester.email,
                                            'actor_2' => @requester.email,
                                            'cf_employee_name': 'Andrea',
                                            'cf_employee_email': 'andrea@freshservice.com',
                                            'msf_reporting_managers': @test_agent.email,
                                            'msf_multiselect_field_test': sample_req['msf_multiselect_field_test'][0] + 'test'
                                            }))
        assert_response(400)
      end

      it 'create offboarding request with dynamic section and invalidate section data' do
        create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections))
        form = @account.employee_offboarding_form.actor_form(@initiator_id)
        req_data = create_req_data(form.active_fields)
        post(:create, params: construct_params(fields: req_data)[:params])
        assert_response(400)
      end

      it 'To get Offboarding Requests create status 400 with initiator_id key present but value is not present' do
        login_admin
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @account.employee_offboarding_form.actor_form(@initiator_id)
        post(:create, construct_params("initiator_id": nil, "fields": {
                                            "actor_2": @test_agent.email,
                                            "cf_employee_name": 'Andrea',
                                            "cf_employee_email": 'andrea@freshservice.com',
                                            "msf_reporting_managers": @test_agent.email
                                            }))
        assert_response(400)
      end

      it 'To get Offboarding Requests create status 400 with initiator_id is string' do
        login_admin
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @account.employee_offboarding_form.actor_form(@initiator_id)
        @requester = add_new_user(@account, email: 'testuseronboardingapi@yopmail.com')
        post(:create, construct_params("initiator_id": @test_agent.id.to_s, "fields": {
                                            "actor_2": @requester.email,
                                            "cf_employee_name": 'Andrea',
                                            "cf_employee_email": 'andrea@freshservice.com',
                                            "msf_reporting_managers": @test_agent.email
                                            }))
        assert_response(400)
      end

      it 'To get Offboarding Requests create status 404 with initiator_id not present in system' do
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @account.employee_offboarding_form.actor_form(@initiator_id)
        @requester = add_new_user(@account, email: 'testuseronboardingapi@yopmail.com')
        post(:create, construct_params("initiator_id": 1234567, "fields": {
                                            "actor_2": @test_agent.email,
                                            "cf_employee_name": 'Andrea',
                                            "cf_employee_email": 'andrea@freshservice.com',
                                            "msf_reporting_managers": @test_agent.email
                                            }))
        assert_response(404)
      end

      it 'To get Offboarding Requests create status 403 with initiator_id when non admin case' do
        account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
        account.build_offboarding_software_form(name: 'Offboarding Software Form', fields: []).save! if account.offboarding_software_form.blank?
        account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
        @account.employee_offboarding_form.actor_form(@initiator_id)
        @requester = add_new_user(@account, email: "testuseronboardingapi@yopmail.com")
        allow_any_instance_of(Offboarding::Api::RequestsController).to receive(:current_user).and_return(@test_agent)
        post(:create, construct_params("initiator_id": @test_agent.id, "fields": {
                                            "actor_2": @requester.email,
                                            "cf_employee_name": "Andrea",
                                            "cf_employee_email": "andrea@freshservice.com",
                                            "msf_reporting_managers": @test_agent.email
                                            }))
        assert_response(403)
      end

      it 'To get Offboarding Requests status 400 with asset form' do
        begin
          @account.employee_offboarding_form.update_active(true)
          account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
          allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/requests')
          @actor_id = @initiator_id
          form = @account.employee_offboarding_form.actor_form(@actor_id)
          asset_form
          form_data = construct_form_data(form.fields)
          post :create, params: { actor: @actor_id, actor_data_attributes: form_data.to_json }
          assert_response(400)
        ensure
          Account.current.features.offboarding.destroy
        end
      end

      it 'To get Offboarding Requests status 400' do
        begin
          @account.employee_offboarding_form.update_active(true)
          account.build_offboarding_asset_form(name: 'Offboarding Asset Form', fields: []).save! if account.offboarding_asset_form.blank?
          allow_any_instance_of(Support::OffboardingRequestBuilderHelper).to receive(:controller_path).and_return('offboarding/requests')
          @actor_id = @initiator_id
          form = @account.employee_offboarding_form.actor_form(@actor_id)
          form_data = construct_form_data(form.fields)
          post :create, params: { actor: @actor_id, actor_data_attributes: form_data.to_json }
          assert_response(400)
        ensure
          Account.current.features.offboarding.destroy
        end
      end

    end
  end
end
