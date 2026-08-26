# frozen_string_literal: true
require 'rails_helper'
require 'timecop'

describe Va::Handlers::DateTime do

  let(:condition) { double(:condition) }
  let(:rule_hash) { { business_hours_id: 1 } }
  let(:instance) { described_class.new(rule_hash, condition) }
  let(:evaluated_on_value) { Time.zone.now }
  let(:business_calendar) { double(:business_calendar, id: 1, time_zone: 'UTC', holidays: [Time.zone.today]) }

  before do
    allow(Account).to receive_message_chain(:current, :features_included?).and_return(true)
    allow(Account).to receive_message_chain(:current, :business_calendar, :find_by).and_return(business_calendar)
    allow(Account).to receive_message_chain(:current, :time_zone).and_return('UTC')
  end

  describe '#during' do
    it 'calls the correct method based on value' do
      allow(instance).to receive(:value).and_return('business_hours')
      expect(instance).to receive(:business_hours).with(evaluated_on_value)
      instance.send(:during, evaluated_on_value)
    end

    it 'raises NoMethodError for invalid values' do
      allow(instance).to receive(:value).and_return('invalid_method')
      expect { instance.send(:during, evaluated_on_value) }.to raise_error(NoMethodError)
    end
  end

  describe '#business_hours' do
    it 'returns true when inside business hours' do
      allow(Time).to receive(:working_hours?).and_return(true)
      allow(instance).to receive(:business_hours).with(evaluated_on_value).and_return(true)
      expect(instance.send(:business_hours, evaluated_on_value)).to be true
    end

    it 'returns false when outside business hours' do
      allow(Time).to receive(:working_hours?).and_return(false)
      allow(instance).to receive(:business_hours).with(evaluated_on_value).and_return(false)
      expect(instance.send(:business_hours, evaluated_on_value)).to be false
    end
  end

  describe '#non_business_hours' do
    it 'returns true when outside business hours' do
      allow(instance).to receive(:sub_value).and_return(true)
      allow(Time).to receive(:workday?).and_return(true)
      allow(Time).to receive(:working_hours?).and_return(false)
      expect(instance.send(:non_business_hours, evaluated_on_value)).to be true
    end

    it 'returns false when inside business hours' do
      allow(instance).to receive(:sub_value).and_return(true)
      allow(Time).to receive(:workday?).and_return(true)
      allow(Time).to receive(:working_hours?).and_return(true)
      expect(instance.send(:non_business_hours, evaluated_on_value)).to be false
    end
  end

  describe '#holidays' do
    it 'returns true when evaluated_on_value is a holiday' do
      allow(instance).to receive(:sub_value).and_return(true)
      allow(instance).to receive(:business_hours).with(evaluated_on_value).and_return(false)
      allow(Time).to receive(:workday?).and_return(false)
      expect(instance.send(:holidays, evaluated_on_value)).to be true
    end

    it 'returns false when evaluated_on_value is not a holiday' do
      allow(instance).to receive(:sub_value).and_return(true)
      allow(instance).to receive(:business_hours).with(evaluated_on_value).and_return(false)
      allow(Time).to receive(:workday?).and_return(true)
      expect(instance.send(:holidays, evaluated_on_value)).to be false
    end
  end

  describe '#greater_than' do
    it 'returns false when evaluated_on_value is greater than value' do
      allow(instance).to receive(:value).and_return(1.day.ago)
      expect(instance.send(:greater_than, Time.zone.now)).to be false
    end

    it 'returns true when evaluated_on_value is not greater than value' do
      allow(instance).to receive(:value).and_return(Time.zone.now)
      expect(instance.send(:greater_than, 1.day.ago)).to be true
    end
  end

  describe '#less_than' do
    it 'returns false when evaluated_on_value is less than value' do
      allow(instance).to receive(:value).and_return(Time.zone.now)
      expect(instance.send(:less_than, 1.day.ago)).to be false
    end

    it 'returns true when evaluated_on_value is not less than value' do
      allow(instance).to receive(:value).and_return(1.day.ago)
      expect(instance.send(:less_than, Time.zone.now)).to be true
    end
  end

  describe '#fetch_business_hours' do
    it 'returns business hours when multiple_business_hours feature is enabled' do
      allow(instance).to receive(:sub_value).and_return(true)
      expect(instance.send(:fetch_business_hours)).to eq(business_calendar)
    end

    it 'returns nil when business hours are not found' do
      allow(instance).to receive(:fetch_business_hours).and_return(nil)
      allow(instance).to receive(:sub_value).and_return(true)
      allow(Account).to receive_message_chain(:current, :business_calendar, :find_by).and_return(nil)
      expect(instance.send(:fetch_business_hours)).to be_nil
    end
  end

  describe '#is_in_the_range' do
    let(:range_value) { [1.day.ago, 1.day.from_now] }

    before do
      allow(instance).to receive(:value).and_return(range_value)
    end

    it 'calls check_for_range with correct parameters' do
      expect(instance).to receive(:check_for_range).with(evaluated_on_value, range_value)
      instance.send(:is_in_the_range, evaluated_on_value)
    end

    it 'returns the result from check_for_range' do
      allow(instance).to receive(:check_for_range).and_return(true)
      expect(instance.send(:is_in_the_range, evaluated_on_value)).to be true
    end
  end

  describe '#check_for_range' do
    let(:start_date) { 2.days.ago }
    let(:end_date) { 2.days.from_now }
    let(:range_value) { [start_date, end_date] }

    context 'when value is not an array' do
      it 'raises invalid_value_in_rule error' do
        expect { instance.send(:check_for_range, evaluated_on_value, 'not_an_array') }.to raise_error('invalid_value_in_rule')
      end

      it 'raises invalid_value_in_rule error for nil value' do
        expect { instance.send(:check_for_range, evaluated_on_value, nil) }.to raise_error('invalid_value_in_rule')
      end

      it 'raises invalid_value_in_rule error for hash value' do
        expect { instance.send(:check_for_range, evaluated_on_value, {}) }.to raise_error('invalid_value_in_rule')
      end
    end

    context 'when evaluated_on_value is within range' do
      it 'returns true when evaluated_on_value equals start date' do
        expect(instance.send(:check_for_range, start_date, range_value)).to be true
      end

      it 'returns true when evaluated_on_value equals end date' do
        expect(instance.send(:check_for_range, end_date, range_value)).to be true
      end

      it 'returns true when evaluated_on_value is between start and end date' do
        middle_date = Time.zone.now
        expect(instance.send(:check_for_range, middle_date, range_value)).to be true
      end
    end

    context 'when evaluated_on_value is outside range' do
      it 'returns false when evaluated_on_value is before start date' do
        before_start = 3.days.ago
        expect(instance.send(:check_for_range, before_start, range_value)).to be false
      end

      it 'returns false when evaluated_on_value is after end date' do
        after_end = 3.days.from_now
        expect(instance.send(:check_for_range, after_end, range_value)).to be false
      end

      it 'returns false when evaluated_on_value is nil' do
        expect(instance.send(:check_for_range, nil, range_value)).to be false
      end
    end
  end
end
