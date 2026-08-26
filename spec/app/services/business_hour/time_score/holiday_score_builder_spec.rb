# frozen_string_literal: true
require 'rails_helper'
RSpec.describe BusinessHour::TimeScore::HolidayScoreBuilder do
  let(:business_calendar) { FactoryBot.build_stubbed(:business_calendars) }
  let(:days) { business_calendar.holiday_data.map(&:first) }
  let(:action) { :update }
  let(:shard_name) { 'shard_1' }
  let(:utc_offset) { '+05:30' }
  let(:start_key) { 'shard_1_FULLWEEK_BUSINESS_HOUR_HOLIDAY_ON' }
  let(:end_key) { 'shard_1_FULLWEEK_BUSINESS_HOUR_HOLIDAY_OFF' }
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
        start_key => [[35670, "#{@account.id}:#{business_calendar_id}:01-26"], [326550, "#{@account.id}:#{business_calendar_id}:08-15"]],
        end_key => [[37109, "#{@account.id}:#{business_calendar_id}:01-26"], [327989, "#{@account.id}:#{business_calendar_id}:08-15"]]
      })
    end
  end

  describe '#start_score' do
    it 'calculates the yearly score for the start time' do
      expect(UtcTimeScoreCalculator).to receive(:yearly_score).with('Jan 26 12:00 AM UTC+05:30').and_call_original
      result = builder.send(:start_score, 'Jan 26')
      expect(result).to eq(35670)
    end
  end

  describe '#end_score' do
    it 'calculates the yearly score for the end time' do
      expect(UtcTimeScoreCalculator).to receive(:yearly_score).with('Jan 26 11:59 PM UTC+05:30').and_call_original
      result = builder.send(:end_score, 'Jan 26')
      expect(result).to eq(37109)
    end
  end

  describe '#start_key' do
    it 'returns the correct Redis key for start' do
      expect(builder.send(:start_key)).to eq(start_key)
    end
  end

  describe '#end_key' do
    it 'returns the correct Redis key for end' do
      expect(builder.send(:end_key)).to eq(end_key)
    end
  end

  describe '#member' do
    it 'returns the correct member string for a given day' do
      expect(builder.send(:member, 'Jan 26')).to eq("#{@account.id}:#{business_calendar_id}:01-26")
    end
  end

  describe '#format_date' do
    it 'formats the date string to MM-DD' do
      expect(builder.send(:format_date, 'Jan 26')).to eq('01-26')
    end
  end
end
