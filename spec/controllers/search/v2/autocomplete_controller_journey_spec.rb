# frozen_string_literal: true

require 'spec_helper'

describe Search::V2::AutocompleteController, 'Journey autocomplete', type: :controller do
  include ControllerTestHelper

  setup :activate_authlogic

  before(:each) do
    login_admin
    allow_any_instance_of(User).to receive(:privilege?).with(:view_journey_requests, nil, options: { account_level_access: false }).and_return(true)
  end

  describe '#journey_configs' do
    it 'returns results in id/value format when search returns journey configs' do
      journey_config = double('JourneyConfig', journey_id: 101, name: 'L3 Onboarding', title: nil)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([journey_config])

      get :journey_configs, params: { q: 'Onboarding' }, format: 'json'

      expect(response).to be_successful
      data = JSON.parse(response.body)
      expect(data['results']).to be_an(Array)
      expect(data['results'].size).to eq(1)
      expect(data['results'].first['id']).to eq(101)
      expect(data['results'].first['value']).to eq('L3 Onboarding')
    end

    it 'returns empty results when search returns nothing' do
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])

      get :journey_configs, params: { q: 'nonexistent' }, format: 'json'

      expect(response).to be_successful
      data = JSON.parse(response.body)
      expect(data['results']).to eq([])
    end
  end

  describe '#journey_requests' do
    it 'returns results in id/value format when search returns journey requests' do
      journey_request = double('JourneyRequest', display_id: 42, title: 'New Hire Setup', name: nil, human_display_id: 'JR-42')
      allow(journey_request).to receive(:respond_to?).with(:human_display_id).and_return(true)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([journey_request])

      get :journey_requests, params: { q: 'Setup' }, format: 'json'

      expect(response).to be_successful
      data = JSON.parse(response.body)
      expect(data['results']).to be_an(Array)
      expect(data['results'].size).to eq(1)
      expect(data['results'].first['id']).to eq(42)
      expect(data['results'].first['value']).to eq('New Hire Setup (JR-42)')
    end

    it 'returns empty results when search returns nothing' do
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])

      get :journey_requests, params: { q: 'nonexistent' }, format: 'json'

      expect(response).to be_successful
      data = JSON.parse(response.body)
      expect(data['results']).to eq([])
    end
  end

  describe '#journey_request_activities' do
    it 'returns results in id/value format when search returns activities' do
      activity = double('JourneyRequestActivity', activity_id: 5, name: 'Submit Form', title: nil)
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([activity])

      get :journey_request_activities, params: { q: 'Form' }, format: 'json'

      expect(response).to be_successful
      data = JSON.parse(response.body)
      expect(data['results']).to be_an(Array)
      expect(data['results'].size).to eq(1)
      expect(data['results'].first['id']).to eq(5)
      expect(data['results'].first['value']).to eq('Submit Form')
    end

    it 'returns empty results when search returns nothing' do
      allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return([])

      get :journey_request_activities, params: { q: 'nonexistent' }, format: 'json'

      expect(response).to be_successful
      data = JSON.parse(response.body)
      expect(data['results']).to eq([])
    end
  end
end
