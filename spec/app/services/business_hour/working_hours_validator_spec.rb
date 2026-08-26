# frozen_string_literal: true
require 'rails_helper'
RSpec.describe BusinessHour::WorkingHoursValidator do

  let(:business_calendar) { FactoryBot.build_stubbed(:business_calendars, account: @account) }
  subject(:validator) { described_class.new(business_calendar_id: business_calendar.id, account: @account) }

  before do
    allow(@account).to receive_message_chain(:business_calendar, :find_by).with(id: business_calendar.id).and_return(business_calendar)
    allow(Time).to receive(:zone).and_return(ActiveSupport::TimeZone['Asia/Kolkata'])
  end

  describe '#initialize' do
    it 'initializes with all arguments provided' do
      expect(validator.account).to eq(@account)
      expect(validator.business_calendar).to eq(business_calendar)
    end

    it 'does not raise error when calendar is present' do
      expect { validator }.not_to raise_error
    end

    it 'raises ActiveRecord::RecordNotFound when calendar is not found' do
      allow(@account).to receive_message_chain(:business_calendar, :find_by).with(id: business_calendar.id).and_return(nil)
      expect { validator }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe '#valid?' do
    before do
      allow(Time.zone).to receive(:now).and_return(Time.zone.parse('2015-01-26 10:00:00'))
    end

    it 'returns false when today is a holiday' do
      expect(validator.valid?).to eq false
    end

    it 'returns false when today is not present in weekday' do
      allow(validator).to receive(:current_wday).and_return([7])
      expect(validator.valid?).to eq false
    end

    it 'returns false when today is a weekday, not a holiday and outside working hours' do
      allow(Time.zone).to receive(:now).and_return(Time.zone.parse('2025-01-20 05:00:00'))
      expect(validator.valid?).to eq false
    end

    it 'returns true when today is a weekday, not a holiday and within working hours' do
      allow(Time.zone).to receive(:now).and_return(Time.zone.parse('2025-01-20 11:00:00'))
      expect(validator.valid?).to eq true
    end

    it 'returns true when today is a weekday, not a holiday and fullweek' do
      allow(Time.zone).to receive(:now).and_return(Time.zone.parse('2025-01-20 11:00:00'))
      allow(business_calendar).to receive(:fullweek).and_return(true)
      expect(validator.valid?).to eq true
    end
  end

  describe '#time_zone?' do
    it 'returns account time zone when calendar timezone is not present' do
      allow(business_calendar).to receive(:time_zone).and_return(nil)
      expect(validator.send(:time_zone)).to be(@account.time_zone)
    end

    it 'returns calendar time zone when calendar has time_zone' do
      expect(validator.send(:time_zone)).to be(business_calendar.time_zone)
    end
  end

  describe '#holiday_today?' do
    before do
      allow(validator).to receive(:now).and_return(Time.zone.parse('2025-01-01 10:00:00'))
    end

    it 'returns true when holiday is padded and matches' do
      allow(validator).to receive(:holidays).and_return(['Jan 01'])
      expect(validator.send(:holiday_today?)).to be true
    end

    it 'returns true when holiday is not padded and matches' do
      allow(validator).to receive(:holidays).and_return(['Jan 1'])
      expect(validator.send(:holiday_today?)).to be true
    end

    it 'returns false when no holiday matches' do
      allow(validator).to receive(:holidays).and_return(['Jan 2'])
      expect(validator.send(:holiday_today?)).to be false
    end

    it 'returns false when holiday list is empty' do
      allow(validator).to receive(:holidays).and_return([])
      expect(validator.send(:holiday_today?)).to be false
    end

    it 'returns true when holidays are in both padded and unpadded forms' do
      allow(validator).to receive(:now).and_return(Time.zone.parse('2025-01-01'))
      allow(validator).to receive(:holidays).and_return(['Jan 1', 'Jul 01'])
      expect(validator.send(:holiday_today?)).to be true
    end

    it 'returns false for non-leap year Feb 29' do
      allow(validator).to receive(:now).and_return(Time.zone.parse('2025-02-28 10:00:00'))
      allow(validator).to receive(:holidays).and_return(['Feb 29'])
      expect(validator.send(:holiday_today?)).to be false
    end

    it 'returns true for leap year Feb 29' do
      allow(validator).to receive(:now).and_return(Time.zone.parse('2024-02-29 10:00:00'))
      allow(validator).to receive(:holidays).and_return(['Feb 29'])
      expect(validator.send(:holiday_today?)).to be true
    end
  end

  describe '#curr_time_within_working_hours?' do
    before do
      allow(validator).to receive(:current_wday).and_return(1)
      allow(business_calendar).to receive(:beginning_of_workday).with(1).and_return('09:00')
      allow(business_calendar).to receive(:end_of_workday).with(1).and_return('17:00')
    end

    it 'returns true when time is within working hours' do
      allow(Time.zone).to receive(:now).and_return(Time.zone.parse('2025-01-01 10:00:00'))
      expect(validator.send(:curr_time_within_working_hours?)).to be true
    end

    it 'returns true when time is exactly at start of workday' do
      allow(Time.zone).to receive(:now).and_return(Time.zone.parse('2025-01-01 09:00:00'))
      expect(validator.send(:curr_time_within_working_hours?)).to be true
    end

    it 'returns true when time is exactly at end of workday' do
      allow(Time.zone).to receive(:now).and_return(Time.zone.parse('2025-01-01 17:00:00'))
      expect(validator.send(:curr_time_within_working_hours?)).to be true
    end

    it 'returns false when time is before start of workday' do
      allow(Time.zone).to receive(:now).and_return(Time.zone.parse('2025-01-01 08:59:00'))
      expect(validator.send(:curr_time_within_working_hours?)).to be false
    end

    it 'returns false when time is after end of workday' do
      allow(Time.zone).to receive(:now).and_return(Time.zone.parse('2025-01-01 17:01:00'))
      expect(validator.send(:curr_time_within_working_hours?)).to be false
    end
  end
end
