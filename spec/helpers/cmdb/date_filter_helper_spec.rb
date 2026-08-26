# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Cmdb::DateFilterHelper, type: :helper do
  describe 'constructs date filter query ' do
    context 'when named filter passed is ' do
      it ' today' do
        expected_response = "created_at :> '#{Time.zone.now.beginning_of_day.utc.iso8601}' AND created_at :< '#{Time.zone.now.end_of_day.utc.iso8601}'"
        actual_response = described_class.new('created_at', 'today').filter
        expect(actual_response).to eq(expected_response)
      end

      it 'yesterday' do
        expected_response = "created_at :> '#{Time.zone.now.yesterday.beginning_of_day.utc.iso8601}' AND created_at :< '#{Time.zone.now.beginning_of_day.utc.iso8601}'"
        actual_response = described_class.new('created_at', 'yesterday').filter
        expect(actual_response).to eq(expected_response)
      end

      it 'this week' do
        expected_response = "created_at :> '#{Time.zone.now.beginning_of_week.utc.iso8601}' AND created_at :< '#{Time.zone.now.end_of_week.utc.iso8601}'"
        actual_response = described_class.new('created_at', 'this_week').filter
        expect(actual_response).to eq(expected_response)
      end

      it 'this month' do
        expected_response = "created_at :> '#{Time.zone.now.beginning_of_month.utc.iso8601}' AND created_at :< '#{Time.zone.now.end_of_month.utc.iso8601}'"
        actual_response = described_class.new('created_at', 'this_month').filter
        expect(actual_response).to eq(expected_response)
      end

      it 'two months' do
        expected_response = "created_at :> '#{Time.zone.now.beginning_of_day.ago(2.months).utc.iso8601}' AND created_at :< '#{Time.zone.now.end_of_day.utc.iso8601}'"
        actual_response = described_class.new('created_at', 'two_months').filter
        expect(actual_response).to eq(expected_response)
      end

      it 'six months' do
        expected_response = "created_at :> '#{Time.zone.now.beginning_of_day.ago(6.months).utc.iso8601}' AND created_at :< '#{Time.zone.now.end_of_day.utc.iso8601}'"
        actual_response = described_class.new('created_at', 'six_months').filter
        expect(actual_response).to eq(expected_response)
      end
    end

    it 'custom range' do
      two_days_ago = Time.zone.now.beginning_of_day.ago(2.days)
      today = Time.zone.now.beginning_of_day
      expected_response = "created_at :> '#{two_days_ago.utc.iso8601}' AND created_at :< '#{today.utc.iso8601}'"
      actual_response = described_class.new('created_at', {'from' => two_days_ago.to_s, 'to' => today.to_s}).filter
      expect(actual_response).to eq(expected_response)
    end

    context 'when invalid value is passed for ' do
      it 'named filter' do
        expect { described_class.new('created_at', 'one_year').filter }.to raise_error(ActionController::BadRequest)
      end

      it 'custom filter' do
        expect { described_class.new('created_at', { 'from' => Time.zone.now.beginning_of_day.ago(2.days).to_s }).filter }.to raise_error(ActionController::BadRequest)
      end
    end
  end
end
