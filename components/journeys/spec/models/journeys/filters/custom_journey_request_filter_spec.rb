# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Journeys::Filters::CustomJourneyRequestFilter, type: :model do
  include FactoryBot::Syntax::Methods
  include AccountHelper

  let(:account) { create_test_account }
  let(:user) { create(:user, account: account) }
  let(:filter) { described_class.new }

  before do
    account.make_current
    user.make_current
  end

  describe '::get_query_hash' do
    it 'returns default filter hash for known key' do
      result = described_class.get_query_hash('in_progress')
      expect(result).to eq(described_class::DEFAULT_FILTERS[:in_progress])
    end

    it 'returns nil for unknown filter key' do
      result = described_class.get_query_hash('unknown')
      expect(result).to be_nil
    end
  end

  describe '#default_filter' do
    it 'returns in_progress filter if filter_name is blank and from_export is false' do
      result = filter.default_filter('', false)
      expect(result).to eq(described_class::DEFAULT_FILTERS[:in_progress])
    end

    it 'returns all filter if filter_name is blank and from_export is true' do
      result = filter.default_filter('', true)
      expect(result).to eq(described_class::DEFAULT_FILTERS[:all])
    end

    it 'falls back to default if filter_name is unknown' do
      result = filter.default_filter('random_filter')
      expect(result).to eq(described_class::DEFAULT_FILTERS[:in_progress])
    end
  end

  describe '.deserialize_from_params' do
    context 'with basic query hash' do
      let(:params) do
        {
          filter_name: 'Test Filter',
          wf_model: 'journey_request',
          data_hash: [
            { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }
          ]
        }
      end

      it 'creates filter with basic query_hash' do
        filter = described_class.deserialize_from_params(params)
        expect(filter.name).to eq('Test Filter')
        expect(filter.query_hash).to be_present
        expect(filter.advanced_query_hash).to be_nil
      end

      it 'sets user_id' do
        filter = described_class.deserialize_from_params(params)
        expect(filter.user_id).to eq(user.id)
      end
    end

    context 'with advanced query hash' do
      let(:params) do
        {
          filter_name: 'Advanced Filter',
          wf_model: 'journey_request',
          advanced_data_hash: {
            'all' => [
              { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }
            ],
            'any' => [
              { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => ['0'] }
            ]
          }
        }
      end

      it 'creates filter with advanced_query_hash' do
        filter = described_class.deserialize_from_params(params)
        expect(filter.name).to eq('Advanced Filter')
        expect(filter.advanced_query_hash).to be_present
        expect(filter.query_hash).to be_nil
      end

      it 'combines all and any conditions' do
        filter = described_class.deserialize_from_params(params)
        # Should have processed both all and any conditions
        expect(filter.advanced_query_hash['all']).to be_present
        expect(filter.advanced_query_hash['any']).to be_present
      end
    end

    context 'with default filter name' do
      let(:params) do
        {
          filter_name: 'in_progress',
          wf_model: 'journey_request',
          data_hash: nil
        }
      end

      it 'uses default filter hash when data_hash is blank' do
        filter = described_class.deserialize_from_params(params)
        expect(filter.query_hash).to eq(described_class::DEFAULT_FILTERS[:in_progress])
      end
    end

    context 'with JSON string data_hash' do
      let(:params) do
        {
          filter_name: 'Test Filter',
          wf_model: 'journey_request',
          data_hash: '[{"condition":"status","operator":"is_in","value":["1"]}]'
        }
      end

      it 'decodes JSON string' do
        filter = described_class.deserialize_from_params(params)
        expect(filter.query_hash).to be_an(Array)
        expect(filter.query_hash.first['condition']).to eq('status')
      end
    end
  end

  describe '#process_advanced_query_hash_for_deserialize' do
    let(:advanced_data_hash) do
      {
        'all' => [
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }
        ],
        'any' => [
          { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => ['0'] }
        ]
      }
    end

    it 'normalizes advanced query hash' do
      result = filter.send(:process_advanced_query_hash_for_deserialize, advanced_data_hash)
      expect(filter.advanced_query_hash).to be_present
      expect(filter.query_hash).to be_nil
      expect(result).to be_an(Array)
    end

    it 'combines all and any conditions' do
      result = filter.send(:process_advanced_query_hash_for_deserialize, advanced_data_hash)
      expect(result.length).to eq(2) # all + any
    end
  end

  describe '#process_basic_query_hash_for_deserialize' do
    let(:params) do
      {
        data_hash: [
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }
        ],
        filter_name: 'test'
      }
    end

    it 'processes basic query hash' do
      result = filter.send(:process_basic_query_hash_for_deserialize, params)
      expect(filter.query_hash).to be_present
      expect(filter.advanced_query_hash).to be_nil
      expect(result).to be_an(Array)
    end

    it 'uses default filter when data_hash is blank' do
      params[:data_hash] = nil
      filter.send(:process_basic_query_hash_for_deserialize, params)
      # When filter_name is 'test' and it doesn't exist in DEFAULT_FILTERS, it falls back to :all
      expect(filter.query_hash).to eq(described_class::DEFAULT_FILTERS[:all])
    end
  end

  describe '#serialize_to_params' do
    let(:filter) do
      described_class.new.tap do |f|
        f.id = 1
        f.name = 'Test Filter'
        f.query_hash = [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }]
        f.advanced_query_hash = nil
      end
    end

    it 'serializes filter to params' do
      result = filter.serialize_to_params
      expect(result[:wf_type]).to eq(described_class.name)
      expect(result[:data_hash]).to eq(filter.query_hash)
      expect(result[:advanced_data_hash]).to be_nil
    end

    it 'includes advanced_query_hash when present' do
      filter.advanced_query_hash = { 'all' => [] }
      result = filter.serialize_to_params
      expect(result[:advanced_data_hash]).to be_present
    end
  end

  describe '#permission?' do
    let(:filter) do
      # Use new with model_class_name to avoid default 'Helpdesk::Ticket' being set
      filter = described_class.new('journey_request')
      filter.account = account
      filter.name = 'Test Filter'
      filter.user = user
      filter.data = { data_hash: [] }
      filter.visibility = {
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents],
        user_id: user.id
      }
      filter.save!
      filter
    end

    before do
      # Update visibility for specific tests
      filter.accessible.update(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents]) if filter.accessible
    end

    it 'returns true for all_agents visibility' do
      expect(filter.permission?(user)).to be true
    end

    it 'returns true for only_me when user matches' do
      filter.accessible.update(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
      expect(filter.permission?(user)).to be true
    end

    it 'returns false for only_me when user does not match' do
      other_user = create(:user, account: account)
      filter.accessible.update(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
      expect(filter.permission?(other_user)).to be false
    end
  end
end
