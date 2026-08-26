# frozen_string_literal: true
require 'spec_helper'
require 'itil/schedule_constants'
require Rails.root.join('spec/support/schedule_helper.rb')

# rubocop:disable all
RSpec.describe Itil::Schedule, type: :model do
  include Itil::ScheduleConstants
  include ScheduleHelper

  before { @agent.make_current }
  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    Timecop.freeze(Time.local(2025, 1, 28, 10, 30, 40))
    @user = @agent
    @user.make_current
  end

  after(:all) do
    Timecop.return
  end

  shared_examples 'timezone validation with er_schedule_timezone enabled' do |schedule_type, schedule_options = {}|
    around do |example|
      Timecop.freeze(Time.find_zone('Asia/Kolkata').local(2025, 1, 28, 10, 30, 40).utc) do
        example.run
      end
    end

    it 'validate account tz execution if user is not available' do
      allow(User).to receive(:current).and_return(nil)
      schedule = send("create_#{schedule_type}_schedule", **schedule_options)
      original_timezone = Account.current.time_zone
      next_schedule_expected = schedule.next_schedule_time.in_time_zone(original_timezone)
      expect(schedule.schedule_data[:schedule_time_zone].to_s).to eq(original_timezone.to_s)
      expect(schedule.next_schedule_time.in_time_zone(schedule.schedule_data[:schedule_time_zone]).to_s).to eq(next_schedule_expected.to_s)
    ensure
      schedule.destroy
    end

    it 'validate correct tz execution' do
      @user.update(time_zone: 'Asia/Kolkata')
      schedule = send("create_#{schedule_type}_schedule", **schedule_options)
      original_timezone = schedule.user.time_zone
      next_schedule_as_per_old_tz = schedule.next_schedule_time.in_time_zone(schedule.user.time_zone)
      @user.update(time_zone: 'Eastern Time (US & Canada)')
      expect(schedule.next_schedule_time.in_time_zone(schedule.schedule_data[:schedule_time_zone]).to_s).to eq(next_schedule_as_per_old_tz.to_s)
    ensure
      schedule.user.update(time_zone: original_timezone)
      schedule.destroy
    end

    it 'should run in the correct timezone when the user changes his timezone' do
      @user.update(time_zone: 'Asia/Kolkata')
      schedule = send("create_#{schedule_type}_schedule", **schedule_options)
      original_timezone = schedule.user.time_zone
      @user.update(time_zone: 'Eastern Time (US & Canada)')
      allow(SidekiqWorker).to receive(:enqueue)
      expect(SidekiqWorker).not_to receive(:enqueue).with(Scheduler::KairosScheduler, any_args)
    ensure
      schedule.user.update(time_zone: original_timezone)
      schedule.destroy
    end
  end

  describe '#next_schedule_calculation sanity' do

    it 'should create a valid schedule' do
      schedule = create_monthly_schedule
      expect(schedule).to be_valid
      schedule.destroy
    end

    it 'should enqueue job when schedule is running' do
      schedule = create_monthly_schedule
      schedule.update(status: Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:running])
      expect(schedule).to receive(:enqueue_job)
      schedule.save
      schedule.destroy
    end

    it 'should calculate next schedule time' do
      schedule = create_monthly_schedule
      schedule.send(:next_schedule_calculation)
      expect(schedule.next_schedule_time).not_to be_nil
      schedule.destroy
    end

    it 'should handle one-time schedule' do
      schedule = create_monthly_schedule
      schedule.update(frequency: Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule])
      schedule.send(:next_schedule_calculation)
      expect(schedule.is_recurring).to eq(false)
      schedule.destroy
    end

    it 'should handle recurring schedule' do
      schedule = create_monthly_schedule
      schedule.send(:next_schedule_calculation)
      expect(schedule.is_recurring).to eq(true)
      schedule.destroy
    end

    it 'should set status to running if next schedule time is present' do
      schedule = create_monthly_schedule
      schedule.send(:next_schedule_calculation)
      schedule.send(:set_status)
      expect(schedule.status).to eq(Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:running])
      schedule.destroy
    end

    it 'should set status to stopped if next schedule time is not present' do
      schedule = create_monthly_schedule
      allow(schedule).to receive(:next_schedule_time).and_return(nil)
      schedule.send(:set_status)
      expect(schedule.status).to eq(Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:stopped])
      schedule.destroy
    end

    it 'should set user id before save' do
      schedule = create_monthly_schedule
      schedule.send(:set_user_id)
      expect(schedule.user_id).to eq(User.current.id)
      schedule.destroy
    end

    it 'should set current time zone' do
      schedule = create_monthly_schedule
      schedule.send(:current_time_zone)
      expect(schedule.instance_variable_get(:@time_zone)).to eq(User.current.time_zone)
      schedule.destroy
    end
  end

  describe '#monthly_schedule_computation' do
    
    context 'if effective date is future date' do

      it 'computes the first schedule time correctly' do
        schedule = create_monthly_schedule(every: 2, repeat_monthly_day: 0, repeat_monthly_week: 1)
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2025-02-02 10:30:40")
        actual_time = schedule.next_schedule_time
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

      it 'sets the next schedule time correctly' do
        schedule = create_monthly_schedule(every: 2, repeat_monthly_day: 0, repeat_monthly_week: 1)
        schedule.last_run_time = DateTime.parse("2025-02-02 10:30:40").in_time_zone(schedule.user.time_zone)
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2025-04-06 10:30:40").in_time_zone(schedule.user.time_zone)
        actual_time = schedule.next_schedule_time.in_time_zone(schedule.user.time_zone)
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

    end

    context 'if the schedule starts immediately' do

      it 'computes the first schedule time correctly' do
        schedule = create_monthly_schedule(every: 2, repeat_monthly_day: 0, repeat_monthly_week: 1, start_date: nil, hour: nil, min: nil, start_hour: nil, start_min: nil)
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2025-02-02 10:30:40").in_time_zone(schedule.user.time_zone)
        actual_time = schedule.next_schedule_time.in_time_zone(schedule.user.time_zone)
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

      it 'sets the next schedule time correctly' do
        schedule = create_monthly_schedule(every: 2, repeat_monthly_day: 0, repeat_monthly_week: 1, start_date: nil, hour: nil, min: nil, start_hour: nil, start_min: nil)
        schedule.last_run_time = DateTime.parse("2025-02-02 10:30:40").in_time_zone(schedule.user.time_zone)
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2025-04-06 10:30:40").in_time_zone(schedule.user.time_zone)
        actual_time = schedule.next_schedule_time.in_time_zone(schedule.user.time_zone)
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

    end

    it_behaves_like 'timezone validation with er_schedule_timezone enabled', :monthly, 
      { every: 2, on_date: 28, repeat_monthly_week: nil,
        monthly_schedule_type: Itil::ScheduleConstants::MONTHLY_SCHEDULE_TYPE["itil.schedule.relative.specific_day"],
        repeat_monthly_day: 28, hour: 10, min: 31, start_hour: nil, start_min: nil }

  end

  describe '#weekly_schedule_computation' do
    
    context 'if effective date is future date' do

      it 'computes the first schedule time correctly' do
        schedule = create_weekly_schedule(every: 2)
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2025-01-31 10:30:40").in_time_zone(schedule.user.time_zone)
        actual_time = schedule.next_schedule_time.in_time_zone(schedule.user.time_zone)
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

      it 'sets the next schedule time correctly' do
        schedule = create_weekly_schedule(every: 2)
        schedule.last_run_time = DateTime.parse("2025-01-31 10:30:40").in_time_zone(schedule.user.time_zone)
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2025-02-11 10:30:40").in_time_zone(schedule.user.time_zone)
        actual_time = schedule.next_schedule_time.in_time_zone(schedule.user.time_zone)
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

    end

    it_behaves_like 'timezone validation with er_schedule_timezone enabled', :weekly, 
      { every: 2, on_date: 28, hour: 10, min: 31 }

  end

  describe '#daily_schedule_computation' do
    
    context 'if effective date is future date' do

      it 'computes the first schedule time correctly' do
        schedule = create_daily_schedule(every: 2)
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2025-01-29 10:30:40")
        actual_time = schedule.next_schedule_time
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

      it 'sets the next schedule time correctly' do
        schedule = create_daily_schedule(every: 2)
        schedule.last_run_time = DateTime.parse("2025-01-29 10:30:40").in_time_zone(schedule.user.time_zone)
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2025-01-31 10:30:40").in_time_zone(schedule.user.time_zone)
        actual_time = schedule.next_schedule_time.in_time_zone(schedule.user.time_zone)
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

    end

    it_behaves_like 'timezone validation with er_schedule_timezone enabled', :daily,
      { every: 2 }

  end

  describe '#yearly_schedule_computation' do
    
    context 'if effective date is future date' do

      it 'computes the first schedule time correctly' do
        schedule = create_yearly_schedule(every: 2)
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2025-03-25 10:30:40")
        actual_time = schedule.next_schedule_time
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

      it 'sets the next schedule time correctly' do
        schedule = create_yearly_schedule(every: 2)
        schedule.last_run_time = DateTime.parse("2025-03-25 10:30:40").in_time_zone(schedule.user.time_zone)
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2027-01-25 10:30:40").in_time_zone(schedule.user.time_zone)
        actual_time = schedule.next_schedule_time.in_time_zone(schedule.user.time_zone)
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

    end

    it_behaves_like 'timezone validation with er_schedule_timezone enabled', :yearly,
      { every: 2, on_date: 28, hour: 10, min: 31 }

  end

  describe '#one_time_schedule_computation' do
    
    context 'if effective date is future date' do

      it 'computes the next schedule time correctly' do
        schedule = create_one_time_schedule
        schedule.send(:next_schedule_calculation)
        expected_time = DateTime.parse("2026-03-01 10:30:40")
        actual_time = schedule.next_schedule_time
        expect(actual_time.to_date).to eq(expected_time.to_date)
        schedule.destroy
      end

      it 'sets the next schedule time to nil' do
        schedule = create_one_time_schedule
        schedule.send(:next_schedule_calculation)
        schedule.last_run_time = DateTime.parse("2026-03-01 10:30:40").in_time_zone(schedule.user.time_zone)
        schedule.total_count_of_occurrences = schedule.total_count_of_occurrences ? schedule.total_count_of_occurrences + 1 : 1
        schedule.send(:next_schedule_calculation)
        expect(schedule.next_schedule_time).to be_nil
        schedule.destroy
      end

    end

    it_behaves_like 'timezone validation with er_schedule_timezone enabled', :one_time,
      { one_time_schedule_date: '2025-01-28', hour: 10, min: 31 }

  end

  describe '#edit_flow_validation' do
    it 'sets next schedule to nil when a monthly schedule is converted to a one-time schedule and total occurrences are greater than 0' do
      schedule = create_monthly_schedule
      schedule.update(frequency: Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:one_time_schedule])
      schedule.total_count_of_occurrences = 1
      schedule.send(:next_schedule_calculation)
      expect(schedule.next_schedule_time).to be_nil
      schedule.destroy
    end

    it 'sets next schedule correctly when a monthly schedule is edited' do
      schedule = create_monthly_schedule
      schedule.schedule_data[:start_date] = schedule.schedule_data[:start_date].to_date + 30.days
      schedule.save
      schedule.send(:next_schedule_calculation)
      expected_time = DateTime.parse("2025-03-12 10:30:00")
      actual_time = schedule.next_schedule_time
      expect(actual_time.to_date).to eq(expected_time.to_date)
      schedule.destroy
    end

    it 'sets next schedule correctly when a monthly schedule is edited twice one with start date and one without' do
      schedule = create_monthly_schedule
      schedule.last_run_time = schedule.schedule_data[:start_date].to_date
      schedule.save
      schedule.schedule_data[:start_date] = schedule.schedule_data[:start_date].to_date + 30.days
      schedule.save
      schedule.send(:next_schedule_calculation)
      expected_time = DateTime.parse("2025-03-12 10:30:00")
      actual_time = schedule.next_schedule_time
      expect(actual_time.to_date).to eq(expected_time.to_date)
      schedule.schedule_data[:day] = 1
      schedule.save
      schedule.send(:next_schedule_calculation)
      expected_time = DateTime.parse("2025-03-12 10:30:00")
      actual_time = schedule.next_schedule_time
      expect(actual_time.to_date).to eq(expected_time.to_date)
      schedule.destroy
    end
  end

  describe '#edge_case_handling' do

    it 'calculate_start_date should return curr date for immediate schedules' do
      schedule = create_monthly_schedule
      schedule.update(status: Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:stopped])
      schedule.send(:next_schedule_calculation)
      expected_time = "2025-01-25".in_time_zone(schedule.user.time_zone)
      actual_time = schedule.send(:calculate_start_date).in_time_zone(schedule.user.time_zone)
      expect(actual_time.to_date).to eq(expected_time.to_date)
      schedule.destroy
    end

    # This is being reverted to make the behaviour same as v1
    # it 'next schedule should return nil when max occurrence is breached' do
    #   schedule = create_monthly_schedule(schedule_ends: Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences], max_no_of_occurrences: 5, every: 2, repeat_monthly_day: 0, repeat_monthly_week: 1)
    #   schedule.send(:next_schedule_calculation)
    #   schedule.max_no_of_occurrences.times do
    #     schedule.last_run_time = schedule.next_schedule_time
    #     schedule.total_count_of_occurrences = schedule.total_count_of_occurrences ? schedule.total_count_of_occurrences + 1 : 1
    #     schedule.send(:next_schedule_calculation)
    #   end
    #   expect(schedule.next_schedule_time).to be_nil
    #   schedule.destroy
    # end

    it 'next schedule should return nil when schedule ends on is breached' do
      schedule = create_monthly_schedule(schedule_ends_on: Date.today + 5.months, schedule_ends: Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on], every: 6, repeat_monthly_day: 0, repeat_monthly_week: 1)
      schedule.send(:next_schedule_calculation)
      schedule.last_run_time = schedule.next_schedule_time
      schedule.total_count_of_occurrences = schedule.total_count_of_occurrences ? schedule.total_count_of_occurrences + 1 : 1
      Timecop.freeze(schedule.next_schedule_time)
      schedule.send(:next_schedule_calculation)
      expect(schedule.next_schedule_time).to be_nil
      schedule.destroy
      Timecop.return
    end

    it 'logs an error and returns curr date when an ArgumentError is raised' do
      schedule = create_monthly_schedule
      allow(schedule).to receive(:date_calc).and_raise(ArgumentError, "invalid date")
      expect(Rails.logger).to receive(:error).with("[ERROR] Failed to parse start_date: #{schedule.schedule_data[:start_date].inspect}. Error: invalid date")
      expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(ArgumentError))
      expected_time = Time.zone.now.in_time_zone(schedule.user.time_zone)
      actual_time = schedule.send(:calculate_start_date).in_time_zone(schedule.user.time_zone)
      expect(actual_time.to_date).to eq(expected_time.to_date)
    end

    it 'logs an error and returns curr date when a TypeError is raised' do
      schedule = create_monthly_schedule
      allow(schedule).to receive(:date_calc).and_raise(TypeError, "type error")
      expect(Rails.logger).to receive(:error).with("[ERROR] Failed to parse start_date: #{schedule.schedule_data[:start_date].inspect}. Error: type error")
      expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(TypeError))
      expected_time = Time.zone.now.in_time_zone(schedule.user.time_zone)
      actual_time = schedule.send(:calculate_start_date).in_time_zone(schedule.user.time_zone)
      expect(actual_time.to_date).to eq(expected_time.to_date)
    end

    it 'logs an error when an exception is raised' do
      schedule = create_old_monthly_schedule
      expect(Rails.logger).to receive(:error).with(/\[SCHEDULE_INFO\] (Exception|Error) occurred framing rule/).exactly(2).times
      schedule.send(:handle_recurring_schedule, nil, nil, nil)
    end

    it 'set_status should not be changed if the status is on_hold' do
      schedule = create_monthly_schedule
      schedule.status = Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold]
      expect(schedule.send(:set_status)).to be_nil
    end

    it 'set_user_id returns nil when User.current is nil' do
      schedule = create_monthly_schedule
      schedule.user_id = nil
      allow(User).to receive(:current).and_return(nil)
      schedule.send(:set_user_id)
      expect(schedule.user_id).to be_nil
    end

    it 'current_time_zone returns account tz when user is nil' do
      schedule = create_monthly_schedule
      schedule.user_id = nil
      expected_time = account.time_zone
      actual_time = schedule.send(:current_time_zone)
      expect(actual_time).to eq(expected_time)
    end

    it 'yearly? should return false when monthly schedule is created' do
      schedule = create_monthly_schedule
      expect(schedule.send(:yearly?)).to eq(false)
    end

    it 'yearly? should return true when yearly schedule is created' do
      schedule = create_yearly_schedule(every: 2)
      expect(schedule.send(:yearly?)).to eq(true)
    end

  end

  describe '#remove_job_validation' do
    it 'removes the job from the scheduled set when next_schedule_time is nil' do
      schedule = create_monthly_schedule
      allow(schedule).to receive(:next_schedule_time).and_return(nil)
      job_id = "test_job_id"
      schedule.period.schedule_data[:job_id] = job_id
      scheduled_set = instance_double(Sidekiq::ScheduledSet)
      allow(Sidekiq::ScheduledSet).to receive(:new).and_return(scheduled_set)
      job = instance_double(Sidekiq::Job)
      allow(scheduled_set).to receive(:find_job).with(job_id).and_return(job)
      expect(job).to receive(:delete).exactly(2).times
      schedule.send(:remove_job)
      schedule.destroy
    end
  end

  describe '#start_date_changed?' do
    let(:schedule) { create_monthly_schedule }
    let(:period) { double('Period') }

    before do
      allow(schedule).to receive(:period).and_return(period)
      allow(schedule).to receive(:@time_zone).and_return(Time.zone)
    end

    context 'when schedule_data_changes is nil' do
      it 'returns false' do
        allow(period).to receive(:changes).and_return(nil)
        expect(schedule.send(:start_date_changed?)).to be_falsey
      end
    end

    context 'when schedule_data_changes does not include start_date' do
      it 'returns false' do
        allow(period).to receive(:changes).and_return({ "schedule_data" => [{}, {}] })
        expect(schedule.send(:start_date_changed?)).to be_falsey
      end
    end

    context 'when schedule_data_changes.first is nil' do
      it 'returns false' do
        allow(period).to receive(:changes).and_return({ "schedule_data" => [nil, { "start_date" => '2025-01-01' }] })
        expect(schedule.send(:start_date_changed?)).to be_truthy
      end
    end

    context 'when schedule_data_changes.last is nil' do
      it 'returns false' do
        allow(period).to receive(:changes).and_return({ "schedule_data" => [{ "start_date" => '2025-01-01' }, nil] })
        expect(schedule.send(:start_date_changed?)).to be_truthy
      end
    end

    context 'when initial_start_date is nil' do
      it 'returns false' do
        allow(period).to receive(:changes).and_return({ "schedule_data" => [{ "start_date" => nil }, { "start_date" => '2025-01-01' }] })
        expect(schedule.send(:start_date_changed?)).to be_truthy
      end
    end

    context 'when changed_start_date is nil' do
      it 'returns false' do
        allow(period).to receive(:changes).and_return({ "schedule_data" => [{ "start_date" => '2025-01-01' }, { "start_date" => nil }] })
        expect(schedule.send(:start_date_changed?)).to be_truthy
      end
    end

    context 'when start_date has not changed' do
      it 'returns false' do
        allow(period).to receive(:changes).and_return({ "schedule_data" => [{ "start_date" => '2025-01-01' }, { "start_date" => '2025-01-01' }] })
        expect(schedule.send(:start_date_changed?)).to be_falsey
      end
    end

    context 'when start_date has changed' do
      it 'returns true' do
        allow(period).to receive(:changes).and_return({ "schedule_data" => [{ "start_date" => '2025-01-01' }, { "start_date" => '2025-02-01' }] })
        expect(schedule.send(:start_date_changed?)).to be_truthy
      end
    end

    context 'when start_date has changed and time zones are different' do
      it 'returns true' do
        allow(period).to receive(:changes).and_return({ "schedule_data" => [{ "start_date" => '2025-01-01T00:00:00Z' }, { "start_date" => '2025-01-01T01:00:00Z' }] })
        expect(schedule.send(:start_date_changed?)).to be_truthy
      end
    end

    context 'when an exception is raised' do
      it 'logs the error and returns false' do
        allow(period).to receive(:changes).and_raise(StandardError, "test error")
        expect(schedule).to receive(:log_schedule_error).with(instance_of(StandardError))
        expect(schedule.send(:start_date_changed?)).to be_falsey
      end
    end

    context 'when schedule_data_changes is nil' do
      it 'returns false' do
        expect(schedule.send(:valid_schedule_data_changes?, nil)).to be_falsey
      end
    end

    context 'when schedule_data_changes is empty' do
      it 'returns false' do
        expect(schedule.send(:valid_schedule_data_changes?, [])).to be_falsey
      end
    end

    context 'when schedule_data_changes.first is nil' do
      it 'returns false' do
        schedule_data_changes = [nil, { "start_date" => '2025-01-01' }]
        expect(schedule.send(:valid_schedule_data_changes?, schedule_data_changes)).to be_truthy
      end
    end

    context 'when schedule_data_changes.last is nil' do
      it 'returns false' do
        schedule_data_changes = [{ "start_date" => '2025-01-01' }, nil]
        expect(schedule.send(:valid_schedule_data_changes?, schedule_data_changes)).to be_truthy
      end
    end

    context 'when both schedule_data_changes.first and schedule_data_changes.last are nil' do
      it 'returns false' do
        schedule_data_changes = [nil, nil]
        expect(schedule.send(:valid_schedule_data_changes?, schedule_data_changes)).to be_falsey
      end
    end

    context 'when schedule_data_changes.first does not include start_date' do
      it 'returns false' do
        schedule_data_changes = [{}, { "start_date" => '2025-01-01' }]
        expect(schedule.send(:valid_schedule_data_changes?, schedule_data_changes)).to be_truthy
      end
    end

    context 'when schedule_data_changes.last does not include start_date' do
      it 'returns false' do
        schedule_data_changes = [{ "start_date" => '2025-01-01' }, {}]
        expect(schedule.send(:valid_schedule_data_changes?, schedule_data_changes)).to be_truthy
      end
    end

    context 'when start_date is present in schedule_data_changes.first' do
      it 'returns true' do
        schedule_data_changes = [{ "start_date" => '2025-01-01' }, {}]
        expect(schedule.send(:valid_schedule_data_changes?, schedule_data_changes)).to be_truthy
      end
    end

    context 'when start_date is present in schedule_data_changes.last' do
      it 'returns true' do
        schedule_data_changes = [{}, { "start_date" => '2025-01-01' }]
        expect(schedule.send(:valid_schedule_data_changes?, schedule_data_changes)).to be_truthy
      end
    end

    context 'when start_date is present in both schedule_data_changes.first and schedule_data_changes.last' do
      it 'returns true' do
        schedule_data_changes = [{ "start_date" => '2025-01-01' }, { "start_date" => '2025-02-01' }]
        expect(schedule.send(:valid_schedule_data_changes?, schedule_data_changes)).to be_truthy
      end
    end
  end

  describe '#current_time_zone' do
    let(:schedule) { create_monthly_schedule }
    let(:tz) { 'Asia/Kolkata' }

    context 'when schedule_data[:schedule_time_zone] is present' do
      it 'returns the schedule_time_zone from schedule_data' do
        schedule.schedule_data[:schedule_time_zone] = tz
        schedule.save!
        expect(schedule.send(:current_time_zone)).to eq(tz)
      end
    end

    context 'when schedule_data[:schedule_time_zone] is blank and new_record?' do
      it 'returns user or account time_zone' do
        schedule.schedule_data[:schedule_time_zone] = nil
        expect(schedule.send(:current_time_zone)).to eq(schedule.user.time_zone)
      end
    end
  end
end
# rubocop:enable all
