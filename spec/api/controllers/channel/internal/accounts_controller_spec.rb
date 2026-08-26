require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe AccountsController, type: :controller, v2_controller: true do
      include ::Channel::Internal::AuthHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      it 'account details' do
        get(:details, controller_params)
        response_data = JSON.parse(response.body)
        assert_response(200)
        expect(["helpdesk_name", "domain", "account_id", "account_status"]).to(eq(response_data["account"].keys))
        expect(Account.current.helpdesk_name).to(eq(response_data["account"]["helpdesk_name"]))
      end

      it 'account details with sideload options' do
        params = controller_params[:params]
        params[:include] = 'system_user_id'
        get(:details, {params: params})
        response_data = JSON.parse(response.body)
        expect(response).to have_http_status(:ok)
        expect(%w(helpdesk_name domain account_id account_status system_user_id)).to(eq(response_data['account'].keys))
        expect(Account.current.helpdesk_name).to(eq(response_data['account']['helpdesk_name']))
      end

      it 'account details with invalid sideload options' do
        params = controller_params[:params]
        params[:include] = 'system_user'
        get(:details, { params: params })
        expect(response).to have_http_status(:bad_request)
      end

      it 'show' do
        get :show, params: controller_params(id: current_account.id)[:params]
        response_data = JSON.parse(response.body)
        assert_response(200)
        expect(%w[name full_domain id status plan_name time_zone]).to(eq(response_data['account'].keys))
        expect(Account.current.helpdesk_name).to(eq(response_data['account']['name']))
        expect(Account.current.full_domain).to(eq(response_data['account']['full_domain']))
        expect(Account.current.id).to(eq(response_data['account']['id']))
        expect(Account.current.subscription_from_cache.state).to(eq(response_data['account']['status']))
        expect(Account.current.subscription_from_cache.subscription_plan.name).to(eq(response_data['account']['plan_name']))
        expect(Account.current.time_zone).to(eq(response_data['account']['time_zone']))
        expect(response_data['account']['erm_ftrs'].present?).to(eq(false))
      end

      it 'show with journey_erm' do
        params = controller_params(id: current_account.id)[:params]
        params[:include] = 'journey_erm'
        get(:show, { params: params })
        response_data = JSON.parse(response.body)
        assert_response(200)
        expect(response_data['account'].keys).to(eq(%w[name full_domain id status plan_name time_zone erm_ftrs]))
        expect(response_data['account']['name']).to(eq(Account.current.helpdesk_name))
        expect(response_data['account']['full_domain']).to(eq(Account.current.full_domain))
        expect(response_data['account']['id']).to(eq(Account.current.id))
        expect(response_data['account']['status']).to(eq(Account.current.subscription_from_cache.state))
        expect(response_data['account']['plan_name']).to(eq(Account.current.subscription_from_cache.subscription_plan.name))
        expect(response_data['account']['time_zone']).to(eq(Account.current.time_zone))
        expect(response_data['account']['erm_ftrs'].present?).to(eq(true))
        expect(response_data['account']['erm_ftrs']).to(eq(Account.current.get_journey_erm_flags))
      end

      describe '#features' do
        let(:product_id) { FRESH_ID_V2_CONFIG[:product_id].to_s }
        let(:response_data) { JSON.parse(response.body) }

        def fid_jwt_token(payload = {})
          header = Base64.urlsafe_encode64({ alg: 'RS256' }.to_json, padding: false)
          body = Base64.urlsafe_encode64(payload.to_json, padding: false)
          signature = Base64.urlsafe_encode64('fake_signature', padding: false)
          "#{header}.#{body}.#{signature}"
        end

        before do
          @account.reset_feature_from_cache_variable
          allow(controller).to receive(:current_account).and_return(@account)
          @controller.request.env['HTTP_X_FW_FID_AUTHENTICATED'] = 'true'
          token = fid_jwt_token({ 'aud_service' => [product_id] })
          @controller.request.env['HTTP_AUTHORIZATION'] = "Bearer #{token}"
        end

        it 'returns account features with 200 status' do
          get(:features, **controller_params)
          assert_response(200)
          expect(response_data.keys).to match_array(%w[account_id plan_name features])
          expect(response_data['account_id']).to eq(@account.id)
          expect(response_data['plan_name']).to eq(@account.plan_name.to_s)
          expect(response_data['features']).to be_an(Array)
        end

        it 'memoizes api_current_user for FID authenticated requests' do
          get(:features, **controller_params)
          assert_response(200)
          system_user = @account.system_user_from_cache
          expect(controller.send(:api_current_user)).to eq(system_user)
          expect(controller.send(:api_current_user)).to eq(system_user)
        end

        it 'returns consistent response on subsequent calls' do
          get(:features, **controller_params)
          assert_response(200)
          first_response = response_data

          get(:features, **controller_params)
          assert_response(200)
          second_response = JSON.parse(response.body)

          expect(first_response).to eq(second_response)
        end

        context 'FID audience validation' do
          context 'when Authorization header is missing' do
            before do
              @controller.request.env.delete('HTTP_AUTHORIZATION')
            end

            it 'returns 401' do
              get(:features, **controller_params)
              expect(response).to have_http_status(401)
            end
          end

          context 'when bearer token is blank' do
            before do
              @controller.request.env['HTTP_AUTHORIZATION'] = ''
            end

            it 'returns 401' do
              get(:features, **controller_params)
              expect(response).to have_http_status(401)
            end
          end

          context 'when token payload is invalid' do
            before do
              @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer invalid_token'
            end

            it 'returns 401' do
              get(:features, **controller_params)
              expect(response).to have_http_status(401)
            end
          end

          context 'when aud_service does not include expected product_id' do
            before do
              token = fid_jwt_token({ 'aud_service' => ['wrong_product_id'] })
              @controller.request.env['HTTP_AUTHORIZATION'] = "Bearer #{token}"
            end

            it 'returns 401' do
              get(:features, **controller_params)
              expect(response).to have_http_status(401)
            end
          end

          context 'when aud_service is not an array' do
            before do
              token = fid_jwt_token({ 'aud_service' => product_id })
              @controller.request.env['HTTP_AUTHORIZATION'] = "Bearer #{token}"
            end

            it 'returns 401' do
              get(:features, **controller_params)
              expect(response).to have_http_status(401)
            end
          end

          context 'when aud_service includes product_id among others' do
            before do
              token = fid_jwt_token({ 'aud_service' => ['other_service', product_id, 'another_service'] })
              @controller.request.env['HTTP_AUTHORIZATION'] = "Bearer #{token}"
            end

            it 'returns 200' do
              get(:features, **controller_params)
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            end
          end

          context 'when Authorization header does not match Bearer pattern' do
            before do
              @controller.request.env['HTTP_AUTHORIZATION'] = 'Basic some_credentials'
            end

            it 'returns 401' do
              get(:features, **controller_params)
              expect(response).to have_http_status(401)
            end
          end

          context 'when token payload is malformed base64' do
            before do
              @controller.request.env['HTTP_AUTHORIZATION'] = 'Bearer header.!!!invalid-base64!!!.signature'
            end

            it 'returns 401' do
              get(:features, **controller_params)
              expect(response).to have_http_status(401)
            end
          end
        end
      end
    end
  end
end
