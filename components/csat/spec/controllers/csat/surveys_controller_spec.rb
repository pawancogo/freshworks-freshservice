# frozen_string_literal: true
require_relative '../../spec_helper'

module Csat
  RSpec.describe SurveysController, type: :controller, v2_controller: true do
    routes { Csat::Engine.routes }
    include SurveyServHelper
    include WorkspacesHelper

    before(:each) do
      setup
      stub_private_api
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
    end

    describe '# index' do
      it 'should return surveys list' do
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: surveys_list))
        get :index, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['surveys']).to be_present
      end

      it 'should return surveys list for global_workspace' do
        allow(Workspace).to receive(:single_workspace_mode).and_return(false)
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: surveys_list))
        get :index, controller_params({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['surveys']).to be_present
      end

      it 'should return surveys list - next token is provided' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: surveys_list))
        get :index, controller_params({ workspace_id: @primary_workspace.display_id, next_token: Time.now.to_i })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['surveys']).to be_present
      end

      it 'should not return surveys list on failure' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 400))
        get :index, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['success']).to be_falsey
      end

      it 'should not surveys list on failure - when invalid params sent' do
        get :index, controller_params({ workspace_id: @primary_workspace.display_id, invalid_param: 10 })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      context 'privilege' do
        it 'should not return surveys list' do
          restricted_user = create_dummy_customer
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          get :index, controller_params({ workspace_id: @primary_workspace.display_id })
          expect(response).to have_http_status(403)
        end

        it 'should not return surveys list - when flag is not enabled' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
          get :index, controller_params({ workspace_id: @primary_workspace.display_id })
          expect(response).to have_http_status(403)
        end

        it 'when user has view_surveys privilege it allows access and returns surveys list' do
          allow_any_instance_of(User).to receive(:privilege?).with(:view_surveys).and_return(true)
          allow(Workspace).to receive(:single_workspace_mode).and_return(false)
          allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: surveys_list))
          get :index, controller_params({ workspace_id: @primary_workspace.display_id })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          actual_response = parse_response(response.body)
          expect(actual_response['surveys']).to be_present
        end
      end
    end

    describe '# search' do
      it 'should return surveys list' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: surveys_list))
        get :search, controller_params({ workspace_id: @primary_workspace.display_id, q: Faker::Lorem.words(number: 10).join(' ') })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['surveys']).to be_present
      end

      it 'should return surveys list - page param is provided' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: surveys_list))
        get :search, controller_params({ workspace_id: @primary_workspace.display_id, q: Faker::Lorem.words(number: 10).join(' '), page: 2 })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['surveys']).to be_present
      end

      it 'should not return surveys list - when empty query is sent' do
        get :search, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['success']).to be_falsey
      end

      it 'should not return surveys list - when query length is 1' do
        get :search, controller_params({ workspace_id: @primary_workspace.display_id, q: 't' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['success']).to be_falsey
      end

      it 'should not return surveys list on failure' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 400))
        get :search, controller_params({ workspace_id: @primary_workspace.display_id, q: Faker::Lorem.words(number: 10).join(' ') })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['success']).to be_falsey
      end

      it 'should not surveys list on failure - when invalid params sent' do
        get :search, controller_params({ workspace_id: @primary_workspace.display_id, invalid_param: 10 })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      context 'privilege' do
        it 'should not return surveys list' do
          subject = Faker::Lorem.words(number: 10).join(' ')
          restricted_user = create_dummy_customer
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          get :search, controller_params({ workspace_id: @primary_workspace.display_id, q: subject.first(10) })
          expect(response).to have_http_status(403)
        end

        it 'when user has view_surveys privilege it allows search access and returns surveys list' do
          allow_any_instance_of(User).to receive(:privilege?).with(:view_surveys).and_return(true)
          allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: surveys_list))
          get :search, controller_params({ workspace_id: @primary_workspace.display_id, q: Faker::Lorem.words(number: 10).join(' ') })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          actual_response = parse_response(response.body)
          expect(actual_response['surveys']).to be_present
        end
      end
    end

    describe '# count' do
      it 'should return count of surveys - multi-workspace - primary workspace' do
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow_any_instance_of(SurveyService).to receive(:count).and_return({'count' => 2})
        get :count, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['count']).to eq(4)
      end

      it 'should return count of surveys - multi-workspace - global workspace' do
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow_any_instance_of(SurveyService).to receive(:count).and_return({'count' => 2})
        get :count, controller_params({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['count']).to eq(4)
      end

      it 'should return count of surveys - multi-workspace - non-primary workspace' do
        @hr_workspace = create_workspace({name: 'HR WS 1'})
        allow_any_instance_of(SurveyService).to receive(:count).and_return({'count' => 2})
        get :count, controller_params({ workspace_id: @hr_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['count']).to eq(2)
      end

      it 'should return count of surveys - single-workspace - primary workspace' do
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(false)
        allow_any_instance_of(SurveyService).to receive(:count).and_return({'count' => 2})
        get :count, controller_params({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['count']).to eq(2)
      end

      it 'should throw error if ss upstream request fails - single-workspace - primary workspace' do
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(false)
        allow_any_instance_of(SurveyService).to receive(:count).and_return({ success: false })
        get :count, controller_params({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['success']).to be(false)
      end

      it 'should throw error if ss upstream request fail - multi-workspace - primary workspace' do
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        allow(SurveyService).to receive(:call).and_return({'count' => 2}, { success: false })
        get :count, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['success']).to be(false)
      end

      context 'privilege' do
        it 'should not return survey count' do
          restricted_user = create_dummy_customer
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          get :count, controller_params({ workspace_id: @primary_workspace.display_id })
          expect(response).to have_http_status(403)
        end
      end
    end

    describe '# show' do
      it 'should return a survey' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: survey))
        get :show, controller_params({ workspace_id: @primary_workspace.display_id, id: '123' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['survey']['id']).to be_present
      end

      it 'should not return a survey for an invalid id' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 400))
        get :show, controller_params({ workspace_id: @primary_workspace.display_id, id: 'invalid' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['success']).to be_falsey
      end

      context 'privilege' do
        it 'should not return a survey' do
          restricted_user = create_dummy_customer
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          get :show, controller_params({ workspace_id: @primary_workspace.display_id, id: 123 })
          expect(response).to have_http_status(403)
        end

        it 'should not return a survey - when flag is not enabled' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
          get :show, controller_params({ workspace_id: @primary_workspace.display_id, id: 123 })
          expect(response).to have_http_status(403)
        end

        it 'when user has view_surveys privilege it allows show access and returns the survey' do
          allow_any_instance_of(User).to receive(:privilege?).with(:view_surveys).and_return(true)
          allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: survey))
          get :show, controller_params({ workspace_id: @primary_workspace.display_id, id: 123 })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          actual_response = parse_response(response.body)
          expect(actual_response['survey']['id']).to be_present
        end

        context 'global workspace' do
          it 'allows access to show for global workspace when user has only primary workspace access' do
            test_role = create_role(privilege_list: %w[:view_surveys])
            user = add_test_esm_agent(@account, role: test_role.id)
            log_in(user)
            @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
            FactoryBot.create_list(:csat_survey_trigger, 5)
            allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: survey))
            get :show, controller_params({ workspace_id: @account.global_workspace_from_cache.display_id, id: 123 })
            expect(response).to have_http_status(:ok)
          end
        end
      end
    end

    describe '# email embed' do
      it 'should return a email embed for an survey' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: { email_embed_code: Faker::Lorem.words(number: 10).join(' ') }))
        get :email_embed, controller_params({ workspace_id: @primary_workspace.display_id, id: '123' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['email_embed_code']).to be_present
      end

      it 'should not return a email embed for an survey when invalid id is sent' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 400))
        get :email_embed, controller_params({ workspace_id: @primary_workspace.display_id, id: 'invalid' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        actual_response = parse_response(response.body)
        expect(actual_response['success']).to be_falsey
      end

      context 'privilege' do
        it 'should not return a survey email embed' do
          restricted_user = create_dummy_customer
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          get :email_embed, controller_params({ workspace_id: @primary_workspace.display_id, id: 123 })
          expect(response).to have_http_status(403)
        end

        it 'should not return a survey email embed - when flag is not enabled' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
          get :show, controller_params({ workspace_id: @primary_workspace.display_id, id: 123 })
          expect(response).to have_http_status(403)
        end
      end
    end

    describe '# placeholders' do
      it 'should return a transactional placeholders' do
        get :placeholders, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['placeholders'].map { |placeholder| placeholder['id'] }).to be_eql(%w(tickets ticket_fields service_item helpdesk requester))
      end

      it 'should return a transactional placeholders without service_item - service_catalog disabled (Starter plan)' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(false)
        get :placeholders, controller_params({ workspace_id: @primary_workspace.display_id })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['placeholders'].map { |placeholder| placeholder['id'] }).to be_eql(%w(tickets ticket_fields helpdesk requester))
      end

      it 'should return a scheduled placeholders' do
        get :placeholders, controller_params({ workspace_id: @primary_workspace.display_id, filter: Constants::SCHEDULED })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['placeholders'].map { |placeholder| placeholder['id'] }).to be_eql(%w(user helpdesk))
      end

      it 'should return a scheduled placeholders if msp plugin is enabled' do
        allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(true))
        get :placeholders, controller_params({ workspace_id: @primary_workspace.display_id, filter: Constants::SCHEDULED })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(parsed_response['placeholders'].map { |placeholder| placeholder['id'] }).to be_eql(%w(user helpdesk))
      end

      it 'should not return a placeholders when invalid param is sent' do
        get :placeholders, controller_params({ workspace_id: @primary_workspace.display_id, invalid_param: Time.now.to_i})
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      context 'privilege' do
        it 'should not return placeholders without view_triggers privilege' do
          restricted_user = create_dummy_customer
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          get :placeholders, controller_params({ workspace_id: @primary_workspace.display_id })
          expect(response).to have_http_status(403)
        end

        it 'should not return placeholders if feature flag is disabled' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
          get :placeholders, controller_params({ workspace_id: @primary_workspace.display_id })
          expect(response).to have_http_status(403)
        end

        it 'when user has view_triggers privilege, it allows access to placeholders' do
          allow_any_instance_of(User).to receive(:privilege?).with(:view_triggers).and_return(true)
          get :placeholders, controller_params({ workspace_id: @primary_workspace.display_id })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
          expect(parsed_response['placeholders']).to be_present
        end
      end
    end

    describe '# upload-images' do
      before(:each) do
        allow_any_instance_of(Portal).to receive(:logo_url_from_cache).and_return('http://something.com/images/logo.svg')
        allow_any_instance_of(Portal).to receive(:favicon_url_from_cache).and_return('http://something.com/images/favicon.png')
        allow_any_instance_of(OpenURI::OpenRead).to receive(:read).and_return('random_file_content')
        allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200))
      end

      it 'should upload images (logo and favicon)' do
        expect(SurveyService).to receive(:call).twice.and_call_original
        put :upload_images, controller_params({ workspace_id: @primary_workspace.display_id, id: 'test_survey' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should execute successfully if logos are not present' do
        allow_any_instance_of(Portal).to receive(:favicon_url_from_cache).and_return(nil)
        allow_any_instance_of(Portal).to receive(:logo_url_from_cache).and_return(nil)
        expect(SurveyService).to_not receive(:call)
        put :upload_images, controller_params({ workspace_id: @primary_workspace.display_id, id: 'test_survey' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should execute successfully if logos are relative paths' do
        allow_any_instance_of(Portal).to receive(:favicon_url_from_cache).and_return('/images/favicon.png')
        allow_any_instance_of(Portal).to receive(:logo_url_from_cache).and_return('/images/logo.png')
        put :upload_images, controller_params({ workspace_id: @primary_workspace.display_id, id: 'test_survey' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return 400 when survey serv returns 400' do
        allow_any_instance_of(SurveyService).to receive(:call).and_return({ success: false })
        put :upload_images, controller_params({ workspace_id: @primary_workspace.display_id, id: 'test_survey' })
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return success response if images do not exist in specified URL (no action)' do
        allow_any_instance_of(OpenURI::OpenRead).to receive(:read).and_raise(OpenURI::HTTPError.new('404 Not Found', StandardError.new(404)))
        put :upload_images, controller_params({ workspace_id: @primary_workspace.display_id, id: 'test_survey' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      context 'privilege' do
        it 'should not upload images without required privileges' do
          restricted_user = create_dummy_customer
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_user.single_access_token, 'X')
          put :upload_images, controller_params({ workspace_id: @primary_workspace.display_id, id: 'test_survey' })
          expect(response).to have_http_status(403)
        end

        it 'should not upload images if feature flag is disabled' do
          allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(false))
          put :upload_images, controller_params({ workspace_id: @primary_workspace.display_id, id: 'test_survey' })
          expect(response).to have_http_status(403)
        end

        it 'when user has manage_customer_satisfaction_surveys privilege, it allows uploading images' do
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_customer_satisfaction_surveys).and_return(true)
          put :upload_images, controller_params({ workspace_id: @primary_workspace.display_id, id: 'test_survey' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'when user has create_surveys privilege, it allows uploading images' do
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_customer_satisfaction_surveys).and_return(false)
          allow_any_instance_of(User).to receive(:privilege?).with(:create_surveys).and_return(false)
          put :upload_images, controller_params({ workspace_id: @primary_workspace.display_id, id: 'test_survey' })
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        end
      end
    end
  end
end
