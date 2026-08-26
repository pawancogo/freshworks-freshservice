# frozen_string_literal: true
require_relative '../../spec_helper'

module Csat
  RSpec.describe FilterTriggers, type: :model do
    let(:params) { { 'query_hash' => query_hash } }
    let(:query_hash) do
      [
        { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'value' => 'today' },
        { 'condition' => 'trigger_created_by', 'operator' => 'is_in', 'value' => [1, 2, 3] }
      ]
    end
    let(:filter_triggers) { described_class.new(params) }

    describe '# initialize' do
      it 'initializes with params and sets custom_filter' do
        expect(filter_triggers.params).to eq(params)
        expect(filter_triggers.custom_filter).to be true
      end
    end

    describe '# construct_query' do
      it 'constructs the correct SQL fragments and values' do
        sql_query, *values = filter_triggers.send(:construct_query, query_hash)
        expect(sql_query).to eq('created_at >= ? AND created_by IN (?)')
        expect(values[0]).to eq(Time.zone.now.beginning_of_day.utc.iso8601)
        expect(values[1]).to eq([1, 2, 3])
      end

      it 'constructs the correct SQL fragments and values' do
        query_hash[1]['operator'] = nil
        sql_query, *values = filter_triggers.send(:construct_query, query_hash)
        expect(sql_query).to eq('created_at >= ?')
        expect(values.first).to eq(Time.zone.now.beginning_of_day.utc.iso8601)
      end

      it 'constructs the correct SQL fragments and values for yesterday use case' do
        query_hash[1]['operator'] = nil
        query_hash[0]['value'] = 'yesterday'
        sql_query, *values = filter_triggers.send(:construct_query, query_hash)
        expect(sql_query).to eq('created_at BETWEEN ? AND ?')
        expect(values.first).to eq((Time.zone.today - 1).beginning_of_day.utc.iso8601)
        expect(values.second).to eq((Time.zone.today - 1).end_of_day.utc.iso8601)
      end

      it 'constructs the correct SQL fragments and values for any use case' do
        query_hash[0]['value'] = '-1'
        sql_query, *values = filter_triggers.send(:construct_query, query_hash)
        expect(sql_query).to eq('created_by IN (?)')
        expect(values.first).to eq([1, 2, 3])
      end
    end

    describe '# format_date' do
      it 'returns the correct time for minutes ago' do
        expect(filter_triggers.send(:format_date, '60')).to be_within(1.second).of(Time.zone.now - 60.minutes)
      end

      it 'returns today\'s date format' do
        expect(filter_triggers.send(:format_date, 'today')).to eq(Time.zone.now.beginning_of_day)
      end

      it 'returns yesterday\'s date format' do
        expect(filter_triggers.send(:format_date, 'yesterday').to_date).to eq(Time.zone.now.yesterday.to_date)
      end

      it 'returns the date of one week ago format' do
        expect(filter_triggers.send(:format_date, 'week').to_date).to eq(Time.zone.now.beginning_of_week.to_date)
      end

      it 'returns the date of one month ago format' do
        expect(filter_triggers.send(:format_date, 'month').to_date).to eq(Time.zone.now.beginning_of_month.to_date)
      end

      it 'returns the date of two months ago format' do
        expect(filter_triggers.send(:format_date, 'two_months').to_date).to eq(Time.zone.now.beginning_of_day.ago(2.months).to_date)
      end

      it 'returns the date of six months ago format' do
        expect(filter_triggers.send(:format_date, 'six_months').to_date).to be_eql(Time.zone.now.beginning_of_day.ago(6.months).to_date)
      end

      it 'returns nil' do
        expect(filter_triggers.send(:format_date, nil)).to be_nil
      end
    end
  end
end
