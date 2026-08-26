# frozen_string_literal: true

require_relative '../../../../spec_helper'
require Rails.root.join('api/lib/async_api_jobs_helper.rb')

module Software
  module Channel
    module Device42
      RSpec.describe ApplicationsController, type: :controller, v2_controller: true do
        routes { Software::Engine.routes }
        include(Software::ApplicationsTestHelper)
        include(JsonPattern)
        include AsyncApiJobsHelper
        include(::Cmdb::VendorHelper)
        before do
          setup
          secret = Psych.load_file(
            Rails.root.join('config/service_configs.yml')
          )[Rails.env]['service_configs']['device_42']
          body = {
            iss: 'device_42',
            iat: (Time.now.utc.to_f * 1000).to_i,
            exp: ((Time.now.utc + 7.days).to_f * 1000).to_i,
            aud: 'Freshservice'
          }
          @token = JWT.encode(body, secret)
        end
        before_all do
          Cmdb::Application.destroy_all
          @account.features.contract.create
          @account.cmdb_application_form.destroy if @account.cmdb_application_form
          field_params = generate_form_fields
          sam_form = @account.build_cmdb_application_form(fields: field_params)
          sam_form.name = 'Test Software Form'.freeze
          sam_form.module_id = FormService::Constants::FORM_MODULES[:cmdb_application]
          sam_form.save!
          create_itil_vendor
          Cmdb::Contract.destroy_all
          Cmdb::Application.destroy_all
          test_role = create_role(privilege_list: %w[view_alerts])
          ws_info = {
              workspace_info: [
              { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
            ]
          }
          @user = add_test_esm_agent(@account, ws_info)
        end
        def generate_form_fields
          field_params = [{ name: 'name', label: 'Name', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, required: true }, { name: 'description', label: 'Description', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true, required: false }, { name: 'status', label: 'Status', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: false }, { name: 'application_type', label: 'Type', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: true }, { name: 'manufacturer_id', label: 'Publisher', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: false }, { name: 'category_id', label: 'Category', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: false }, { name: 'user_id', label: 'Managed By', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: true, required: false }, { name: 'notes', label: 'Notes', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true, required: false }, { name: 'c_paragraph', label: 'Custom Notes', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: false, custom: true, column_type_blob: true, required: false }, { name: 'c_number', label: 'Custom Number', type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number], default: false, custom: true, required: false }]
          field_params.each do |field_param|
            field_param.merge!(id: SecureRandom.hex(18))
          end
          field_params
        end
        def wrap_cname(params = {})
          { application: params }
        end
        it 'should list all applications' do
          app_array = []
          10.times { (app_array << create_application) }
          get(:index, controller_params)
          assert_response(200)
          actual_response = parse_response(response.body)
          expect(actual_response['applications'].size).to(eq(10))
          expect(actual_response['applications']).to all(include('device42_id', 'author_type'))
        end

        it 'should filter by application_type' do
          desktop_apps = []
          mobile_apps = []
          2.times { create_application(application_type: Cmdb::Application::APP_TYPES.key(:saas)) }
          2.times { (desktop_apps << create_application(application_type: Cmdb::Application::APP_TYPES.key(:desktop))) }
          2.times { (mobile_apps << create_application(application_type: Cmdb::Application::APP_TYPES.key(:mobile))) }
          get(:index, controller_params(filter: 'application_type:desktop OR application_type:mobile'.to_json))
          assert_response(200)
          actual_response = parse_response(response.body)
          expect(actual_response['applications'].size).to(eq(4))
          expect(actual_response['applications'].map { |app| app['id'] }).to match_array (desktop_apps + mobile_apps).map(&:id)
        end

        it 'should raise error if filter field is not supported' do
          get(:index, controller_params(filter: 'application_type_test:desktop'.to_json))
          assert_response(400)
          match_json([bad_request_error_pattern('application_type_test', :invalid_field)])
        end

        it 'should raise error if application_type filter value is invalid' do
          get(:index, controller_params(filter: 'application_type:computer'.to_json))
          assert_response(400)
          match_json([bad_request_error_pattern('application_type', :not_included, list: Cmdb::Application::APP_TYPES.values.map(&:to_s).join(', '))])
        end

        # create
        it 'should not create without name and application_type' do
          post(:create, construct_params({}))
          assert_response(400)
          match_json([bad_request_error_pattern('name', :missing_field, code: :missing_field), bad_request_error_pattern('application_type', :missing_field, code: :missing_field)])
        end

        it 'should create with name and application_type' do
          app_name = "test_app_#{Time.zone.now}"
          post(:create, construct_params({name: app_name, application_type: 'desktop'}))
          assert_response(201)
          app = @account.cmdb_applications.find_by(name: app_name)
          expect(app).to_not(be_nil)
          expect(app.application_type).to(eq(Cmdb::Application::APP_TYPES.key(:desktop)))
        end

        it 'should create with given application status' do
          app_name = "test_app_#{Time.zone.now}"
          post(:create, construct_params({name: app_name, application_type: 'desktop', status: 'managed'}))
          assert_response(201)
          app = @account.cmdb_applications.find_by(name: app_name)
          expect(app).to_not(be_nil)
          expect(app.application_type).to(eq(Cmdb::Application::APP_TYPES.key(:desktop)))
          expect(app.status_id).to(eq(Cmdb::Application::STATUS_KEYS_BY_LABELS[:managed]))
        end

        it 'should create with author_type as devic42' do
          app_name = "test_app_#{Time.zone.now}"
          post(:create, construct_params({name: app_name, application_type: 'desktop'}))
          assert_response(201)
          app = @account.cmdb_applications.find_by(name: app_name)
          expect(app).to_not(be_nil)
          expect(app.application_type).to(eq(Cmdb::Application::APP_TYPES.key(:desktop)))
          expect(app.author_type).to(eq(Cmdb::Application::AUTHOR_TYPE[:device42]))
        end

        it 'should create with device42_id' do
          app_name = "test_app_#{Time.zone.now}"
          device42_id = '6B29FC40-CA47-1067-B31D-00DD010662DA'
          post(:create, construct_params({name: app_name, application_type: 'desktop', device42_id: device42_id}))
          assert_response(201)
          app = @account.cmdb_applications.find_by(name: app_name)
          expect(app).to_not(be_nil)
          expect(app.application_type).to(eq(Cmdb::Application::APP_TYPES.key(:desktop)))
          expect(app.author_type).to(eq(Cmdb::Application::AUTHOR_TYPE[:device42]))
          expect(app.device42_id).to(eq(device42_id))
        end

        it 'should not create with same device42_id as another app' do
          device42_id = '6B29FC40-CA47-1067-B31D-00DD010672DA'
          create_application(device42_id: device42_id)
          post(:create, construct_params({name: "test_app_#{Time.zone.now}", application_type: 'mobile', device42_id: device42_id}))
          assert_response(409)
          match_json([bad_request_error_pattern('device42_id', 'It should be a unique value', code: :duplicate_value)])
        end

        it 'should create application if mandatory fields are empty' do
          app_name = "test_app_#{Time.zone.now}"
          application_form = @account.cmdb_application_form
          description_field = application_form.default_fields.select { |x| (x.name == 'description') }.first
          application_form.update_field(description_field.id, required: true)
          post(:create, construct_params({name: app_name, application_type: 'desktop'}))
          assert_response(201)
          app = @account.cmdb_applications.find_by(name: app_name)
          expect(app).to_not(be_nil)
          expect(app.application_type).to(eq(Cmdb::Application::APP_TYPES.key(:desktop)))
        ensure
          application_form.update_field(description_field.id, required: false)
        end

        # update
        it 'should update with device42_id' do
          app_name = "test_app_#{Time.zone.now}"
          device42_id = '6B29FC40-CA47-1067-B31D-00DD010662DA'
          app = create_application(name: app_name, device42_id: device42_id, application_type: 'mobile')
          new_device42_id = '7B29FC40-DA47-1067-B31D-00DD010662TY'
          post(:update, construct_params({id: app.id, device42_id: new_device42_id}))
          assert_response(200)
          app = @account.cmdb_applications.find_by(name: app_name)
          expect(app).to_not(be_nil)
          expect(app.device42_id).to(eq(new_device42_id))
        end

        it 'should not update with same device42_id as another app' do
          device42_id = '6B29FC40-CA47-1067-B31D-00DD010682DA'
          create_application(device42_id: device42_id)
          app = create_application
          post(:update, construct_params({id: app.id, device42_id: device42_id}))
          assert_response(409)
          match_json([bad_request_error_pattern('device42_id', 'It should be a unique value', code: :duplicate_value)])
        end

        it 'should not allow update with fields other than device42_id' do
          app_name = "test_app_#{Time.zone.now}"
          device42_id = '6B29FC40-CA47-1067-B31D-00DD010662DA'
          app = create_application(name: app_name, device42_id: device42_id, application_type: 'mobile')
          new_device42_id = '7B29FC40-DA47-1067-B31D-00DD010662TY'
          post(:update, construct_params({id: app.id, device42_id: new_device42_id, name: 'new name'}))
          assert_response(400)
          app = @account.cmdb_applications.find_by(name: app_name)
          expect(app).to_not(be_nil)
          expect(app.device42_id).to(eq(device42_id))
        end

        after do
          BaseRedis.del(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS)
          Cmdb::ConfigItem.destroy_all
          Cmdb::Application.destroy_all
          Cmdb::ApplicationCategory.destroy_all
          Itil::Product.destroy_all
          Itil::Department.destroy_all
        end
      end
    end
  end
end
