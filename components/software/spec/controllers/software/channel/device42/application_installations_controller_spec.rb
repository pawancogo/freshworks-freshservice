# frozen_string_literal: true
require_relative '../../../../spec_helper'
require Rails.root.join('api/lib/async_api_jobs_helper.rb')

module Software
  module Channel
    module Device42
      RSpec.describe ApplicationInstallationsController, type: :controller, v2_controller: true do
        routes { Software::Engine.routes }
        include(Software::ApplicationsTestHelper)
        include(Software::ApplicationInstallationsTestHelper)
        include(::Contract::ContractsTestHelper)
        include(Software::ApplicationUsersTestHelper)
        include(JsonPattern)
        include AsyncApiJobsHelper
        before do
          setup
        end
        it 'should update installation' do
          app = create_application
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          create_installation(config_item: asset, application: app)
          installation = app.application_installations.first
          installation_path = Faker::Lorem.characters(number: 15)
          installation_params = { id: installation.id, application_id: app.id, installation_date: (Time.zone.now - rand(100).days).utc.iso8601, installation_path: installation_path, version: Faker::Lorem.characters(number: 15) }
          put(:update, construct_params(installation_params))
          assert_response(200)
          expect(installation.reload.installation_path).to(eq(installation_path))
        end
        it 'should not update when application is invalid' do
          app = create_application
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          create_installation(config_item: asset, application: app)
          installation = app.application_installations.first
          installation_params = { id: installation.id, application_id: -1 }
          put(:update, construct_params(installation_params))
          assert_response(404)
        end
        it 'should not update with invalid param' do
          app = create_application
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          create_installation(config_item: asset, application: app)
          installation = app.application_installations.first
          installation_params = { id: installation.id, application_id: app.id, invalid_param: 'abc' }
          put(:update, construct_params(installation_params))
          assert_response(400)
          match_json([bad_request_error_pattern('invalid_param', :invalid_field)])
        end
        it 'should not update when installation_machine_id is present in payload' do
          app = create_application
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          create_installation(config_item: asset, application: app)
          installation = app.application_installations.first
          installation_params = { id: installation.id, application_id: app.id, installation_machine_id: asset.display_id }
          put(:update, construct_params(installation_params))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'installation_machine_id', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field'})
        end
        it 'should not update with string longer than 255 chars' do
          app = create_application
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          create_installation(config_item: asset, application: app)
          installation = app.application_installations.first
          long_string = ('a' * 300)
          installation_params = { id: installation.id, application_id: app.id, installation_path: long_string }
          put(:update, construct_params(installation_params))
          assert_response(400)
          match_json([bad_request_error_pattern('installation_path', :too_long, element_type: 'characters', current_count: long_string.length, max_count: (ApiConstants::MAX_LENGTH_STRING))])
        end
        it 'should throw error when update fails' do
          app = create_application
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          create_installation(config_item: asset, application: app)
          allow_any_instance_of(Cmdb::ApplicationInstallation).to receive(:update).and_return(false)
          installation = app.application_installations.first
          installation_params = { id: installation.id, application_id: app.id, installation_path: 'test/path/' }
          put(:update, construct_params(installation_params))
          assert_response(500)
        end
        # upsert_installations
        it 'upsert installations should retrun job_id and href on success' do
          request_id = SecureRandom.uuid
          allow_any_instance_of(ActionController::TestRequest).to(receive(:uuid).and_return(request_id))
          allow(CloudAdapter::Storage).to receive(:store)
          app = create_application
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          installation_params = [ { installation_machine_id: asset.display_id } ]
          post(:upsert_installations, construct_params({ application_id: app.id, installations: installation_params }) )
          job_details = job_details_from_redis(Account.current.id, request_id)
          expect(AsyncApiJobsHelper::ASYNC_API_JOB_STATUSES['QUEUED'].to_s).to(eq(job_details['status_id']))
          actual_response = parse_response(response.body)
          expect(actual_response['job_id']).to(eq(request_id))
          expect(actual_response['href']).to(match("/api/channel/device42/jobs/#{request_id}"))
        end
        it 'upsert installations should fail when mandatory field is missing' do
          app = create_application
          post(:upsert_installations, construct_params({ application_id: app.id }))
          assert_response(400)
          match_json([bad_request_error_pattern('installations', :missing_field, code: :missing_field)])
        end
        it 'upsert installations should fail when param format is invalid' do
          app = create_application
          improper_param = { application_id: app.id, installations: ({ primary_id: 34, primary_type: 45 }) }
          post(:upsert_installations, construct_params(improper_param))
          assert_response(400)
          match_json([bad_request_error_pattern('installations', :invalid_array_contents, expected_data_type: :objects)])
        end
        it 'upsert installations should fail when payload is greater than max limit' do
          app = create_application
          max_installations_params = []
          101.times do
            max_installations_params << { installation_machine_id: rand(1000) }
          end
          post(:upsert_installations, construct_params({ application_id: app.id, installations: max_installations_params }))
          assert_response(400)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'].first).to eq({'field' => 'name', 'message' => 'Total installations params size is 101, it should not exceed 100', 'code' => 'invalid_value'})
        end

        it 'creation of installations should not fail when application type is SaaS' do
          app = create_application(application_type: Cmdb::Application::APP_TYPES.key(:saas))
          asset = create_config_item(ci_type_id: @account.ci_types.computer.id)
          installation_params = { application_id: app.id, installation_machine_id: asset.display_id, installation_date: (Time.zone.now - rand(100).days).utc.iso8601, installation_path: Faker::Lorem.characters(number: 15), version: Faker::Lorem.characters(number: 15) }
          post(:create, construct_params(installation_params))
          assert_response(201)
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
