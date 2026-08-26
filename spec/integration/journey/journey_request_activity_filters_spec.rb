# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for Journey Request Activity Filters API
#
# ROUTE: POST/GET /api/_/employee_journeys/requests/activities/filters
# CONTROLLER: ListView::Controllers::FiltersController (via JourneyRequestActivityFiltersController)
#
# QUERY_HASH INTEGRATION TEST CASES & RESPONSE VALIDATION:
# 1. Basic filter (query_hash array): Validates id, name, query_hash array, condition/operator/value preserved
# 2. Scalar value (with_in): Validates query_hash[0]['value'] == 'six_months', operator == 'with_in'
# 3. Array value (is_in): Validates query_hash[0]['value'].is_a?(Array), not empty
# 4. Hash value (is_between): Validates query_hash[0]['value'].is_a?(Hash), from/to keys present
# 5. Mixed types: Validates scalar, array, hash in same request all preserved
# 6. advanced_query_hash: Validates advanced_query_hash present, all/any structure
# 7. Null query_hash + advanced: Validates query_hash nil, advanced_query_hash present
# 8. Null advanced + query_hash: Validates query_hash present, advanced_query_hash nil
# 9. GET retrieve: Validates round-trip - create then GET preserves values
#
# VALIDATION STRATEGY: Assert response JSON structure, value types, and round-trip persistence
# to prevent regressions in filter_params, extract_query_hash, extract_advanced_query_hash
RSpec.describe 'API Journey Request Activity Filters', type: :request do
  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json'
    }
  end
  let(:filter_name) { "Custom View #{Faker::Lorem.words(number: 2).join(' ')}" }
  let(:payload) do
    {
      journey_request_activity_filter: {
        name: filter_name,
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        query_hash: [
          { condition: 'status', operator: 'is_in', value: [Journeys::JourneyRequestActivityStatus::IN_PROGRESS.to_s], type: 'default' }
        ]
      }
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

  describe 'POST /api/_/employee_journeys/requests/activities/filters' do
    # TC-61802833: Verify User can create and save a CUSTOM VIEW (journey request activity filter save)
    it 'creates and saves a custom view (filter)', testID: 'TC-61802833' do
      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = JSON.parse(response.body)
      expect(json).to have_key('journey_request_activity_filter')
      filter = json['journey_request_activity_filter']
      expect(filter['id']).to be_present
      expect(filter['name']).to eq(filter_name)
      expect(filter).to have_key('query_hash')
      expect(filter['query_hash']).to be_an(Array)
    end

    # Test for scalar value (with_in operator)
    it 'creates filter with scalar value (with_in operator)' do
      payload_with_scalar = {
        journey_request_activity_filter: {
          name: "Filter with scalar value #{Time.now.to_i}",
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          query_hash: [
            { condition: 'inprogress_at', operator: 'with_in', value: 'six_months', type: 'default' }
          ]
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_with_scalar.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']
      expect(filter['query_hash'][0]['value']).to eq('six_months')
      expect(filter['query_hash'][0]['operator']).to eq('with_in')
    end

    # Test for array of strings value (is_in operator)
    it 'creates filter with array of strings value (is_in operator)' do
      payload_with_array = {
        journey_request_activity_filter: {
          name: "Filter with array value #{Time.now.to_i}",
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          query_hash: [
            { condition: 'journey_request_type', operator: 'is_in', value: %w[1 2], type: 'default', options: { column_name: 'journeyrequest.type' } },
            { condition: 'journey_request_status', operator: 'is_in', value: %w[1 2 3], type: 'default', options: { column_name: 'journeyrequest.status' } }
          ]
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_with_array.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']

      # Verify array values are preserved (not empty)
      expect(filter['query_hash'][0]['value']).to be_an(Array)
      expect(filter['query_hash'][0]['value']).not_to be_empty
      expect(filter['query_hash'][1]['value']).to be_an(Array)
      expect(filter['query_hash'][1]['value']).not_to be_empty
    end

    # Test for hash value (is_between operator) - date range
    it 'creates filter with hash value (is_between operator)' do
      payload_with_hash = {
        journey_request_activity_filter: {
          name: "Filter with date range #{Time.now.to_i}",
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          query_hash: [
            {
              condition: 'due_date',
              operator: 'is_between',
              value: { from: '2026-02-19T05:00:00Z', to: '2026-03-19T03:59:59Z' },
              type: 'default'
            }
          ]
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_with_hash.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']

      # Verify hash value is preserved
      expect(filter['query_hash'][0]['operator']).to eq('is_between')
      expect(filter['query_hash'][0]['value']).to be_a(Hash)
      expect(filter['query_hash'][0]['value']['from']).to be_present
      expect(filter['query_hash'][0]['value']['to']).to be_present
    end

    # Test for mixed value types in same request
    it 'creates filter with mixed value types (scalar, array, hash)' do
      payload_mixed = {
        journey_request_activity_filter: {
          name: "Filter with mixed values #{Time.now.to_i}",
          order_by: 'inprogress_at',
          order_type: 'desc',
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          query_hash: [
            { condition: 'inprogress_at', operator: 'with_in', value: 'six_months', type: 'default', options: {} },
            { condition: 'journey_request_type', operator: 'is_in', value: ['1'], type: 'default', options: { column_name: 'journeyrequest.type' } },
            { condition: 'journey_request_status', operator: 'is_in', value: %w[1 2], type: 'default', options: { column_name: 'journeyrequest.status' } },
            { condition: 'due_date', operator: 'is_between', value: { from: '2026-02-19T05:00:00Z', to: '2026-03-19T03:59:59Z' }, type: 'default' }
          ]
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_mixed.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']

      # Verify all value types are preserved
      expect(filter['query_hash'][0]['value']).to eq('six_months')  # scalar
      expect(filter['query_hash'][1]['value']).to be_an(Array)      # array
      expect(filter['query_hash'][1]['value']).not_to be_empty
      expect(filter['query_hash'][2]['value']).to be_an(Array)      # array
      expect(filter['query_hash'][2]['value']).not_to be_empty
      expect(filter['query_hash'][3]['value']).to be_a(Hash)        # hash (date range)
    end

    # Test for due_by_op operator with array value
    it 'creates filter with due_by_op operator (array value)' do
      payload_due_by = {
        journey_request_activity_filter: {
          name: "Filter with due_by_op #{Time.now.to_i}",
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          query_hash: [
            { condition: 'state', operator: 'due_by_op', value: %w[1 2], type: 'default' }
          ]
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_due_by.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']

      expect(filter['query_hash'][0]['operator']).to eq('due_by_op')
      expect(filter['query_hash'][0]['value']).to be_an(Array)
      expect(filter['query_hash'][0]['value']).not_to be_empty
    end

    # Covers FiltersController: extract_advanced_query_hash, permitted[:advanced_query_hash]
    it 'creates filter with advanced_query_hash (all/any groupings)' do
      payload_advanced = {
        journey_request_activity_filter: {
          name: "Filter with advanced_query_hash #{Time.now.to_i}",
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          advanced_query_hash: {
            'all' => [
              { condition: 'status', operator: 'is_in', value: [Journeys::JourneyRequestActivityStatus::IN_PROGRESS.to_s], type: 'default' }
            ]
          }
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_advanced.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']
      expect(filter).to have_key('advanced_query_hash')
      expect(filter['advanced_query_hash']).to be_a(Hash)
      expect(filter['advanced_query_hash']['all']).to be_an(Array)
    end

    # Covers FiltersController: null query_hash with advanced_query_hash present (restore_query_hash)
    it 'creates filter with query_hash null when advanced_query_hash is present' do
      payload_null_query = {
        journey_request_activity_filter: {
          name: "Filter null query_hash #{Time.now.to_i}",
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          query_hash: nil,
          advanced_query_hash: {
            'any' => [
              { condition: 'status', operator: 'is_in', value: [Journeys::JourneyRequestActivityStatus::IN_PROGRESS.to_s], type: 'default' }
            ]
          }
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_null_query.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']
      expect(filter['query_hash']).to be_nil
      expect(filter['advanced_query_hash']).to be_present
    end

    # Covers FiltersController: null advanced_query_hash with query_hash present (restore_advanced_query_hash)
    it 'creates filter with advanced_query_hash null when query_hash is present' do
      payload_null_advanced = {
        journey_request_activity_filter: {
          name: "Filter null advanced_query_hash #{Time.now.to_i}",
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          query_hash: [
            { condition: 'status', operator: 'is_in', value: [Journeys::JourneyRequestActivityStatus::IN_PROGRESS.to_s], type: 'default' }
          ],
          advanced_query_hash: nil
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_null_advanced.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']
      expect(filter['query_hash']).to be_present
      expect(filter['advanced_query_hash']).to be_nil
    end

    # Covers FilterValidator#validate_visibility: returns 400 when visibility is missing on create
    it 'returns 400 when visibility is not provided on create' do
      payload_without_visibility = {
        journey_request_activity_filter: {
          name: "Filter without visibility #{Time.now.to_i}",
          query_hash: [
            { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }
          ]
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_without_visibility.to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['message']).to include('visibility')
      expect(json['message']).to include('This field cannot be empty')
    end

    # Covers FilterValidator#validate_visibility: returns 400 when visibility is nil on create
    it 'returns 400 when visibility is explicitly nil on create' do
      payload_null_visibility = {
        journey_request_activity_filter: {
          name: "Filter with null visibility #{Time.now.to_i}",
          visibility: nil,
          query_hash: [
            { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }
          ]
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_null_visibility.to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['message']).to include('visibility')
    end

    # Covers activity_id as valid filterable field in query_hash (basic filters)
    it 'creates filter with activity_id in query_hash (autocomplete field)' do
      payload_with_activity_id = {
        journey_request_activity_filter: {
          name: "Filter with activity_id #{Time.now.to_i}",
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          query_hash: [
            { condition: 'inprogress_at', operator: 'with_in', value: 'six_months', type: 'default', options: {} },
            { condition: 'activity_id', operator: 'is_in', value: [{ id: '6', value: 'Activity Name' }], type: 'default', options: {} }
          ]
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_with_activity_id.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']
      expect(filter['query_hash']).to be_an(Array)
      expect(filter['query_hash'].length).to eq(2)
      # activity_id condition should be preserved
      activity_condition = filter['query_hash'].find { |c| c['condition'] == 'activity_id' }
      expect(activity_condition).to be_present
      expect(activity_condition['value']).to be_an(Array)
    end

    # Covers activity_id in advanced_query_hash (advanced filters)
    it 'creates filter with activity_id in advanced_query_hash' do
      payload_advanced_activity_id = {
        journey_request_activity_filter: {
          name: "Advanced filter with activity_id #{Time.now.to_i}",
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          query_hash: nil,
          advanced_query_hash: {
            'all' => [
              {
                condition: 'basic-filters',
                all: [
                  { condition: 'inprogress_at', operator: 'with_in', value: 'six_months', type: 'default' },
                  { condition: 'activity_id', operator: 'is_in', value: [{ id: '6', value: 'Activity Name' }], type: 'default' }
                ]
              }
            ]
          }
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: payload_advanced_activity_id.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']
      expect(filter['advanced_query_hash']).to be_present
      expect(filter['advanced_query_hash']['all']).to be_an(Array)
    end
  end

  describe 'GET /api/_/employee_journeys/requests/activities/filters/:id' do
    it 'retrieves filter with preserved values' do
      # First create a filter
      create_payload = {
        journey_request_activity_filter: {
          name: "Retrieve test filter #{Time.now.to_i}",
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
          query_hash: [
            { condition: 'inprogress_at', operator: 'with_in', value: 'six_months', type: 'default' },
            { condition: 'journey_request_type', operator: 'is_in', value: %w[1 2], type: 'default', options: { column_name: 'journeyrequest.type' } }
          ]
        }
      }

      post '/api/_/employee_journeys/requests/activities/filters',
           params: create_payload.to_json,
           headers: headers

      expect(response).to have_http_status(:ok)
      created_filter = JSON.parse(response.body)['journey_request_activity_filter']
      filter_id = created_filter['id']

      # Now retrieve the filter
      get "/api/_/employee_journeys/requests/activities/filters/#{filter_id}",
          headers: headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      filter = json['journey_request_activity_filter']

      # Verify values are preserved after retrieval
      expect(filter['query_hash'][0]['value']).to eq('six_months')
      expect(filter['query_hash'][1]['value']).to be_an(Array)
      expect(filter['query_hash'][1]['value']).not_to be_empty
    end
  end
end
