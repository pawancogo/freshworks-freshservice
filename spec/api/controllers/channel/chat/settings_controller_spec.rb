# frozen_string_literal: true
require 'spec_helper'
module Channel
  module Chat
    RSpec.describe SettingsController, type: :controller, v2_controller: true do
      FAKEKEY = 'a580924e-512c-4890-8586-094ca8d28740'.freeze
      before { setup }

      describe 'user session actions validations' do
        before do
          allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(true)
        end

        context 'when CHANNEL_API_JWT_ENFORCED is set' do
          %w[create update destroy config_data signup signup_status].each do |action_name|
            it "does not force JWT auth for #{action_name} (allows user session)" do
              allow(@controller).to receive(:action_name).and_return(action_name)
              expect(@controller.safe_send(:force_jwt_auth?)).to be false
            end
          end
        end

        context 'when CHANNEL_API_JWT_ENFORCED is not set (legacy flow)' do
          before do
            allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(false)
          end

          it 'does not force JWT auth for any action' do
            %w[create update destroy config_data signup signup_status].each do |action|
              allow(@controller).to receive(:action_name).and_return(action)
              expect(@controller.safe_send(:force_jwt_auth?)).to be false
            end
          end
        end
      end

      describe '#force_jwt_auth_except_actions' do
        it 'returns the expected user session actions' do
          expect(@controller.safe_send(:force_jwt_auth_except_actions)).to eq(%w[create update destroy config_data signup signup_status])
        end
      end

      context 'when app_id is valid' do
        it 'links the existing freshchat account with valid domain' do
          begin
            (
              allow_any_instance_of(Freshchat::Integration).to receive(:create).and_return(true)
              allow_any_instance_of(Freshchat::Integration).to receive(:domain).and_return('luffy.freshchat.com')
              post(:create, params: controller_params({ freshchat_account: ({ app_id: FAKEKEY, token: FAKEKEY }) }, false), format: :json)
              expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
            )
          ensure
          end
        end

        context 'when domain and token saved succesfully' do
          it 'able to retrive the domain through database' do
            allow_any_instance_of(Freshchat::Integration).to receive(:app_id_valid?).and_return(true)
            allow_any_instance_of(Freshchat::Integration).to receive(:domain).and_return('luffy.freshchat.com')
            post(:create, params: { freshchat_account: ({ app_id: FAKEKEY, token: FAKEKEY }) }, format: :json)
            expect('luffy.freshchat.com').to(eq(current_account.freshchat_configs[:domain]))
          end
        end
      end

      context 'when app_id is invalid' do
        it 'shows link error' do
          begin
            (
              allow_any_instance_of(Freshchat::Integration).to receive(:create).and_return(false)
              allow_any_instance_of(Freshchat::Integration).to receive(:errors).and_return('Problem in linking the account')
              post(:create, params: controller_params({ freshchat_account: ({ app_id: 'ae4393a7-6bd0-4fd0-ab0a-5f09534269b8', token: 'ae4393a7-6bd0-4fd0-ab0a-5f09534269b8' }) }, false), format: :json)
              expect(response.body.include?('link')).to(eq(true))
              assert_response(422)
            )
          ensure
          end
        end
      end

      it 'freshchat signup attribute missing response' do
        begin
          (
            response = double('SignupResponse', success?: false, body: { product_signup_response: { misc: { bundle_id: 'example_bundle_id' } } }, status: 400)
            allow(controller).to receive(:signup_freshchat_account).and_return(response)
            get :signup, format: :json
            expect(response.success?).to be_falsey
            assert_response(400)
          )
        ensure
        end
      end

      it 'freshchat signup' do
        begin
          (
            allow_any_instance_of(FreshchatProxy).to receive(:call).and_return(OpenStruct.new('body' => {'product_signup_response' => { 'account' => { 'domain' => Faker::Internet.url }, 'misc' => { 'userInfoList' => [{ 'appId' => FAKEKEY }], 'bundle_id' => Faker::Number.number(digits: 4) } }, 'status' => 200}, 'status' => 200, 'success?' => true))
            get(:signup, format: :json)
            assert_response(200)
          )
        ensure
        end
      end

      it 'freshchat signup error' do
        begin
          (
            allow_any_instance_of(FreshchatProxy).to receive(:call).and_return(OpenStruct.new('status' => 400, 'success?' => false))
            get(:signup, format: :json)
            assert_response(400)
          )
        ensure
        end
      end

      it 'freshchat signup freshid' do
        begin
          (
            allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return('true')
            allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
            allow_any_instance_of(Account).to receive(:organisation_domain).and_return(Faker::Name.name)
            allow_any_instance_of(User).to receive(:organisation_admin?).and_return('true')
            allow(Freshid::V2::Models::Organisation).to receive(:join_token).and_return(FAKEKEY)
            allow_any_instance_of(FreshchatProxy).to receive(:call).and_return(OpenStruct.new('status' => 400, 'success?' => false))
            get(:signup, format: :json)
            assert_response(400)
          )
        ensure
        end
      end

      it 'freshchat account link existing error with invalid params' do
        allow_any_instance_of(Freshchat::Integration).to receive(:create).and_return(false)
        allow_any_instance_of(Freshchat::Integration).to receive(:app_id_valid?).and_return(false)
        post(:create, params: controller_params({ freshchat_account: ({ app_id: FAKEKEY, token: FAKEKEY }) }, false), format: :json)
        assert_response(422)
      end

      it 'freshcat token link error' do
        begin
          (
            allow_any_instance_of(Freshchat::Integration).to receive(:create).and_return(false)
            allow_any_instance_of(Freshchat::Integration).to receive(:app_id_valid?).and_return(false)
            post(:create, params: controller_params({ freshchat_account: ({ app_id: 'ae4393a7-6bd0-4fd0-ab0a-5f09534269b8', token: 'ae4393a7-6bd0-4fd0-ab0a-5f09534269b8' }) }, false), format: :json)
            expect(JSON.parse(response.body)['message']).to(eq('Invalid app id or widget token'))
            assert_response(422)
          )
        ensure
        end
      end

      it 'freshchat account update' do
        put(:update, params: { freshchat_account: ({ portal_widget_enabled: 1 }) }, format: :json)
        assert_response(200)
      end

      it 'freshchat config data' do
        Integrations::Application.install_or_update(:freshchat, Account.current.id,  {})
        get(:config_data, format: :json)
        expect(nil).to_not(eq(response.body))
      end

      it 'freshchat delete account' do
        Integrations::Application.install_or_update(:freshchat, Account.current.id,  {})
        delete(:destroy, :format => :json)
        assert_response(200)
      end

      it 'freshchat signup_status' do
        get(:signup_status, format: :json)
        expect(response.status).to(eq(200))
        expect(response.body)
      end
    end
  end
end
