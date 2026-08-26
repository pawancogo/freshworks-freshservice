# frozen_string_literal: true
require 'spec_helper'

module Journeys
  RSpec.describe JourneyRequestFiltersController, type: :controller, v2_controller: true do
    routes { Journeys::Engine.routes }
    include WorkspaceHelper
    include TestCaseMethods

    before { setup }

    def setup
      super
      @account.reload
      @agent.make_current

      allow_any_instance_of(Account).to receive(:features_included?).with(:journeys).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    end

    def wrap_cname(params)
      { journey_request_filter_controller: params }
    end

    def mock_deserialize_filter
      instance_double(Journeys::Filters::CustomJourneyRequestFilter,
                      user_id: @agent.id,
                      is_a?: true,
                      visibility: {},
                      permission?: true,
                      save!: true,
                      save: true,
                      validate!: false)
    end

    def create_journey_filter(args = {})
      visibility = { visibility: args[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] }

      query_hash = args[:query_hash].presence || [
        { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'], 'type' => 'default' }
      ]

      params = {
        'filter_name' => Faker::Name.name,
        'wf_model' => 'journeys',
        'data_hash' => query_hash
      }

      filter = Journeys::Filters::CustomJourneyRequestFilter.deserialize_from_params(params)
      filter.visibility = visibility
      filter.user_id = @agent.id
      filter.save!
      filter
    end

    it 'returns all filters on index' do
      get :index, controller_params
      expect(response.status).to eq(200)
    end

    it 'returns all default filter IDs' do
      get :index, controller_params
      filter_ids = JSON.parse(response.body)['journey_request_filters'].map { |f| f['id'] }
      expected_ids = %w[in_progress my_in_progress all completed my_completed]
      expect(filter_ids).to match_array(expected_ids)
    end

    it 'loads a default view filter' do
      get :show, construct_params({ id: 'in_progress' })
      expect(response.status).to eq(200)
    end

    it 'returns 404 for invalid ID' do
      get :show, construct_params({ id: 'invalid_id' })
      expect(response.status).to eq(404)
    end

    it 'fails to create a filter with invalid params' do
      post :create, construct_params({
        name: 'invalid filter',
        message: 'error',
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]
      })
      expect(response.status).to eq(400)
    end

    it 'creates a filter with valid params' do
      post :create, construct_params({
        name: Faker::Name.name,
        query_hash: [{ condition: 'status', operator: 'is_in', value: [Journeys::JourneyRequestStatus::IN_PROGRESS.to_s], type: 'default' }],
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
      })
      expect(response).to have_http_status(:success)
    end

    it 'denies delete on default filter' do
      delete :destroy, construct_params({ id: 'my_in_progress' })
      expect(response.status).to eq(403)
    end

    # Tests for extract_query_hash - covering all value types
    describe 'query_hash value types' do
      it 'creates filter with scalar value (with_in operator)' do
        post :create, construct_params({
          name: Faker::Name.name,
          query_hash: [
            { condition: 'created_at', operator: 'with_in', value: 'six_months', type: 'default' }
          ],
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
        })
        expect(response).to have_http_status(:success)
        json = JSON.parse(response.body)
        expect(json['journey_request_filter']['query_hash'][0]['value']).to eq('six_months')
      end

      it 'creates filter with array of strings value (is_in operator)' do
        post :create, construct_params({
          name: Faker::Name.name,
          query_hash: [
            { condition: 'status', operator: 'is_in', value: %w[1 2 3], type: 'default' }
          ],
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
        })
        expect(response).to have_http_status(:success)
        json = JSON.parse(response.body)
        # Verify array value is preserved (not empty)
        expect(json['journey_request_filter']['query_hash'][0]['value']).to be_an(Array)
        expect(json['journey_request_filter']['query_hash'][0]['value']).not_to be_empty
      end

      it 'creates filter with mixed value types' do
        post :create, construct_params({
          name: Faker::Name.name,
          query_hash: [
            { condition: 'created_at', operator: 'with_in', value: 'six_months', type: 'default' },
            { condition: 'status', operator: 'is_in', value: %w[1 2], type: 'default' }
          ],
          visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
        })
        expect(response).to have_http_status(:success)
        json = JSON.parse(response.body)
        # Scalar value preserved
        expect(json['journey_request_filter']['query_hash'][0]['value']).to eq('six_months')
        # Array value preserved (not empty)
        expect(json['journey_request_filter']['query_hash'][1]['value']).to be_an(Array)
        expect(json['journey_request_filter']['query_hash'][1]['value']).not_to be_empty
      end
    end
  end
end
