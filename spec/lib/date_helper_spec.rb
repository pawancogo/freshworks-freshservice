# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DateHelper do
  describe '.parse' do
    context 'with a valid date' do
      it 'returns the date in iso8601 format' do
        date = '2021-10-14 10:20:30'
        expect(DateHelper.parse(date)).to eq(DateTime.parse(date).iso8601)
      end
    end

    context 'with an invalid date' do
      it 'returns nil' do
        date = 'invalid-date'
        expect(DateHelper.parse(date)).to be_nil
      end
    end

    context 'with epoch milliseconds' do
      it 'parses epoch milliseconds correctly' do
        epoch_millis = '1606393251878'
        expected_date = Time.at(epoch_millis.to_f / 1000).getlocal.iso8601
        expect(DateHelper.parse(epoch_millis)).to eq(expected_date)
      end
    end

    context 'with epoch seconds' do
      it 'parses epoch seconds correctly' do
        epoch_seconds = '1606393251'
        expected_date = Time.at(epoch_seconds.to_f).getlocal.iso8601
        expect(DateHelper.parse(epoch_seconds)).to eq(expected_date)
      end
    end

    context 'with an invalid mysql date' do
      it 'returns nil' do
        invalid_mysql_date = '640441301-02-05 03:14:19'
        expect(DateHelper.parse(invalid_mysql_date)).to be_nil
      end
    end
  end

  describe '.iso8601?' do
    it 'returns true for a valid ISO8601 date' do
      expect(DateHelper.iso8601?('2021-10-14T10:20:30Z')).to be true
    end

    it 'returns false for an invalid ISO8601 date' do
      expect(DateHelper.iso8601?('2021-10-32')).to be false
    end

    it 'returns false for nil input' do
      expect(DateHelper.iso8601?(nil)).to be false
    end

    it 'returns false for random string input' do
      expect(DateHelper.iso8601?('random')).to be false
    end
  end

  describe '.convert_to_milliseconds' do
    it 'converts seconds to milliseconds correctly' do
      time_in_seconds = 1606393251.87860
      expect(DateHelper.convert_to_milliseconds(time_in_seconds)).to eq(1_606_393_251_878)
    end

    it 'returns the input value for non-numeric input' do
      time_in_seconds = 'string'
      expect(DateHelper.convert_to_milliseconds(time_in_seconds)).to eq(time_in_seconds)
    end
  end

  describe '.format_time' do
    let(:datetime) { DateTime.parse('2021-10-14 10:20:30') }

    context 'with a timezone' do
      it 'formats the time in the specified timezone' do
        formatted_time = DateHelper.format_time(datetime: datetime, timezone: 'America/New_York')
        expect(formatted_time.zone).to eq('EDT') # Eastern Daylight Time
      end
    end

    context 'with a custom format' do
      it 'formats the datetime according to the provided format' do
        formatted_time = DateHelper.format_time(datetime: datetime, format: '%Y-%m-%d %H:%M:%S')
        expect(formatted_time).to eq('2021-10-14 10:20:30')
      end
    end

    context 'with no format provided' do
      it 'returns the datetime in the specified timezone without formatting' do
        formatted_time = DateHelper.format_time(datetime: datetime, timezone: 'UTC')
        expect(formatted_time).to eq(datetime.in_time_zone('UTC'))
      end
    end
  end
end
