require 'spec_helper'
module Channel
  module Marketplace
    RSpec.describe OrchestrationConfigController, type: :controller, v2_controller: true do
      include ::OrchConfigHelper
      include ::Itil::CredentialsConstants
      include ::CredentialsHelper
      before do
        setup
        stub_private_api
        @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
      end

      def request_params
        { :version => "_", :format => :json }
      end

      describe '#force_jwt_auth_except_actions' do
        it 'returns only search as the excepted action' do
          expect(@controller.safe_send(:force_jwt_auth_except_actions)).to eq(%i[search])
        end
      end

      describe '#force_jwt_auth?' do
        before do
          allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(true)
          allow(@controller).to receive(:channel_api?).and_return(true)
        end

        context 'when action is search' do
          it 'returns false (search is excepted from forced JWT)' do
            allow(@controller).to receive(:action_name).and_return('search')
            expect(@controller.safe_send(:force_jwt_auth?)).to be false
          end
        end

        context 'when action is get_credential' do
          it 'returns true (get_credential is not excepted from forced JWT)' do
            allow(@controller).to receive(:action_name).and_return('get_credential')
            expect(@controller.safe_send(:force_jwt_auth?)).to be true
          end
        end
      end

      it "throws error if invalid params" do
        get(:seedable_data, controller_params(:types => "service_items"))
        assert_response(400)
      end
      it "throws error if invalid module" do
        get(:seedable_data, controller_params(:type => "service_items_1"))
        assert_response(400)
      end
      it "throws error if invalid app" do
        get(:seedable_data, controller_params(:type => "service_items", :app_name => "service_items_1"))
        assert_response(400)
      end
      it "fetch credential basic auth" do
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['Basic Auth'], credential_data: { 'credentials' => { 'username' => SecureRandom.hex(16), 'password' => SecureRandom.hex(16) } }}
        @credential = create_test_credentials(options)
        get(:get_credential, controller_params(:credential_id => @credential.id))
        assert_response(200)
        @credential.destroy!
      end
      it "fetch credential api key" do
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['API Key'], credential_data: { 'credentials' => {'api_key' => SecureRandom.hex(16), 'api_value' => SecureRandom.hex(16) } } }
        @credential = create_test_credentials(options)
        get(:get_credential, controller_params(:credential_id => @credential.id))
        assert_response(200)
        @credential.destroy!
      end
      it "fetch credential oauth" do
        access_token = SecureRandom.hex(6)
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: { 'credentials' => {'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => 1 }, 'token' => {'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) }}, oauth_token: {'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) }}
        @credential = create_test_credentials(options)
        get(:get_credential, controller_params(:credential_id => @credential.id))
        assert_response(200)
        @credential.destroy!
      end
      it "throws error if invalid id" do
        access_token = SecureRandom.hex(6)
        options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0'], credential_data: { 'credentials' => {'client_id' => SecureRandom.hex(6), 'client_secret' => SecureRandom.hex(6), 'scope' => Faker::Lorem.words(number: 2).join(' '), 'grant_type' => Itil::CredentialsConstants::INVERTED_GRANT['auth_code'], 'req_type' => 1 }, 'token' => {'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) }}, oauth_token: {'access_token' => access_token, 'refresh_token' => SecureRandom.hex(6) }}
        @credential = create_test_credentials(options)
        get(:get_credential, controller_params(:credential_id => (@credential.id + 1)))
        assert_response(404)
        @credential.destroy!
      end
      def create_test_credentials(options)
        test_creds = Account.current.itil_credentials.new.tap do |credential|
          credential.name = options[:name]
          credential.credential_type = options[:credential_type]
          credential.credential_data = options[:credential_data].deep_stringify_keys!
          credential.last_updated_by = Account.current.users.first.id
          if options[:oauth_token].present? then
            credential.oauth_token = options[:oauth_token]
          end
          credential.active = 1
          credential.save
        end
        test_creds
      end
      it "esm search credentials" do
        begin
          (  primary_workspace = Account.current.workspaces.detect { |ws| ws.primary = true }
          primary_workspace.make_current
          get(:search, controller_params(:q => Faker::Lorem.words(number: 10).join(" ")))
          assert_response(200))
        ensure
        end
      end
    end
  end
end
