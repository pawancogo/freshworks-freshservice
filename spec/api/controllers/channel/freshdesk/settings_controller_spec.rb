# frozen_string_literal: true
require 'spec_helper'
module Channel
  module Freshdesk
    RSpec.describe SettingsController, type: :controller, v2_controller: true do
      include JsonPattern
      include FdIntegrationHelper
      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
        @admin_agent = @account.all_users.joins(:user_roles).where('user_roles.role_id = 1').first
        allow(::Channel::Freshdesk::SettingsController).to receive(:current_user_session).and_return(false)
      end
      def request_params
        { version: '_', format: :json }
      end
      it 'link account with different domain name' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         @controller.request.env['HTTP_AUTHORIZATION'] = auth_token("#{SecureRandom.hex(4)}.freshservice.com")
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         assert_response(401)
         match_json(request_error_pattern(:unauthorized_error)))
      end
      it 'link account valid token' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         assert_response(200)
         link_response_pattern(JSON.parse(response.body)))
      end
      it 'link account invalid api token' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         post(:link_account, params: construct_params(api_token: SecureRandom.hex(8), fd_domain: @account.full_domain)[:params])
         assert_response(401)
         match_json(request_error_pattern(:invalid_credentials)))
      end
      it 'link account invalid jwt token' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         @controller.request.env['HTTP_AUTHORIZATION'] = 'Token #{Faker::Name.name}'
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         assert_response(401)
         match_json(request_error_pattern(:unauthorized_error)))
      end
      it 'link account validation error' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, api_key: SecureRandom.hex(8), fd_domain: @account.full_domain)[:params])
         match_json([bad_request_error_pattern('api_key', :invalid_field)])
         assert_response(400))
      end
      it 'link account sanitize params' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: ("http://#{@account.full_domain}"))[:params])
         assert_response(200)
         link_response_pattern(JSON.parse(response.body)))
      end
      it 'link account sanitize params of https' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: ("https://#{@account.full_domain}"))[:params])
         assert_response(200)
         link_response_pattern(JSON.parse(response.body)))
      end
      it 'handles the absence of fd_domain while link account sanitize params' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
        post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token)[:params])
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
      it 'link account throw error for account linked' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(true)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         JSON.parse(response.body)['code'].eql?('fd_account_linked')
         assert_response(400))
      end
      it 'link account without privilege' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         assert_response(403)
         match_json(request_error_pattern(:access_denied)))
      end
      it 'unlink account' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         req_client = Response.new(:body, 200)
         allow_any_instance_of(FreshRequest::Client).to receive(:delete).and_return(FreshRequest::Response.new(req_client))
         delete(:unlink_account, params: construct_params({})[:params])
         assert_response(200))
        match_json('success' => true, 'status_code' => 200)
      end
      class Response
        attr_accessor :body, :status, :response_headers

        def initialize(body, status)
          @body = body
          @status = status
          @response_headers = {}
        end
      end
      it 'link account exception with domain error handling' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         expect_any_instance_of(::Freshdesk::IncidentHelperMethods).to receive(:jwt_decode64).and_raise(ArgumentError)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: "#{SecureRandom.hex(4)}.freshdesk.com")[:params])
         assert_response(401))
      end
      it 'fd account link valid token' do
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:allowed_access_to?).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:fd_domain_exists?).and_return(true)
        response_body = { product_integration: ({ id: Faker::Number.digit }) }.deep_stringify_keys!
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:request_client).and_return(Response.new(response_body, 200))
        allow_any_instance_of(Channel::Freshdesk::Response).to receive(:post).and_return(Response.new(response_body, 200))
        @account.freshdesk_account&.destroy
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:install_or_update_application).and_return(true)
        post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
        assert_response(200)
        match_json(success: true, status_code: 200)
      end
      it 'fd account link valid token without install_or_update_application' do
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:allowed_access_to?).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:fd_domain_exists?).and_return(true)
        response_body = { product_integration: ({ id: Faker::Number.digit }) }.deep_stringify_keys!
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:request_client).and_return(Response.new(response_body, 200))
        allow_any_instance_of(Channel::Freshdesk::Response).to receive(:post).and_return(Response.new(response_body, 200))
        @account.freshdesk_account&.destroy
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:install_or_update_application).and_return(false)
        post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
        assert_response(200)
      end
      it 'fd account link with errors' do
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:allowed_access_to?).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:fd_domain_exists?).and_return(true)
        response_body = { errors: ([{ message: 'Freshservice integration already enabled', field: 'fd_domain' }]) }.deep_stringify_keys!
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:request_client).and_return(Response.new(response_body, 400))
        allow_any_instance_of(Channel::Freshdesk::Response).to receive(:post).and_return(Response.new(response_body, 400))
        @account.freshdesk_account&.destroy
        post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
        assert_response(400)
        match_json(success: false, error_message: :already_integrated)
      end
      it 'fd account link with invalid creds' do
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:allowed_access_to?).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:fd_domain_exists?).and_return(true)
        response_body = { code: 'invalid_credentials' }.deep_stringify_keys!
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:request_client).and_return(Response.new(response_body, 400))
        allow_any_instance_of(Channel::Freshdesk::Response).to receive(:post).and_return(Response.new(response_body, 400))
        @account.freshdesk_account&.destroy
        post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
        assert_response(400)
        match_json(success: false, error_message: :invalid_authkey)
      end
      it 'fd account link with other errors' do
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:allowed_access_to?).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:fd_domain_exists?).and_return(true)
        response_body = { code: 'other_errors', message: 'error while linking freshdesk account' }.deep_stringify_keys!
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:request_client).and_return(Response.new(response_body, 400))
        allow_any_instance_of(Channel::Freshdesk::Response).to receive(:post).and_return(Response.new(response_body, 400))
        @account.freshdesk_account&.destroy
        post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
        assert_response(400)
        match_json(success: false, error_message: :some_other_error)
      end
      it 'fd account link with exception' do
        (allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
         allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:allowed_access_to?).and_return(true)
         allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:fd_domain_exists?).and_return(true)
         @account.freshdesk_account&.destroy
         expect_any_instance_of(FreshRequest::Client).to receive(:post).and_raise(ArgumentError)
         post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         assert_response(500)
         match_json(message: 'We\'re sorry, but something went wrong.'))
      end
      it 'fd account link returns 404 when Freshdesk domain does not exist' do
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:allowed_access_to?).and_return(true)
        allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:fd_domain_exists?).and_return(false)
        @account.freshdesk_account&.destroy
        post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
        assert_response(404)
        match_json(request_error_pattern(:fd_domain_not_found))
      end

      describe 'link_fd_account domain validation via check-domain request' do
        let(:validation_base_url) { ::Freshdesk::Constants::FD_CHECK_DOMAIN_BASE_URL }

        def fresh_request_wrap(body, status)
          FreshRequest::Response.new(Response.new(body, status))
        end

        before do
          allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
          allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:allowed_access_to?).and_return(true)
          @account.freshdesk_account&.destroy
        end

        it 'returns 404 when domain validation GET returns non-2xx status' do
          client_get = double('fd_domain_get_client', get: fresh_request_wrap({}, 502))
          allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:request_client) do |_ctl, url, *_args|
            expect(url.to_s).to start_with(validation_base_url)
            client_get
          end
          post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: 'https://tenant.freshdesk.com')[:params])
          assert_response(404)
          match_json(request_error_pattern(:fd_domain_not_found))
        end

        it 'returns 404 when domain validation response body is not a Hash' do
          client_get = double('fd_domain_get_client', get: fresh_request_wrap('not-a-hash', 200))
          allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:request_client) do |_ctl, url, *_args|
            expect(url.to_s).to start_with(validation_base_url)
            client_get
          end
          post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: 'https://tenant.freshdesk.com')[:params])
          assert_response(404)
          match_json(request_error_pattern(:fd_domain_not_found))
        end

        it 'returns 404 when domain validation reports domain_exist false' do
          client_get = double('fd_domain_get_client', get: fresh_request_wrap({ 'domain_exist' => false }, 200))
          allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:request_client) do |_ctl, url, *_args|
            expect(url.to_s).to start_with(validation_base_url)
            client_get
          end
          post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: 'https://tenant.freshdesk.com')[:params])
          assert_response(404)
          match_json(request_error_pattern(:fd_domain_not_found))
        end

        it 'returns 404 when domain validation GET raises StandardError' do
          client_get = double('fd_domain_get_client')
          allow(client_get).to receive(:get).and_raise(StandardError.new('network error'))
          allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:request_client) do |_ctl, url, *_args|
            expect(url.to_s).to start_with(validation_base_url)
            client_get
          end
          post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: 'https://tenant.freshdesk.com')[:params])
          assert_response(404)
          match_json(request_error_pattern(:fd_domain_not_found))
        end

        it 'links account when domain validation returns domain_exist true' do
          response_body = { product_integration: ({ id: Faker::Number.digit }) }.deep_stringify_keys!
          client_get = double('fd_domain_get_client', get: fresh_request_wrap({ 'domain_exist' => true }, 200))
          post_client = double('fd_link_post_client', post: Response.new(response_body, 200))
          allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:request_client) do |_ctl, url, *_args|
            if url.to_s.start_with?(validation_base_url)
              client_get
            else
              post_client
            end
          end
          allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:install_or_update_application).and_return(true)
          post(:link_fd_account, params: construct_params(api_key: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
          assert_response(200)
          match_json(success: true, status_code: 200)
        end
      end

      describe 'private Freshdesk domain validation helpers' do
        before do
          allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
          allow_any_instance_of(::Channel::Freshdesk::SettingsController).to receive(:allowed_access_to?).and_return(true)
        end

        it '#validate_fd_domain_exists logs skip when fd_domain is blank' do
          expect(Rails.logger).to receive(:info).with('[Freshdesk link_fd_account] Skipping domain validation: fd_domain is blank')
          allow(@controller).to receive(:params).and_return(ActionController::Parameters.new(setting: { fd_domain: '' }))
          allow(@controller).to receive(:cname).and_return('setting')
          @controller.send(:validate_fd_domain_exists)
        end

        it '#validate_fd_domain_exists skips when params[cname] is nil (safe navigation on fd_domain)' do
          expect(Rails.logger).to receive(:info).with('[Freshdesk link_fd_account] Skipping domain validation: fd_domain is blank')
          allow(@controller).to receive(:params).and_return(ActionController::Parameters.new({}))
          allow(@controller).to receive(:cname).and_return('setting')
          @controller.send(:validate_fd_domain_exists)
        end

        it '#freshdesk_domain_host returns host for https URL' do
          expect(@controller.send(:freshdesk_domain_host, 'https://mine.freshdesk.com')).to eq('mine.freshdesk.com')
        end

        it '#freshdesk_domain_host returns original string when URI has no host component' do
          expect(@controller.send(:freshdesk_domain_host, 'mine.freshdesk.com')).to eq('mine.freshdesk.com')
        end

        it '#freshdesk_domain_host rescues invalid URI and returns original input' do
          expect(@controller.send(:freshdesk_domain_host, 'http://[')).to eq('http://[')
        end

        it '#domain_validation_digest returns stable MD5 hex HMAC' do
          url = 'https://example.com/validate'
          key = ::Freshdesk::Constants::ACCOUNT_VALIDATION_DIGEST
          first = @controller.send(:domain_validation_digest, url, key)
          second = @controller.send(:domain_validation_digest, url, key)
          expect(first).to eq(second)
          expect(first.length).to eq(32)
        end

        it '#domain_validation_request_url escapes domain and includes digest query param' do
          built = @controller.send(:domain_validation_request_url, 'https://x.com/check', 'my desk.com', 'abc123')
          expect(built).to include(CGI.escape('my desk.com'))
          expect(built).to end_with('digest=abc123')
        end

        it '#domain_validation_success? is false for non-success HTTP status' do
          resp = FreshRequest::Response.new(Response.new({ 'domain_exist' => true }, 500))
          expect(@controller.send(:domain_validation_success?, resp, 'host.test')).to be false
        end

        it '#domain_validation_success? is false when body is not a Hash' do
          resp = FreshRequest::Response.new(Response.new('x', 200))
          expect(@controller.send(:domain_validation_success?, resp, 'host.test')).to be false
        end

        it '#domain_validation_success? is true when domain_exist is truthy' do
          resp = FreshRequest::Response.new(Response.new({ 'domain_exist' => true }, 200))
          expect(@controller.send(:domain_validation_success?, resp, 'host.test')).to be true
        end

        it '#domain_validation_success? is false when domain_exist is false' do
          resp = FreshRequest::Response.new(Response.new({ 'domain_exist' => false }, 200))
          expect(@controller.send(:domain_validation_success?, resp, 'host.test')).to be false
        end
      end

      it 'link account exception' do
        (expect_any_instance_of(Channel::Freshdesk::SettingsController).to receive(:install_or_update_application).and_raise(ArgumentError)
         allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         match_json('message' => 'We\'re sorry, but something went wrong.')
         assert_response(500))
      end
      it 'link account false positive' do
        (allow_any_instance_of(Channel::Freshdesk::SettingsController).to receive(:install_or_update_application).and_return(false)
         allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         match_json('success' => false, 'status_code' => 400)
         assert_response(400))
      end
      it 'unlink account exception' do
        (expect_any_instance_of(Account).to receive(:freshdesk_account).and_raise(ArgumentError)
         put(:unlink_account, params: construct_params({})[:params])
         assert_response(500)
         match_json('message' => 'We\'re sorry, but something went wrong.'))
      end
      it 'unlink account false positive' do
        (allow_any_instance_of(Channel::Freshdesk::SettingsController).to receive(:freshdesk_account).and_return(false)
         put(:unlink_account, params: construct_params({})[:params])
         match_json('success' => false, 'status_code' => 400)
         assert_response(400))
      end
      it 'update config success case' do
        put(:update_config, params: construct_params(fd_domain: @account.full_domain, integration_id: @account.id)[:params])
        assert_response(200)
        match_json('success' => true, 'status_code' => 200)
      end
      it 'update config false positive' do
        (allow_any_instance_of(Channel::Freshdesk::SettingsController).to receive(:install_or_update_application).and_return(false)
         put(:update_config, params: construct_params(fd_domain: @account.full_domain, integration_id: @account.id)[:params])
         match_json('success' => false, 'status_code' => 400)
         assert_response(400))
      end
      it 'update config exception' do
        (expect_any_instance_of(Channel::Freshdesk::SettingsController).to receive(:install_or_update_application).and_raise(ArgumentError)
         put(:update_config, params: construct_params(fd_domain: @account.full_domain, integration_id: @account.id)[:params])
         assert_response(500)
         match_json('message' => 'We\'re sorry, but something went wrong.'))
      end
      it 'field mapping response success' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
        post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
        allow(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
        resp_body = [{'name' => 'field1', 'label' => 'Field 1', 'choices' => [{'value' => 'value1', 'label' => 'Value 1'}, {'value' => 'value2', 'label' => 'Value 2'}]}, {'name' => 'field2', 'label' => 'Field 2', 'choices' => [{'value' => 'value3', 'label' => 'Value 3'}, {'value' => 'value4', 'label' => 'Value 4'}]}]
        resp = Response.new(resp_body, 200)
        allow_any_instance_of(FreshRequest::Client).to receive(:get).and_return(FreshRequest::Response.new(resp))
        fd_tkt_field_mapping = @account.ticket_fields_from_cache.each_with_object({}) { |field, hsh| hsh[field.name] = field.label }
        FIELD_MAPPING_RESP = {'product_integration' => {'id' => 123, 'destination_product' => 'FRESHSERVICE', 'destination_product_domain' => 'https://bookupshow.freshservice.com', 'status' => 'ACTIVE', 'mapping' => [{'entity_name' => 'ticket', 'field_mapping' => [{'source_field' => 'subject', 'destination_field' => 'subject', 'source_field_type' => 'default_subject', 'destination_field_type' => 'default_subject', 'sync_direction' => 0}, {'source_field' => 'priority', 'destination_field' => 'priority', 'source_field_type' => 'default_priority', 'destination_field_type' => 'default_priority', 'sync_direction' => 1}, {'source_field' => 'status', 'destination_field' => 'status', 'source_field_type' => 'default_status', 'destination_field_type' => 'default_status', 'sync_direction' => 2, 'choices_map' => [{'value' => [1, 3], 'name' => ['Being Processed', 'Open']}, {'value' => [4, 4], 'name' => %w[Resolved Resolved]}]}, {'source_field' => 'impact', 'destination_field' => 'impact', 'source_field_type' => 'default_impact', 'destination_field_type' => 'default_impact', 'sync_direction' => 0, 'choices_map' => [{'value' => [1, 3], 'name' => %w[Low Low]}, {'value' => [4, 4], 'name' => %w[Medium Medium]}]}]}], 'settings' => {'is_sync_enabled' => true}}}
        allow(::Channel::Freshdesk::SettingsController).to receive(:fd_field_mapping).and_return(FIELD_MAPPING_RESP)
        allow(::Channel::Freshdesk::SettingsController).to receive(:fd_ticket_field_mapping).and_return(fd_tkt_field_mapping)
        allow(Account.current).to receive(:urgency_impact_present?).and_return(true)
        request.headers['run-as-user'] = @admin_agent.id
        get(:field_mapping, params: controller_params({})[:params])
        assert_response(200)
        mapping_response = JSON.parse(response.body)
        match_json(field_mapping_pattern(mapping_response))
      end
      it 'field mapping response exception' do
        expect_any_instance_of(Account).to receive(:freshdesk_account).and_raise(ArgumentError)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
        post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
        allow(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
        resp = Response.new(:body, :status)
        allow_any_instance_of(FreshRequest::Client).to receive(:get).and_return(FreshRequest::Response.new(resp))
        fd_tkt_field_mapping = @account.ticket_fields_from_cache.each_with_object({}) { |field, hsh| hsh[field.name] = field.label }
        FIELD_MAPPING_RESP = {'product_integration' => {'id' => 123, 'destination_product' => 'FRESHSERVICE', 'destination_product_domain' => 'https://bookupshow.freshservice.com', 'status' => 'ACTIVE', 'mapping' => [{'entity_name' => 'ticket', 'field_mapping' => [{'source_field' => 'subject', 'destination_field' => 'subject', 'source_field_type' => 'default_subject', 'destination_field_type' => 'default_subject', 'sync_direction' => 0}, {'source_field' => 'priority', 'destination_field' => 'priority', 'source_field_type' => 'default_priority', 'destination_field_type' => 'default_priority', 'sync_direction' => 1}, {'source_field' => 'status', 'destination_field' => 'status', 'source_field_type' => 'default_status', 'destination_field_type' => 'default_status', 'sync_direction' => 2, 'choices_map' => [{'value' => [1, 3], 'name' => ['Being Processed', 'Open']}, {'value' => [4, 4], 'name' => %w[Resolved Resolved]}]}, {'source_field' => 'impact', 'destination_field' => 'impact', 'source_field_type' => 'default_impact', 'destination_field_type' => 'default_impact', 'sync_direction' => 0, 'choices_map' => [{'value' => [1, 3], 'name' => %w[Low Low]}, {'value' => [4, 4], 'name' => %w[Medium Medium]}]}]}], 'settings' => {'is_sync_enabled' => true}}}
        allow(::Channel::Freshdesk::SettingsController).to receive(:fd_field_mapping).and_return(FIELD_MAPPING_RESP)
        allow(::Channel::Freshdesk::SettingsController).to receive(:fd_ticket_field_mapping).and_return(fd_tkt_field_mapping)
        request.headers['run-as-user'] = @admin_agent.id
        get(:field_mapping, params: controller_params({})[:params])
        assert_response(500)
        match_json('message' => 'We\'re sorry, but something went wrong.')
      end
      it 'field mapping response success without choices' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
        post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
        allow(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
        resp_body = [{'name' => 'field1', 'label' => 'Field 1'}, {'name' => 'field2', 'label' => 'Field 2'}]
        resp = Response.new(resp_body, 200)
        allow_any_instance_of(FreshRequest::Client).to receive(:get).and_return(FreshRequest::Response.new(resp))
        fd_tkt_field_mapping = @account.ticket_fields_from_cache.each_with_object({}) { |field, hsh| hsh[field.name] = field.label }
        FIELD_MAPPING_RESP = {'product_integration' => {'id' => 123, 'destination_product' => 'FRESHSERVICE', 'destination_product_domain' => 'https://bookupshow.freshservice.com', 'status' => 'ACTIVE', 'mapping' => [{'entity_name' => 'ticket', 'field_mapping' => [{'source_field' => 'subject', 'destination_field' => 'subject', 'source_field_type' => 'default_subject', 'destination_field_type' => 'default_subject', 'sync_direction' => 0}, {'source_field' => 'priority', 'destination_field' => 'priority', 'source_field_type' => 'default_priority', 'destination_field_type' => 'default_priority', 'sync_direction' => 1}, {'source_field' => 'status', 'destination_field' => 'status', 'source_field_type' => 'default_status', 'destination_field_type' => 'default_status', 'sync_direction' => 2, 'choices_map' => [{'value' => [1, 3], 'name' => ['Being Processed', 'Open']}, {'value' => [4, 4], 'name' => %w[Resolved Resolved]}]}, {'source_field' => 'impact', 'destination_field' => 'impact', 'source_field_type' => 'default_impact', 'destination_field_type' => 'default_impact', 'sync_direction' => 0, 'choices_map' => [{'value' => [1, 3], 'name' => %w[Low Low]}, {'value' => [4, 4], 'name' => %w[Medium Medium]}]}]}], 'settings' => {'is_sync_enabled' => true}}}
        allow(::Channel::Freshdesk::SettingsController).to receive(:fd_field_mapping).and_return(FIELD_MAPPING_RESP)
        allow(::Channel::Freshdesk::SettingsController).to receive(:fd_ticket_field_mapping).and_return(fd_tkt_field_mapping)
        request.headers['run-as-user'] = @admin_agent.id
        get(:field_mapping, params: controller_params({})[:params])
        assert_response(200)
        mapping_response = JSON.parse(response.body)
        match_json(field_mapping_pattern(mapping_response))
      end
      it 'field mapping response' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         allow(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
         resp = Response.new([], 200)
         allow_any_instance_of(FreshRequest::Client).to receive(:get).and_return(FreshRequest::Response.new(resp))
         request.headers['run-as-user'] = @admin_agent.id
         get(:field_mapping, params: controller_params({})[:params])
         assert_response(200))
      end
      it 'unlink fd account' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         req_client = Response.new(:body, 200)
         allow_any_instance_of(FreshRequest::Client).to receive(:delete).and_return(FreshRequest::Response.new(req_client))
         request.headers['run-as-user'] = @admin_agent.id
         delete(:unlink_fd_account, params: construct_params({})[:params])
         assert_response(200))
      end
      it 'unlink fd account when fd returns 403' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         req_client = Response.new(:body, 403)
         allow_any_instance_of(FreshRequest::Client).to receive(:delete).and_return(FreshRequest::Response.new(req_client))
         request.headers['run-as-user'] = @admin_agent.id
         delete(:unlink_fd_account, params: construct_params({})[:params])
         assert_response(200))
      end
      it 'unlink fd account error case' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         req_client = Response.new(:body, :status)
         req_client.status = 405
         allow_any_instance_of(FreshRequest::Client).to receive(:delete).and_return(FreshRequest::Response.new(req_client))
        request.headers['run-as-user'] = @admin_agent.id
         delete(:unlink_fd_account, params: construct_params({})[:params])
         assert_response(400))
      end
      it 'unlink fd account exception' do
        (allow_any_instance_of(User).to receive(:privilege?).and_return(true)
         allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
         post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, fd_domain: @account.full_domain)[:params])
         expect_any_instance_of(FreshRequest::Client).to receive(:delete).and_raise(ArgumentError)
        request.headers['run-as-user'] = @admin_agent.id
         delete(:unlink_fd_account, params: construct_params({})[:params])
         assert_response(500)
         match_json(message: 'We\'re sorry, but something went wrong.'))
      end
      it 'field mapping response with error' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(Account).to receive(:freshdesk_linked?).and_return(false)
        post(:link_account, params: construct_params(api_token: @admin_agent.single_access_token, api_key: SecureRandom.hex(8), fd_domain: @account.full_domain)[:params])
        match_json([bad_request_error_pattern('api_key', :invalid_field)])
        assert_response(400)
        allow(::Channel::Freshdesk::SettingsController).to receive(:check_privilege).and_return(true)
        resp = Response.new(:body, 400)
        allow_any_instance_of(FreshRequest::Client).to receive(:get).and_return(FreshRequest::Response.new(resp))
        fd_tkt_field_mapping = @account.ticket_fields_from_cache.each_with_object({}) { |field, hsh| hsh[field.name] = field.label }
        FIELD_MAPPING_RESP = {'product_integration' => {'id' => 123, 'destination_product' => 'FRESHSERVICE', 'destination_product_domain' => 'https://bookupshow.freshservice.com', 'status' => 'ACTIVE', 'mapping' => [{'entity_name' => 'ticket', 'field_mapping' => [{'source_field' => 'subject', 'destination_field' => 'subject', 'source_field_type' => 'default_subject', 'destination_field_type' => 'default_subject', 'sync_direction' => 0}, {'source_field' => 'priority', 'destination_field' => 'priority', 'source_field_type' => 'default_priority', 'destination_field_type' => 'default_priority', 'sync_direction' => 1}, {'source_field' => 'status', 'destination_field' => 'status', 'source_field_type' => 'default_status', 'destination_field_type' => 'default_status', 'sync_direction' => 2, 'choices_map' => [{'value' => [1, 3], 'name' => ['Being Processed', 'Open']}, {'value' => [4, 4], 'name' => %w[Resolved Resolved]}]}, {'source_field' => 'impact', 'destination_field' => 'impact', 'source_field_type' => 'default_impact', 'destination_field_type' => 'default_impact', 'sync_direction' => 0, 'choices_map' => [{'value' => [1, 3], 'name' => %w[Low Low]}, {'value' => [4, 4], 'name' => %w[Medium Medium]}]}]}], 'settings' => {'is_sync_enabled' => true}}}
        allow(::Channel::Freshdesk::SettingsController).to receive(:fd_field_mapping).and_return(FIELD_MAPPING_RESP)
        allow(::Channel::Freshdesk::SettingsController).to receive(:fd_ticket_field_mapping).and_return(fd_tkt_field_mapping)
        get(:field_mapping, params: controller_params({})[:params])
      end

      describe '#force_jwt_auth_except_actions' do
        it 'returns Freshdesk::Constants::USER_SESSION_ACTIONS' do
          expect(@controller.safe_send(:force_jwt_auth_except_actions)).to eq(::Freshdesk::Constants::USER_SESSION_ACTIONS)
        end
      end

      describe 'user session actions validations' do
        before do
          allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(true)
          allow(@controller.request).to receive(:path).and_return(ApplicationConcern::CHANNEL_NAMESPACE + 'freshdesk/settings')
        end

        context 'when CHANNEL_API_JWT_ENFORCED is set' do
          ::Freshdesk::Constants::USER_SESSION_ACTIONS.each do |action_name|
            it "does not force JWT auth for #{action_name} (allows user session)" do
              allow(@controller).to receive(:action_name).and_return(action_name)
              expect(@controller.safe_send(:force_jwt_auth?)).to be false
            end
          end

          %w[link_account unlink_account update_config].each do |action_name|
            it "forces JWT auth for #{action_name} (rejects user session)" do
              allow(@controller).to receive(:action_name).and_return(action_name)
              expect(@controller.safe_send(:force_jwt_auth?)).to be true
            end
          end
        end

        context 'when CHANNEL_API_JWT_ENFORCED is not set (legacy flow)' do
          before do
            allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(false)
          end

          it 'does not force JWT auth for any action' do
            %w[link_fd_account unlink_fd_account field_mapping link_account unlink_account update_config].each do |action|
              allow(@controller).to receive(:action_name).and_return(action)
              expect(@controller.safe_send(:force_jwt_auth?)).to be false
            end
          end
        end
      end
    end
  end
end
