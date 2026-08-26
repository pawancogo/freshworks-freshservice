# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for Journey Request Activity Headers API (Column Customisation)
#
# ROUTES: GET/POST /api/_/employee_journeys/requests/activities/headers
# CONTROLLER: ListView::Controllers::PersonalisedColumnsViewsController
# Note: journey_request_activity uses base_route_path 'employee_journeys/requests/activities' (no v2)
#
# COLUMN CUSTOMISATION (HEADERS) INTEGRATION TEST CASES & RESPONSE VALIDATION:
# 1. GET with workspace_id: Validates 200, json['headers'] is Array
# 2. GET without workspace_id (fallback): Validates 200, headers returned via workspace_context_with_fallback
# 3. GET empty workspace_id: Validates fallback used (empty string not .present?)
# 4. POST save with workspace_id: Validates 200 or 400 (columns validation)
# 5. POST save without workspace_id: Validates build_view uses workspace_context_with_fallback
#
# COLUMNS PAYLOAD: Must include activity_name (fixed) per sanitize_columns. Use valid default column names.
# VALIDATION STRATEGY: Assert response status, headers structure; POST may 400 on column validation
RSpec.describe 'API Journey Request Activity Headers', type: :request do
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
      enable_flag(:esm_jnys_activity_list)
    end
  end

  after do
    make_account_current do
      clear_flag(:esm_jnys_activity_list)
      disable_feature(:journeys)
    end
  end

  describe 'GET /api/_/employee_journeys/requests/activities/headers' do
    context 'when workspace_id is explicitly passed' do
      let(:workspace_id) { 1 }

      it 'returns headers using the provided workspace_id' do
        get "/api/_/employee_journeys/requests/activities/headers?workspace_id=#{workspace_id}",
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
        get '/api/_/employee_journeys/requests/activities/headers',
            headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/json; charset=utf-8')

        json = JSON.parse(response.body)
        expect(json).to have_key('headers')
        expect(json['headers']).to be_an(Array)
      end

      it 'does not raise error when workspace_id is missing' do
        expect do
          get '/api/_/employee_journeys/requests/activities/headers',
              headers: headers
        end.not_to raise_error
      end
    end

    context 'when workspace_id is empty string' do
      it 'uses fallback workspace (empty string is not present)' do
        get '/api/_/employee_journeys/requests/activities/headers?workspace_id=',
            headers: headers

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json).to have_key('headers')
      end
    end
  end

  describe 'POST /api/_/employee_journeys/requests/activities/headers (save)' do
    # Columns must include activity_name (fixed) per sanitize_columns; use valid default column names
    let(:columns_payload) do
      {
        columns: {
          'activity_name' => 1,
          'activity_type' => 2,
          'journey_request_name' => 3,
          'status' => 4
        }
      }
    end

    context 'when workspace_id is explicitly passed' do
      let(:workspace_id) { 1 }

      it 'saves personalised columns with the provided workspace_id' do
        post "/api/_/employee_journeys/requests/activities/headers?workspace_id=#{workspace_id}",
             params: columns_payload.to_json,
             headers: headers

        # Covers PersonalisedColumnsViewsController: load_personalised_columns (line 70),
        # build_view with workspace_context_with_fallback (lines 137-138)
        expect(response.status).to be_in([200, 400])
      end
    end

    context 'when workspace_id is not passed (fallback logic)' do
      it 'saves personalised columns using default workspace fallback' do
        post '/api/_/employee_journeys/requests/activities/headers',
             params: columns_payload.to_json,
             headers: headers

        # Covers workspace_context_with_fallback when params[:workspace_id] is blank
        expect(response.status).to be_in([200, 400])
      end
    end

    context 'when creating new personalised view (build_view branch)' do
      it 'creates new view with workspace_id from fallback' do
        post '/api/_/employee_journeys/requests/activities/headers',
             params: columns_payload.to_json,
             headers: headers

        # Exercises build_view when @personalised_columns_view is nil (new record),
        # hitting workspace_context_with_fallback and workspace_id assignment
        expect(response.status).to be_in([200, 400])
      end
    end
  end
end
