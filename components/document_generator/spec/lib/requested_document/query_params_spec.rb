# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RequestedDocument::QueryParams, type: :unit do
  include ActiveSupport::Testing::TimeHelpers
  describe '#initialize' do
    it 'sets default values' do
      query_params = described_class.new(conditions: [])

      expect(query_params.page).to eq(1)
      expect(query_params.per_page).to eq(30)
      expect(query_params.conditions).to eq([])
      expect(query_params.sort_by).to be_nil
      expect(query_params.sort_order).to be_nil
    end

    it 'accepts custom page and per_page' do
      query_params = described_class.new(conditions: [], page: 5, per_page: 50)

      expect(query_params.page).to eq(5)
      expect(query_params.per_page).to eq(50)
    end

    it 'enforces minimum page of 1' do
      query_params = described_class.new(conditions: [], page: 0)
      expect(query_params.page).to eq(1)

      query_params = described_class.new(conditions: [], page: -5)
      expect(query_params.page).to eq(1)
    end

    it 'enforces minimum per_page of 1' do
      query_params = described_class.new(conditions: [], per_page: 0)
      expect(query_params.per_page).to eq(1)

      query_params = described_class.new(conditions: [], per_page: -10)
      expect(query_params.per_page).to eq(1)
    end

    it 'enforces maximum per_page of MAX_PER_PAGE' do
      query_params = described_class.new(conditions: [], per_page: 500)
      expect(query_params.per_page).to eq(described_class::MAX_PER_PAGE)
    end

    it 'converts string page and per_page to integers' do
      query_params = described_class.new(conditions: [], page: '3', per_page: '25')

      expect(query_params.page).to eq(3)
      expect(query_params.per_page).to eq(25)
    end

    it 'preserves sort_order' do
      query_params = described_class.new(conditions: [], sort_order: :desc)
      expect(query_params.sort_order).to eq(:desc)
    end
  end

  describe '#transform_date_range_value' do
    let(:query_params) { described_class.new(conditions: []) }

    before do
      # Freeze time for consistent test results
      allow(Time).to receive(:zone).and_return(ActiveSupport::TimeZone['UTC'])
      travel_to Time.zone.local(2026, 1, 20, 12, 0, 0)
    end

    describe 'preset date ranges' do
      it 'transforms "today" to beginning and end of current day' do
        result = query_params.send(:transform_date_range_value, 'today')

        expect(result).to be_an(Array)
        expect(result.size).to eq(2)
        expect(result[0]).to eq('2026-01-20T00:00:00Z')
        expect(result[1]).to eq('2026-01-20T23:59:59Z')
      end

      it 'transforms "yesterday" to beginning and end of previous day' do
        result = query_params.send(:transform_date_range_value, 'yesterday')

        expect(result).to be_an(Array)
        expect(result[0]).to eq('2026-01-19T00:00:00Z')
        expect(result[1]).to eq('2026-01-19T23:59:59Z')
      end

      it 'transforms "week" to beginning and end of current week' do
        result = query_params.send(:transform_date_range_value, 'week')

        expect(result).to be_an(Array)
        # Week starts on Monday in Rails default
        expect(result[0]).to eq('2026-01-19T00:00:00Z')
        expect(result[1]).to eq('2026-01-25T23:59:59Z')
      end

      it 'transforms "month" to beginning and end of current month' do
        result = query_params.send(:transform_date_range_value, 'month')

        expect(result).to be_an(Array)
        expect(result[0]).to eq('2026-01-01T00:00:00Z')
        expect(result[1]).to eq('2026-01-31T23:59:59Z')
      end

      it 'transforms "two_months" to 2 months ago until end of today' do
        result = query_params.send(:transform_date_range_value, 'two_months')

        expect(result).to be_an(Array)
        expect(result[0]).to eq('2025-11-20T00:00:00Z')
        expect(result[1]).to eq('2026-01-20T23:59:59Z')
      end

      it 'transforms "six_months" to 6 months ago until end of today' do
        result = query_params.send(:transform_date_range_value, 'six_months')

        expect(result).to be_an(Array)
        expect(result[0]).to eq('2025-07-20T00:00:00Z')
        expect(result[1]).to eq('2026-01-20T23:59:59Z')
      end
    end

    describe 'minute-based presets' do
      it 'transforms "5" to last 5 minutes' do
        result = query_params.send(:transform_date_range_value, '5')

        expect(result).to be_an(Array)
        expect(result[0]).to eq('2026-01-20T11:55:00Z')
        expect(result[1]).to eq('2026-01-20T12:00:00Z')
      end

      it 'transforms "60" to last 60 minutes' do
        result = query_params.send(:transform_date_range_value, '60')

        expect(result).to be_an(Array)
        expect(result[0]).to eq('2026-01-20T11:00:00Z')
        expect(result[1]).to eq('2026-01-20T12:00:00Z')
      end

      it 'transforms "1440" to last 24 hours' do
        result = query_params.send(:transform_date_range_value, '1440')

        expect(result).to be_an(Array)
        expect(result[0]).to eq('2026-01-19T12:00:00Z')
        expect(result[1]).to eq('2026-01-20T12:00:00Z')
      end

      it 'handles any parsable positive integer' do
        result = query_params.send(:transform_date_range_value, '123')

        expect(result).to be_an(Array)
        expect(result[0]).to eq('2026-01-20T09:57:00Z')
        expect(result[1]).to eq('2026-01-20T12:00:00Z')
      end

      it 'handles large minute values' do
        result = query_params.send(:transform_date_range_value, '10080') # 1 week in minutes

        expect(result).to be_an(Array)
        expect(result[0]).to eq('2026-01-13T12:00:00Z')
        expect(result[1]).to eq('2026-01-20T12:00:00Z')
      end
    end

    describe 'array pass-through' do
      it 'returns array values unchanged' do
        input = ['2024-01-01T00:00:00Z', '2024-12-31T23:59:59Z']
        result = query_params.send(:transform_date_range_value, input)

        expect(result).to eq(input)
        expect(result).to be(input) # Same object reference
      end
    end

    describe 'hash with from/to keys' do
      it 'transforms hash with symbol keys to array' do
        input = { from: '2024-01-01T00:00:00Z', to: '2024-12-31T23:59:59Z' }
        result = query_params.send(:transform_date_range_value, input)

        expect(result).to be_an(Array)
        expect(result).to eq(['2024-01-01T00:00:00Z', '2024-12-31T23:59:59Z'])
      end

      it 'transforms hash with string keys to array' do
        input = { 'from' => '2024-01-01T00:00:00Z', 'to' => '2024-12-31T23:59:59Z' }
        result = query_params.send(:transform_date_range_value, input)

        expect(result).to be_an(Array)
        expect(result).to eq(['2024-01-01T00:00:00Z', '2024-12-31T23:59:59Z'])
      end
    end

    describe 'non-matching values' do
      it 'passes through unrecognized string values' do
        result = query_params.send(:transform_date_range_value, 'invalid')
        expect(result).to eq('invalid')
      end

      it 'passes through strings that look like integers but have leading zeros' do
        result = query_params.send(:transform_date_range_value, '007')
        expect(result).to eq('007')
      end

      it 'passes through empty string' do
        result = query_params.send(:transform_date_range_value, '')
        expect(result).to eq('')
      end

      it 'passes through zero' do
        result = query_params.send(:transform_date_range_value, '0')
        expect(result).to eq('0')
      end

      it 'passes through negative integers' do
        result = query_params.send(:transform_date_range_value, '-5')
        expect(result).to eq('-5')
      end
    end
  end

  describe '#date_range_condition?' do
    let(:query_params) { described_class.new(conditions: []) }

    it 'returns true when type is date and operator is is_in_the_range' do
      condition = { condition: 'created_at', operator: 'is_in_the_range', type: 'date', value: 'today' }
      expect(query_params.send(:date_range_condition?, condition)).to be true
    end

    it 'returns false when type is not date' do
      condition = { condition: 'status', operator: 'is_in_the_range', value: [1, 2] }
      expect(query_params.send(:date_range_condition?, condition)).to be false
    end

    it 'returns false when operator is not is_in_the_range' do
      condition = { condition: 'created_at', operator: 'is', type: 'date', value: '2024-01-01' }
      expect(query_params.send(:date_range_condition?, condition)).to be false
    end

    it 'returns false when both type and operator do not match' do
      condition = { condition: 'status', operator: 'is', value: 1 }
      expect(query_params.send(:date_range_condition?, condition)).to be false
    end
  end

  describe 'condition transformation' do
    before do
      allow(Time).to receive(:zone).and_return(ActiveSupport::TimeZone['UTC'])
      travel_to Time.zone.local(2026, 1, 20, 12, 0, 0)
    end

    it 'transforms date conditions with preset values' do
      conditions = [
        { condition: 'created_at', operator: 'is_in_the_range', type: 'date', value: 'today' }
      ]
      query_params = described_class.new(conditions: conditions)

      expect(query_params.conditions.first[:value]).to eq(['2026-01-20T00:00:00Z', '2026-01-20T23:59:59Z'])
    end

    it 'transforms date conditions with minute values' do
      conditions = [
        { condition: 'created_at', operator: 'is_in_the_range', type: 'date', value: '30' }
      ]
      query_params = described_class.new(conditions: conditions)

      expect(query_params.conditions.first[:value]).to eq(['2026-01-20T11:30:00Z', '2026-01-20T12:00:00Z'])
    end

    it 'preserves array values for date conditions' do
      conditions = [
        { condition: 'created_at', operator: 'is_in_the_range', type: 'date', value: %w[2024-01-01 2024-12-31] }
      ]
      query_params = described_class.new(conditions: conditions)

      expect(query_params.conditions.first[:value]).to eq(%w[2024-01-01 2024-12-31])
    end

    it 'transforms hash values with from/to keys for date conditions' do
      conditions = [
        { condition: 'generated_at', operator: 'is_in_the_range', type: 'date', value: { from: '2026-02-10T00:00:00.000-05:00', to: '2026-02-10T23:59:59.000-05:00' } }
      ]
      query_params = described_class.new(conditions: conditions)

      expect(query_params.conditions.first[:value]).to eq(['2026-02-10T00:00:00.000-05:00', '2026-02-10T23:59:59.000-05:00'])
    end

    it 'does not transform non-date conditions' do
      conditions = [
        { condition: 'status', operator: 'is', value: 1 }
      ]
      query_params = described_class.new(conditions: conditions)

      expect(query_params.conditions.first[:value]).to eq(1)
    end

    it 'does not transform date conditions with non-range operators' do
      conditions = [
        { condition: 'created_at', operator: 'is', type: 'date', value: 'today' }
      ]
      query_params = described_class.new(conditions: conditions)

      expect(query_params.conditions.first[:value]).to eq('today')
    end

    it 'handles multiple conditions with mixed types' do
      conditions = [
        { condition: 'created_at', operator: 'is_in_the_range', type: 'date', value: 'today' },
        { condition: 'status', operator: 'is_in', value: [1, 2, 3] },
        { condition: 'updated_at', operator: 'is_in_the_range', type: 'date', value: '60' }
      ]
      query_params = described_class.new(conditions: conditions)

      expect(query_params.conditions[0][:value]).to eq(['2026-01-20T00:00:00Z', '2026-01-20T23:59:59Z'])
      expect(query_params.conditions[1][:value]).to eq([1, 2, 3])
      expect(query_params.conditions[2][:value]).to eq(['2026-01-20T11:00:00Z', '2026-01-20T12:00:00Z'])
    end

    it 'preserves other condition attributes' do
      conditions = [
        { condition: 'created_at', operator: 'is_in_the_range', type: 'date', value: 'today' }
      ]
      query_params = described_class.new(conditions: conditions)

      expect(query_params.conditions.first[:condition]).to eq('created_at')
      expect(query_params.conditions.first[:operator]).to eq('is_in_the_range')
      expect(query_params.conditions.first[:type]).to eq('date')
    end

    it 'does not mutate original conditions' do
      original_conditions = [
        { condition: 'created_at', operator: 'is_in_the_range', type: 'date', value: 'today' }
      ]
      described_class.new(conditions: original_conditions)

      expect(original_conditions.first[:value]).to eq('today')
    end
  end

  describe 'constants' do
    it 'defines DATE_RANGE_PRESETS' do
      expect(described_class::DATE_RANGE_PRESETS).to contain_exactly(
        'today', 'yesterday', 'week', 'month', 'two_months', 'six_months'
      )
    end

    it 'has frozen DATE_RANGE_PRESETS' do
      expect(described_class::DATE_RANGE_PRESETS).to be_frozen
    end

    it 'defines DEFAULTS' do
      expect(described_class::DEFAULTS).to eq({ page: 1, per_page: 30 })
    end

    it 'defines MAX_PER_PAGE' do
      expect(described_class::MAX_PER_PAGE).to eq(100)
    end
  end
end
