# frozen_string_literal: true

require "#{ROOT}/lib/agent_availability/time_score_updater_on_dst"

# Support present? in unit run without ActiveSupport (used in process_calendar stub)
Array.class_eval { def present?; !empty?; end } unless [].respond_to?(:present?)

RSpec.describe AgentAvailability::TimeScoreUpdaterOnDst, type: :unit do
  let(:timezones) { ['America/Chicago', 'America/New_York'] }
  let(:tzs_string) { timezones.join(',') }
  let(:account) { instance_double('Account', business_calendar: calendar_relation) }
  let(:calendar_relation) { instance_double('ActiveRecord::Relation') }
  let(:calendar) do
    instance_double('BusinessCalendar',
      fullweek: true,
      holiday_data: [['Jan 26', 'Republic Day'], ['Aug 15', 'Independence Day']],
      weekdays: nil)
  end
  let(:updater_instance) { instance_double(BusinessHour::TimeScore::Updater, call: true) }

  before do
    stub_const('Sharding', Class.new)
    allow(Sharding).to receive(:run_on_all_replicas).and_yield
    stub_const('AccountIterator', Class.new)
    allow(AccountIterator).to receive(:each).with(joins: :subscription).and_yield(account)
    allow(calendar_relation).to receive(:joins).with(:work_schedules).and_return(calendar_relation)
    allow(calendar_relation).to receive(:where).with(time_zone: timezones).and_return(calendar_relation)
    allow(calendar_relation).to receive(:find_each).with(batch_size: 500).and_yield(calendar)
    stub_const('BusinessHour', Module.new) unless defined?(BusinessHour)
    stub_const('BusinessHour::CalendarTimescoreHelper', Class.new)
    allow(BusinessHour::CalendarTimescoreHelper).to receive(:process_calendar) do |cal, &block|
      days = cal.fullweek ? cal.holiday_data.map(&:first) : cal.weekdays
      day_type = cal.fullweek ? :holiday : :workday
      block.call(cal, days, day_type) if days.present?
    end
    stub_const('BusinessHour::TimeScore::Updater', Class.new)
    allow(BusinessHour::TimeScore::Updater).to receive(:new).and_return(updater_instance)
    stub_const('TaggedLogWriter', Class.new)
    allow(TaggedLogWriter).to receive(:info)
  end

  describe '.call' do
    it 'runs on all replicas, iterates accounts, and processes calendars in given timezones' do
      described_class.call(tzs_string)

      expect(Sharding).to have_received(:run_on_all_replicas)
      expect(AccountIterator).to have_received(:each).with(joins: :subscription)
      expect(calendar_relation).to have_received(:where).with(time_zone: timezones)
      expect(BusinessHour::CalendarTimescoreHelper).to have_received(:process_calendar).with(calendar)
    end

    it 'updates timescore for day_type and dst_ day_type for each calendar' do
      described_class.call(tzs_string)

      expect(BusinessHour::TimeScore::Updater).to have_received(:new).with(
        business_calendar: calendar,
        days: ['Jan 26', 'Aug 15'],
        day_type: :holiday,
        action: :update
      )
      expect(BusinessHour::TimeScore::Updater).to have_received(:new).with(
        business_calendar: calendar,
        days: ['Jan 26', 'Aug 15'],
        day_type: 'dst_holiday',
        action: :update
      )
      expect(updater_instance).to have_received(:call).twice
    end

    it 'logs completion via TaggedLogWriter with timezones and tag' do
      described_class.call(tzs_string)

      expect(TaggedLogWriter).to have_received(:info).with(
        msg: "DST timescore update completed for timezones=#{timezones.join(',')}",
        tag: "AgentAvailability::TimeScoreUpdaterOnDst"
      )
    end

    context 'when calendar has blank days' do
      let(:calendar) do
        instance_double('BusinessCalendar',
          fullweek: true,
          holiday_data: [],
          weekdays: nil)
      end

      it 'does not call Updater for that calendar' do
        described_class.call(tzs_string)

        expect(BusinessHour::TimeScore::Updater).not_to have_received(:new)
        expect(updater_instance).not_to have_received(:call)
      end
    end

    context 'when calendar returns workday type' do
      let(:workdays) { [1, 2, 3, 4, 5] }
      let(:calendar) do
        instance_double('BusinessCalendar',
          fullweek: false,
          holiday_data: [],
          weekdays: workdays)
      end

      it 'calls Updater with workday days and both day_type and dst_workday' do
        described_class.call(tzs_string)

        expect(BusinessHour::TimeScore::Updater).to have_received(:new).with(
          business_calendar: calendar,
          days: [1, 2, 3, 4, 5],
          day_type: :workday,
          action: :update
        )
        expect(BusinessHour::TimeScore::Updater).to have_received(:new).with(
          business_calendar: calendar,
          days: [1, 2, 3, 4, 5],
          day_type: 'dst_workday',
          action: :update
        )
        expect(updater_instance).to have_received(:call).twice
      end
    end
  end

  describe '.normalize_timezones' do
    it 'splits comma-separated string and strips each part' do
      result = described_class.send(:normalize_timezones, ' America/Chicago , America/New_York ')
      expect(result).to eq(['America/Chicago', 'America/New_York'])
    end

    it 'returns empty array for nil (to_s => empty string)' do
      result = described_class.send(:normalize_timezones, nil)
      expect(result).to eq([])
    end

    it 'returns single element for string without comma' do
      result = described_class.send(:normalize_timezones, 'America/Chicago')
      expect(result).to eq(['America/Chicago'])
    end
  end
end
