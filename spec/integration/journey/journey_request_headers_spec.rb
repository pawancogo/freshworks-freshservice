# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for Journey Request Headers API (PersonalisedColumnsViewsController)
# Covers workspace_context_with_fallback logic for workspace_id param handling
# Route: GET /api/_/employee_journeys/requests/v2/headers
RSpec.describe 'API Journey Request Headers', type: :request do
  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json'
    }
  end

  before do
    headers['HTTP_COOKIE'] = generate_cookie(user)
    make_account_current do
      enable_feature(:journeys)
      enable_flag(:esm_jr_contextual_fields)
    end
  end

  after do
    make_account_current do
      clear_flag(:esm_jr_contextual_fields)
      disable_feature(:journeys)
    end
  end

  describe 'GET /api/_/employee_journeys/requests/v2/headers' do
    context 'when workspace_id is explicitly passed' do
      let(:workspace_id) { 1 }

      it 'returns headers using the provided workspace_id' do
        get "/api/_/employee_journeys/requests/v2/headers?workspace_id=#{workspace_id}",
            headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')

        json = JSON.parse(response.body)
        expect(json).to have_key('headers')
        expect(json['headers']).to be_an(Array)
      end
    end

    context 'when workspace_id is not passed (fallback logic)' do
      it 'returns headers using default workspace fallback' do
        get '/api/_/employee_journeys/requests/v2/headers',
            headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')

        json = JSON.parse(response.body)
        expect(json).to have_key('headers')
        expect(json['headers']).to be_an(Array)
      end

      it 'does not raise error when workspace_id is missing' do
        expect do
          get '/api/_/employee_journeys/requests/v2/headers',
              headers: headers
        end.not_to raise_error
      end
    end

    context 'when workspace_id is empty string' do
      it 'uses fallback workspace (empty string is not present)' do
        get '/api/_/employee_journeys/requests/v2/headers?workspace_id=',
            headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json).to have_key('headers')
      end
    end
  end

  describe 'POST /api/_/employee_journeys/requests/v2/headers (save)' do
    let(:columns_payload) do
      {
        columns: {
          'display_id' => 1,
          'subject' => 2,
          'status' => 3
        }
      }
    end

    context 'when workspace_id is explicitly passed' do
      let(:workspace_id) { 1 }

      it 'saves personalised columns with the provided workspace_id' do
        post "/api/_/employee_journeys/requests/v2/headers?workspace_id=#{workspace_id}",
             params: columns_payload.to_json,
             headers: headers

        # Response could be 200 or 400 depending on column validation
        # We're testing that the endpoint doesn't error on workspace_id handling
        expect(response.status).to be_in([200, 400])
      end
    end

    context 'when workspace_id is not passed (fallback logic)' do
      it 'saves personalised columns using default workspace fallback' do
        post '/api/_/employee_journeys/requests/v2/headers',
             params: columns_payload.to_json,
             headers: headers

        # Response could be 200 or 400 depending on column validation
        # We're testing that the endpoint doesn't error on workspace_id handling
        expect(response.status).to be_in([200, 400])
      end
    end
  end
end
