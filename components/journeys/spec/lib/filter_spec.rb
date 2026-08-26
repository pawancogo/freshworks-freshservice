# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Journeys::Filter do
  describe '.default_views' do
    before do
      @account.reload
      @agent.make_current
      @account.make_current
      allow(Account).to receive(:current).and_return(@account)
      allow(User).to receive(:current).and_return(@agent)
    end

    it 'returns only the default visible filters regardless of privileges' do
      allow(@agent).to receive(:privilege?).with(:admin_tasks).and_return(true)
      allow(described_class).to receive(:journey_type_filters).and_return({
        onboarding_journeys: {
          conditions: [{ condition: 'type', operator: 'is_in', value: '101' }],
          category: 'onboarding',
          category_name: 'Onboarding'
        }
      })

      result = described_class.default_views

      ids = result.map { |f| f[:id].to_s }
      expect(ids).to match_array(Journeys::Filter::DEFAULT_VISIBLE_JOURNEY_FILTERS)
      expect(result).to all(include(:id, :name, :default))
    end

    it 'returns filters with correct structure and translated names' do
      allow(described_class).to receive(:translate_filter_name).and_call_original

      result = described_class.default_views

      expect(result).to all(include(:id, :name, :default))
      result.each do |filter|
        expect(Journeys::Filter::DEFAULT_VISIBLE_JOURNEY_FILTERS).to include(filter[:id])
        expect(filter[:name]).to be_a(String)
        expect(filter[:default]).to be(true)
      end
    end
  end

  describe '.default_visible_filters' do
    it 'returns default visible filters constant' do
      expect(described_class.default_visible_filters).to eq(Journeys::Filter::DEFAULT_VISIBLE_JOURNEY_FILTERS)
    end
  end

  describe '.translate_filter_name' do
    it 'returns humanized fallback if translation is missing' do
      filter_key = 'non_existent_filter'

      expect(I18n).to receive(:t).with(
        "js_translations.journeys.filter_views.#{filter_key}",
        default: filter_key.to_s.humanize.titleize
      ).and_call_original

      result = described_class.translate_filter_name(filter_key)
      expect(result).to eq(filter_key.to_s.humanize.titleize)
    end
  end

  describe '.default_query_hash_for' do
    it 'returns only created_at condition when journey type filter is absent' do
      result = described_class.default_query_hash_for('non_existent_filter')

      expect(result).to contain_exactly(
        a_hash_including(
          condition: 'created_at',
          operator: 'with_in',
          value: 'six_months',
          type: 'default'
        )
      )
    end

    it 'merges journey type conditions with created_at condition when journey type filter exists' do
      allow(described_class).to receive(:journey_type_filters).and_return({
        onboarding_journeys: {
          conditions: [{ condition: 'type', operator: 'is_in', value: '101' }],
          category: 'onboarding',
          category_name: 'Onboarding'
        }
      })

      result = described_class.default_query_hash_for('onboarding_journeys')

      expect(result).to include(
        a_hash_including(condition: 'type', operator: 'is_in', value: '101'),
        a_hash_including(condition: 'created_at', operator: 'with_in', value: 'six_months', type: 'default')
      )
    end
  end

  describe '.journey_type_filters' do
    it 'returns empty hash when fetch_journey_types raises an error' do
      allow(described_class).to receive(:fetch_journey_types).and_raise(StandardError.new('Boom'))

      expect(described_class.journey_type_filters).to eq({})
    end
  end

  describe '.fetch_journey_types' do
    it 'returns empty array when fetch_journey_types encounters an error' do
      account = double('Account', id: 1)
      allow(MemcacheKeys).to receive(:key).and_return('some_key')
      allow(MemcacheKeys).to receive(:fetch).and_raise(StandardError.new('Fetch failed'))

      expect(described_class.fetch_journey_types(account)).to eq([])
    end
  end
end
