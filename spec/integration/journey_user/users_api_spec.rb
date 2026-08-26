# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'JourneyUser Users API', type: :request do
  include IntegrationTestHelpers

  before_all do
    @account = make_account_current
  end

  before do
    make_account_current
    enable_feature(:journeys)
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:base_path) { '/api/_/journey/users' }
  let(:headers) { {} }

  describe 'GET /api/_/journey/users (authentication modes)' do
    let(:params_hash) { { ids: [admin_user.id], page_no: 1, limit: 10 } }

    it 'succeeds via cookie auth' do
      headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))
      get base_path, params: params_hash, headers: headers_with_cookie
      expect(response).to have_http_status(:ok)
      body = parsed_response
      expect(body).to have_key('users')
      expect(body['users']).to be_an(Array)
      first = body['users'].first
      expect(first).to include('id', 'name', 'email')
      expect(first).to have_key('avatar_url')
      expect(body['meta']).to include('page_no' => 1, 'limit' => 10)
    end

    it 'succeeds via Authorization header auth' do
      headers_with_auth = headers.merge('Authorization' => generate_authorization_header(admin_user))
      get base_path, params: params_hash, headers: headers_with_auth
      expect(response).to have_http_status(:ok)
      body = parsed_response
      expect(body).to have_key('users')
      expect(body['users']).to be_an(Array)
      first = body['users'].first
      expect(first).to include('id', 'name', 'email')
      expect(first).to have_key('avatar_url')
      expect(body['meta']).to include('page_no' => 1, 'limit' => 10)
    end
  end

  describe 'GET /api/_/journey/users (validation)' do
    it 'returns 400 invalid_filter_params when no filters provided (cookie auth)' do
      headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))
      get base_path, params: {}, headers: headers_with_cookie
      expect(response).to have_http_status(:bad_request)
      expect(response.body.to_s).to include('invalid_filter_params')
    end

    it 'returns 200 with well-formed payload for requester_group_ids (header auth)' do
      headers_with_auth = headers.merge('Authorization' => generate_authorization_header(admin_user))
      get base_path, params: { requester_group_ids: [456], page_no: 2, limit: 3 }, headers: headers_with_auth
      expect(response).to have_http_status(:ok)
      body = parsed_response
      expect(body['users']).to be_an(Array)
      expect(body['meta']).to include('page_no' => 2, 'limit' => 3)
    end

    it 'returns 200 with well-formed payload for agent_group_ids (cookie auth)' do
      headers_with_cookie = headers.merge('HTTP_COOKIE' => generate_cookie(admin_user))
      get base_path, params: { agent_group_ids: [123], page_no: 1, limit: 5 }, headers: headers_with_cookie
      expect(response).to have_http_status(:ok)
      body = parsed_response
      expect(body['users']).to be_an(Array)
      expect(body['meta']).to include('page_no' => 1, 'limit' => 5)
    end

    it 'returns 403 when journeys feature is disabled (require_feature guard)' do
      headers_with_auth = headers.merge('Authorization' => generate_authorization_header(admin_user))
      disable_feature(:journeys)
      get base_path, params: { ids: [admin_user.id] }, headers: headers_with_auth
      expect(response).to have_http_status(403)
      expect(response.body).to include('require_feature').or include('You are not authorized')
    end
  end
end
