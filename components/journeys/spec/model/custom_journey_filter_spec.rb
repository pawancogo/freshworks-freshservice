# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Journeys::Filters::CustomJourneyRequestFilter do
  include UsersHelper

  let(:user) { add_new_user(@account) }
  let(:filter) { described_class.new }

  before do
    user.make_current
    @account.make_current
  end

  describe '::get_query_hash' do
    it 'returns default filter hash for a known key' do
      result = described_class.get_query_hash('in_progress')
      expect(result).to eq(Journeys::Filters::CustomJourneyRequestFilter::DEFAULT_FILTERS[:in_progress])
    end

    it 'returns nil for unknown filter key' do
      result = described_class.get_query_hash('unknown')
      expect(result).to be_nil
    end
  end

  describe '#default_filter' do
    it 'returns in_progress filter if filter_name is blank and from_export is false' do
      result = filter.default_filter('', false)
      expect(result).to eq(Journeys::Filters::CustomJourneyRequestFilter::DEFAULT_FILTERS[:in_progress])
    end

    it 'returns all filter if filter_name is blank and from_export is true' do
      result = filter.default_filter('', true)
      expect(result).to eq(Journeys::Filters::CustomJourneyRequestFilter::DEFAULT_FILTERS[:all])
    end

    it 'falls back to default if filter_name is unknown' do
      result = filter.default_filter('random_filter')
      expect(result).to eq(Journeys::Filters::CustomJourneyRequestFilter::DEFAULT_FILTERS[:in_progress])
    end
  end

  describe '.deserialize_from_params' do
    it 'creates a new filter with params' do
      params = {
        wf_model: 'Journeys',
        wf_id: 101,
        filter_name: 'in_progress',
        data_hash: [
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => 'open' }
        ]
      }

      allow(Account.current).to receive(:custom_journey_request_filters).and_return(double(new: filter))
      result = described_class.deserialize_from_params(params)
      expect(result).to be_a(Journeys::Filters::CustomJourneyRequestFilter)
      expect(result.name).to eq('in_progress')
    end
  end

  describe '#deserialize_from_params' do
    it 'deserializes filter from params and sets query hash' do
      params = {
        wf_model: 'Journeys',
        wf_id: 101,
        filter_name: 'in_progress',
        data_hash: [
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => 'open' }
        ]
      }

      filter.deserialize_from_params(params)
      expect(filter.name).to eq('in_progress')
      expect(filter.query_hash).to be_an(Array)
    end
  end

  describe '#serialize_to_params' do
    it 'returns expected hash' do
      filter.name = 'in_progress'
      filter.query_hash = [{ condition: 'status', operator: 'is_in', value: 'open' }]

      serialized = filter.serialize_to_params
      expect(serialized).to include(:wf_type, :wf_model, :data_hash)
      expect(serialized[:data_hash]).to eq(filter.query_hash)
    end
  end

  describe '::default_field_filters' do
    it 'returns all default filters' do
      expect(described_class.default_field_filters).to eq(described_class::DEFAULT_FILTERS)
    end
  end
end
