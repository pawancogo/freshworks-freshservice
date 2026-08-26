# frozen_string_literal: true
require "#{ROOT}/lib/business_calendar_helper"
RSpec.describe BusinessCalendarHelper, type: :unit do

  let(:business_calendar_helper) do
    Class.new do
      include BusinessCalendarHelper
    end.new
  end

  describe '#normalize_end_time_of_day' do
    let(:working_hours) do
      {
        '1' => { 'beginning_of_workday' => '9:00 am', 'end_of_workday' => '5:00 pm' },
        '2' => { 'beginning_of_workday' => '9:00 am', 'end_of_workday' => '12:00 am' },
        '3' => { 'beginning_of_workday' => '9:00 am', 'end_of_workday' => '0:00 am' }
      }
    end

    it 'returns symbolized keys for a normal day' do
      result = business_calendar_helper.normalize_end_time_of_day(working_hours, 1)
      expect(result).to eq(beginning_of_workday: '9:00 am', end_of_workday: '5:00 pm')
    end

    it 'normalizes "12:00 am" to "11:59:59 pm"' do
      result = business_calendar_helper.normalize_end_time_of_day(working_hours, 2)
      expect(result[:end_of_workday]).to eq('11:59:59 pm')
    end

    it 'normalizes "0:00 am" to "11:59:59 pm"' do
      result = business_calendar_helper.normalize_end_time_of_day(working_hours, 3)
      expect(result[:end_of_workday]).to eq('11:59:59 pm')
    end
  end

  describe '#start_time_of_day?' do
    it 'returns true for "12:00 am"' do
      expect(business_calendar_helper.send(:start_time_of_day?, '12:00 am')).to be true
    end

    it 'returns true for "0:00 am"' do
      expect(business_calendar_helper.send(:start_time_of_day?, '0:00 am')).to be true
    end

    it 'returns false for other times' do
      expect(business_calendar_helper.send(:start_time_of_day?, '5:00 pm')).to be false
    end
  end
end
