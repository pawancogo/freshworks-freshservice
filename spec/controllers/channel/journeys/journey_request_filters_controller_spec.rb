# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

# Channel filters are routed only on Journeys::Engine (see components/journeys/config/routes.rb).
# spec_helper resets User.current between examples — call @agent.make_current after setup.
RSpec.describe ::Channel::Journeys::JourneyRequestFiltersController, type: :controller, v2_controller: true do
  include ::Channel::Internal::AuthHelper

  routes { Journeys::Engine.routes }

  before do
    setup
    stub_private_api
    @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
    @agent.make_current
    Account.current.features.journeys.create unless Account.current.features_included?(:journeys)
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(User).to receive(:system_user?).and_return(true)
  end

  def build_filter_params(data_hash: nil, advanced_data_hash: nil)
    {
      filter_name: Faker::Name.name,
      wf_model: 'journeys',
      data_hash: data_hash || [],
      wf_order: 'created_at',
      wf_order_type: 'desc',
      wf_per_page: 30
    }.tap do |h|
      h[:advanced_data_hash] = advanced_data_hash if advanced_data_hash
    end
  end

  def create_filter_with_data(data_hash: nil, advanced_data_hash: nil)
    params = build_filter_params(data_hash: data_hash, advanced_data_hash: advanced_data_hash)

    filter = ::Journeys::Filters::CustomJourneyRequestFilter.deserialize_from_params(params)
    filter.visibility = {
      visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
      user_id: @agent.id
    }
    filter.user_id = @agent.id
    filter.save!
    filter
  end

  describe 'GET #show' do
    context 'query_hash options attribute' do
      it 'preserves options in query_hash conditions' do
        filter = create_filter_with_data(data_hash: [
          {
            'condition' => 'journey_request_journey_id',
            'operator' => 'is_in',
            'value' => '[{"id":"2","value":"Manoj Test 2"}]',
            'type' => 'default',
            'options' => { 'column_name' => 'journey_id' }
          }
        ])

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        condition = json['journey_request_filter']['query_hash'][0]
        expect(condition['options']).to eq({ 'column_name' => 'journey_id' })
      end

      it 'preserves both options and datasource' do
        filter = create_filter_with_data(data_hash: [
          {
            'condition' => 'status',
            'operator' => 'is_in',
            'value' => '1,2',
            'type' => 'default',
            'datasource' => 'local',
            'options' => { 'column_name' => 'status' }
          }
        ])

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        condition = json['journey_request_filter']['query_hash'][0]
        expect(condition['datasource']).to eq('local')
        expect(condition['options']).to eq({ 'column_name' => 'status' })
      end
    end

    context 'query_hash value transformation' do
      it 'parses JSON-stored autocomplete values for journey_request_journey_id' do
        filter = create_filter_with_data(data_hash: [
          {
            'condition' => 'journey_request_journey_id',
            'operator' => 'is_in',
            'value' => '[{"id":"2","value":"Manoj Test 2"}]',
            'type' => 'default',
            'options' => { 'column_name' => 'journey_id' }
          }
        ])

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        condition = json['journey_request_filter']['query_hash'][0]
        expect(condition['value']).to be_an(Array)
        expect(condition['value'][0]['id']).to eq('2')
        expect(condition['value'][0]['value']).to eq('Manoj Test 2')
      end

      it 'parses JSON-stored autocomplete values for workspace_id' do
        filter = create_filter_with_data(data_hash: [
          {
            'condition' => 'workspace_id',
            'operator' => 'is_in',
            'value' => '[{"id":"5","value":"IT Workspace"}]',
            'type' => 'default'
          }
        ])

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        condition = json['journey_request_filter']['query_hash'][0]
        expect(condition['value']).to be_an(Array)
        expect(condition['value'][0]['id']).to eq('5')
        expect(condition['value'][0]['value']).to eq('IT Workspace')
      end

      it 'splits comma-separated IDs for owner_id' do
        filter = create_filter_with_data(data_hash: [
          {
            'condition' => 'owner_id',
            'operator' => 'is_in',
            'value' => '100,200',
            'type' => 'default'
          }
        ])

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        condition = json['journey_request_filter']['query_hash'][0]
        expect(condition['value']).to be_an(Array)
        expect(condition['value']).to include('100', '200')
      end

      it 'splits comma-separated values for status is_in' do
        filter = create_filter_with_data(data_hash: [
          {
            'condition' => 'status',
            'operator' => 'is_in',
            'value' => '1,2',
            'type' => 'default'
          }
        ])

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        condition = json['journey_request_filter']['query_hash'][0]
        expect(condition['value']).to eq(%w[1 2])
      end

      it 'passes through scalar value for with_in operator' do
        filter = create_filter_with_data(data_hash: [
          {
            'condition' => 'created_at',
            'operator' => 'with_in',
            'value' => 'six_months',
            'type' => 'default'
          }
        ])

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        condition = json['journey_request_filter']['query_hash'][0]
        expect(condition['value']).to eq('six_months')
      end
    end

    context 'mixed conditions in query_hash' do
      it 'handles multiple conditions with different value types and options' do
        filter = create_filter_with_data(data_hash: [
          { 'condition' => 'created_at', 'operator' => 'with_in', 'value' => 'six_months', 'type' => 'default' },
          { 'condition' => 'journey_request_journey_id', 'operator' => 'is_in',
            'value' => '[{"id":"2","value":"Manoj Test 2"}]', 'type' => 'default',
            'options' => { 'column_name' => 'journey_id' } },
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => '1', 'type' => 'default' }
        ])

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        query_hash = json['journey_request_filter']['query_hash']

        expect(query_hash.length).to eq(3)
        expect(query_hash[0]['value']).to eq('six_months')
        expect(query_hash[1]['value'][0]['id']).to eq('2')
        expect(query_hash[1]['options']).to eq({ 'column_name' => 'journey_id' })
        expect(query_hash[2]['value']).to be_an(Array)
      end
    end

    context 'advanced_query_hash transformation' do
      it 'transforms advanced_query_hash with options preserved' do
        filter = create_filter_with_data(advanced_data_hash: {
          'all' => [
            {
              'condition' => 'basic-filters',
              'all' => [
                { 'condition' => 'journey_request_journey_id', 'operator' => 'is_in',
                  'value' => '[{"id":"3","value":"Onboarding"}]', 'type' => 'default',
                  'options' => { 'column_name' => 'journey_id' } },
                { 'condition' => 'status', 'operator' => 'is_in', 'value' => '1', 'type' => 'default' }
              ]
            }
          ]
        })

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        filter_response = json['journey_request_filter']

        expect(filter_response['advanced']).to eq(true)
        expect(filter_response['advanced_query_hash']).to be_a(Hash)

        grouping = filter_response['advanced_query_hash']['all'][0]
        journey_condition = grouping['all'].find { |c| c['condition'] == 'journey_request_journey_id' }
        expect(journey_condition['options']).to eq({ 'column_name' => 'journey_id' })
        expect(journey_condition['value']).to be_an(Array)
        expect(journey_condition['value'][0]['id']).to eq('3')
      end

      it 'sets advanced flag when advanced_data_hash is present' do
        filter = create_filter_with_data(advanced_data_hash: {
          'all' => [
            { 'condition' => 'status', 'operator' => 'is_in', 'value' => '1', 'type' => 'default' }
          ]
        })

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['journey_request_filter']['advanced']).to eq(true)
        expect(json['journey_request_filter']['advanced_query_hash']).to be_present
      end
    end

    context 'meta attribute' do
      it 'includes meta for requester_id autocomplete field' do
        filter = create_filter_with_data(data_hash: [
          {
            'condition' => 'requester_id',
            'operator' => 'is_in',
            'value' => @agent.id.to_s,
            'type' => 'default'
          }
        ])

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['journey_request_filter']).to have_key('meta')
      end
    end

    context 'default filters' do
      it 'returns a default filter successfully' do
        get :show, params: request_params.merge(id: 'in_progress')

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['journey_request_filter']['query_hash']).to be_an(Array)
      end
    end

    context 'filter with empty query_hash' do
      it 'returns filter without transforming blank query_hash' do
        filter = create_filter_with_data(data_hash: [])

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        expect(json['journey_request_filter']).to be_present
      end
    end

    context 'advanced filter only (no parallel basic query_hash)' do
      it 'transforms advanced_query_hash and sets advanced flag; basic query_hash is empty' do
        filter = create_filter_with_data(
          advanced_data_hash: {
            'all' => [
              { 'condition' => 'status', 'operator' => 'is_in', 'value' => '2', 'type' => 'default' }
            ]
          }
        )

        get :show, params: request_params.merge(id: filter.id)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)
        filter_response = json['journey_request_filter']
        expect(filter_response['advanced']).to eq(true)
        expect(filter_response['advanced_query_hash']).to be_present
        expect(filter_response['query_hash']).to be_blank
      end
    end
  end
end
