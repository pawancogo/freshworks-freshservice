# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Admin::FreshidController, type: :controller, v2_controller: true do
  include WorkspacesHelper
  include RolesHelper
  include ControllerTestHelper

  let(:organisation_domain) { "#{Faker::Lorem.word}.myfreshworks.dev" }
  let(:access_token) { Random.hex }
  let(:default_policy) { { 'password' => true, 'magiclink' => false, 'google' => true, 'sso' => false } }
  let(:default_policy_response) do
    {
      'modules' => [
        { 'type' => 'PASSWORD', 'enabled' => true },
        { 'type' => 'GOOGLE', 'enabled' => true },
        { 'type' => 'MAGICLINK', 'enabled' => false },
        { 'type' => 'SSO', 'enabled' => false }
      ]
    }
  end
  let(:custom_policy) { { 'password' => false, 'magiclink' => true, 'google' => false, 'sso' => true } }
  let(:custom_policy_response) do
    {
      'modules' => [
        { 'type' => 'PASSWORD', 'enabled' => false },
        { 'type' => 'GOOGLE', 'enabled' => false },
        { 'type' => 'MAGICLINK', 'enabled' => true },
        { 'type' => 'SSO', 'enabled' => true }
      ]
    }
  end

  before do
    setup
    stub_private_api
  end

  describe 'GET #authentications' do
    context 'without proper privileges' do
      before_all do
        role = create_role(name: "role_#{SecureRandom.hex(6)}")
        @agent = add_test_esm_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
      end

      before do
        login_as(@agent)
      end

      it 'returns 403' do
        login_as(create_dummy_customer)
        get :authentications
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'with proper privileges' do
      before_all do
        role = create_role(privilege_list:[:manage_status_page_configs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], roles: [{ role_id: role.id }] }
          ]
        }
        @agent = add_test_esm_agent(@account, ws_info)
      end

      before do
        login_as(@agent)
        allow_any_instance_of(Account).to receive(:organisation_domain).and_return(organisation_domain)
        allow(Freshid::V2::Auth).to receive(:refresh_client_access_token).and_return(double(credentials: double(access_token: access_token)))
      end

      context 'when entrypoint_id is not present' do
        let(:query_params) { {} }

        it 'returns default login policy authentications' do
          allow(HTTParty).to receive(:get).with("https://#{organisation_domain}/api/v2/authentications", headers: { 'Authorization' => "Bearer #{access_token}" }, query: query_params).and_return(double(parsed_response: default_policy_response))
          get :authentications, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['authentications']).to eq(default_policy)
        end
      end

      context 'when entrypoint_id is present' do
        let(:entrypoint_id) { Faker::Number.number(digits: 8).to_s }
        let(:query_params) { { entrypoint_id: entrypoint_id } }

        it 'returns custom policy authentications' do
          allow(HTTParty).to receive(:get).with("https://#{organisation_domain}/api/v2/authentications", headers: { 'Authorization' => "Bearer #{access_token}" }, query: query_params).and_return(double(parsed_response: custom_policy_response))
          get :authentications, format: :json, params: { entrypoint_id: entrypoint_id }
          expect(response).to have_http_status(:ok)
          expect(parsed_response['authentications']).to eq(custom_policy)
        end

        it 'returns 503 when HTTParty::ResponseError is raised' do
          allow(HTTParty).to receive(:get).and_raise(HTTParty::ResponseError.new(''))
          get :authentications, format: :json, params: { entrypoint_id: entrypoint_id }
          expect(response).to have_http_status(:service_unavailable)
          expect(parsed_response).to eq({'message' => 'Service is temporarily unavailable. Please try again later.', 'code' => 'service_unavailable'})
        end

        it 'returns 400 when entrypoint_id is not an integer' do
          get :authentications, format: :json, params: { entrypoint_id: Faker::Lorem.word }
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to eq([{'field' => 'entrypoint_id', 'message' => 'It should be of type Positive Integer', 'code' => 'datatype_mismatch'}])
        end

        it 'returns 400 when entrypoint_id is less than 1' do
          get :authentications, format: :json, params: { entrypoint_id: -Faker::Number.number(digits: 8).to_i }
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to eq([{'field' => 'entrypoint_id', 'message' => 'It should be of type Positive Integer', 'code' => 'invalid_value'}])
        end

        it 'returns 400 when entrypoint_id is a negative string integer' do
          get :authentications, format: :json, params: { entrypoint_id: "-#{Faker::Number.number(digits: 8)}" }
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to eq([{'field' => 'entrypoint_id', 'message' => 'It should be of type Positive Integer', 'code' => 'invalid_value'}])
        end

        it 'returns 400 when entrypoint_id is a decimal' do
          get :authentications, format: :json, params: { entrypoint_id: Faker::Number.decimal(l_digits: 8) }
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to eq([{'field' => 'entrypoint_id', 'message' => 'It should be of type Positive Integer', 'code' => 'datatype_mismatch'}])
        end
      end
    end
  end

  describe 'GET #org_admins' do
    let(:user) { User.first }

    context 'without proper privileges' do
      before_all do
        role = create_role(name: "role_#{SecureRandom.hex(6)}")
        @agent = add_test_esm_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
      end

      before do
        login_as(@agent)
      end

      it 'returns 403' do
        login_as(create_dummy_customer)
        get :org_admins
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'with proper privileges' do
      before_all do
        role = create_role(privilege_list:[:manage_status_page_configs])
        ws_info = {
          workspace_info: [
            { workspace_id: primary_workspace.display_id, observer_of: [], roles: [{ role_id: role.id }] }
          ]
        }
        @agent = add_test_esm_agent(@account, ws_info)
      end

      before do
        login_as(@agent)
      end

      it 'returns org admins' do
        allow_any_instance_of(Account).to receive(:get_org_admin_users).and_return([user])
        get :org_admins, format: :json
        expect(response).to have_http_status(:ok)
        expect(parsed_response['org_admins']).to eq([{ 'id' => user.id, 'name' => user.name, 'email' => user.email }])
      end

      it 'returns empty array when org admins are not present' do
        allow_any_instance_of(Account).to receive(:get_org_admin_users).and_return([])
        get :org_admins, format: :json
        expect(response).to have_http_status(:ok)
        expect(parsed_response['org_admins']).to eq([])
      end
    end
  end
end
