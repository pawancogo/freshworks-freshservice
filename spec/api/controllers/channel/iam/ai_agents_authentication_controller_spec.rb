# frozen_string_literal: true

require 'spec_helper'
require Rails.root.to_s.concat('/spec/support/account_helper.rb')
require Rails.root.to_s.concat('/spec/support/controller_helper.rb')

module Channel
  module Iam
    RSpec.describe AiAgentsAuthenticationController, type: :controller, v2_controller: true do
      include ControllerHelper

      before { setup }

      describe 'GET #authenticate' do
        before do
          login_admin
          pem = OpenSSL::PKey::RSA.new(2048).to_pem
          allow(File).to receive(:read).and_call_original
          allow(File).to receive(:read).with('config/cert/ai_agents_private.pem').and_return(pem)
        end

        it 'returns 200 with Authorization header' do
          get :authenticate, format: :json
          expect(response).to have_http_status(:ok)
          expect(response.headers['Authorization']).to start_with('Bearer ')
        end

        it 'includes expected response headers' do
          get :authenticate, format: :json

          expect(response.headers['x-fw-auth-account-id']).to eq(@account.id.to_s)
          expect(response.headers['x-fw-auth-user-id']).to eq(@agent.id.to_s)
          expect(response.headers['x-fw-auth-domain']).to eq(@account.full_domain)
          expect(response.headers['x-fwi-tenant-id']).to eq('freshservice')
          expect(response.headers['x-fwi-tenant-account-id']).to eq(@account.id.to_s)
        end

        it 'returns a JWT with expected claims' do
          get :authenticate, format: :json

          token = response.headers['Authorization'].split.last
          payload, header = JWT.decode(token, nil, false)

          expect(header['alg']).to eq('RS256')
          expect(header['kid']).to eq('freshservice_v1')
          expect(payload['product']).to eq('freshservice')
          expect(payload['account_id']).to eq(@account.id.to_s)
          expect(payload['account_domain']).to eq(@account.full_domain)
          expect(payload['user_id']).to eq(@agent.id.to_s)
        end

        it 'includes role in JWT payload' do
          get :authenticate, format: :json

          token = response.headers['Authorization'].split.last
          payload, = JWT.decode(token, nil, false)
          expect(payload['role']).to be_present
        end

        it 'handles nil organisation and freshid_authorization in JWT payload' do
          allow(@account).to receive(:organisation).and_return(nil)
          allow(@agent).to receive(:freshid_authorization).and_return(nil)

          get :authenticate, format: :json

          token = response.headers['Authorization'].split.last
          payload, = JWT.decode(token, nil, false)
          expect(payload['org_id']).to eq('')
          expect(payload['org_user_id']).to eq('')
        end

        it 'loads the RSA key from file when not in test env' do
          controller.instance_variable_set(:@_jwt_private_key, nil)
          allow(Rails.env).to receive(:test?).and_return(false)

          pem = OpenSSL::PKey::RSA.new(2048).to_pem
          expect(File).to receive(:read).with('config/cert/ai_agents_private.pem').and_return(pem)

          get :authenticate, format: :json
          expect(response).to have_http_status(:ok)
        end

        it 'returns type as system for system users' do
          allow_any_instance_of(User).to receive(:system_user?).and_return(true)

          get :authenticate, format: :json

          token = response.headers['Authorization'].split.last
          payload, = JWT.decode(token, nil, false)
          expect(payload['type']).to eq('system')
        end

        it 'returns type as requester for non-agent users' do
          allow_any_instance_of(User).to receive(:system_user?).and_return(false)
          allow_any_instance_of(User).to receive(:agent?).and_return(false)

          get :authenticate, format: :json

          token = response.headers['Authorization'].split.last
          payload, = JWT.decode(token, nil, false)
          expect(payload['type']).to eq('requester')
        end

        it 'returns role as account_admin for account admins' do
          allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)

          get :authenticate, format: :json

          token = response.headers['Authorization'].split.last
          payload, = JWT.decode(token, nil, false)
          expect(payload['role']).to eq('account_admin')
        end

        it 'returns role as play_god_admin for play god admins' do
          allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
          allow_any_instance_of(User).to receive(:play_god_admin?).and_return(true)

          get :authenticate, format: :json

          token = response.headers['Authorization'].split.last
          payload, = JWT.decode(token, nil, false)
          expect(payload['role']).to eq('play_god_admin')
        end
      end

      describe '#api_current_user' do
        it 'returns cached current_user when already defined' do
          login_admin
          controller.instance_variable_set(:@current_user, @agent)
          expect(controller.send(:api_current_user)).to eq(@agent)
        end

        it 'renders 401 when session user is not found' do
          allow(controller).to receive(:set_user_from_session)
          expect(controller).to receive(:render_request_error).with(:credentials_required, 401)
          controller.send(:api_current_user)
        end

        it 'sets current_user to nil without calling set_user_from_session when there is no user session' do
          login_admin
          allow(controller).to receive(:current_user_session).and_return(nil)
          expect(controller).not_to receive(:set_user_from_session)
          expect(controller).to receive(:render_request_error).with(:credentials_required, 401)
          expect(controller.send(:api_current_user)).to be_nil
          expect(controller.instance_variable_get(:@current_user)).to be_nil
        end
      end
    end
  end
end
