# frozen_string_literal: true
require 'rails_helper'
RSpec.describe BusinessHour::TimeScore::WorkdayScoreBuilder do
  let(:business_calendar) { FactoryBot.build_stubbed(:business_calendars) }
  let(:days) { business_calendar.weekdays }
  let(:action) { :update }
  let(:shard_name) { 'shard_1' }
  let(:utc_offset) { '+05:30' }
  let(:business_calendar_id) { business_calendar.id }

  subject(:builder) { described_class.new(business_calendar: business_calendar, days: days, action: action) }

  before do
    allow(builder).to receive(:shard_name).and_return(shard_name)
    allow(builder).to receive(:utc_offset).and_return(utc_offset)
  end

  describe '#initialize' do
    it 'initialize with all arguments provided' do
      expect(builder.business_calendar).to eq(business_calendar)
      expect(builder.days).to eq(days)
      expect(builder.action).to eq(action)
      expect(builder.shard_name).to eq(shard_name)
      expect(builder.utc_offset).to eq(utc_offset)
    end
  end

  describe '#call' do
    it 'returns a hash with start_key and end_key' do
      result = builder.call
      expect(result).to eq({
        'shard_1_BUSINESS_HOUR_ON' => [[1590, "#{@account.id}:#{business_calendar_id}:1"], [3030, "#{@account.id}:#{business_calendar_id}:2"], [4470, "#{@account.id}:#{business_calendar_id}:3"], [5910, "#{@account.id}:#{business_calendar_id}:4"], [7350, "#{@account.id}:#{business_calendar_id}:5"]],
        'shard_1_BUSINESS_HOUR_OFF' => [[2130, "#{@account.id}:#{business_calendar_id}:1"], [3570, "#{@account.id}:#{business_calendar_id}:2"], [5010, "#{@account.id}:#{business_calendar_id}:3"], [6450, "#{@account.id}:#{business_calendar_id}:4"], [7890, "#{@account.id}:#{business_calendar_id}:5"]]
      })
    end
  end

  describe '#start_score' do
    it 'calculates the weekly score for the start time' do
      expect(UtcTimeScoreCalculator).to receive(:weekly_score).with('MONDAY 08:00 AM UTC+05:30').and_call_original
      result = builder.send(:start_score, 1)
      expect(result).to eq(1590)
    end
  end

  describe '#end_score' do
    it 'calculates the weekly score for the end time' do
      expect(UtcTimeScoreCalculator).to receive(:weekly_score).with('MONDAY 05:00 PM UTC+05:30').and_call_original
      result = builder.send(:end_score, 1)
      expect(result).to eq(2130)
    end
  end

  describe '#start_key' do
    it 'returns the correct Redis key for start' do
      expect(builder.send(:start_key)).to eq('shard_1_BUSINESS_HOUR_ON')
    end
  end

  describe '#end_key' do
    it 'returns the correct Redis key for end' do
      expect(builder.send(:end_key)).to eq('shard_1_BUSINESS_HOUR_OFF')
    end
  end

  describe '#member' do
    it 'returns the correct member string for a given day' do
      expect(builder.send(:member, 1)).to eq("#{@account.id}:#{business_calendar_id}:1")
    end
  end

  describe '#format_time_string' do
    it 'formats the time string with the correct weekday, time, and UTC offset' do
      expect(builder.send(:format_time_string, '09:30 AM', 1)).to eq('MONDAY 09:30 AM UTC+05:30')
    end

    it 'formats the time string with the correct weekday, time without seconds, and UTC offset' do
      expect(builder.send(:format_time_string, '11:59:50 PM', 1)).to eq('MONDAY 11:59 PM UTC+05:30')
    end
  end
end
