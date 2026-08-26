# frozen_string_literal: true
class Cmdb::Client::ProbeReportsScheduler
  def initialize(id, reports_config = {}, delayed_schedule = false)
    @args = HashWithIndifferentAccess.new(id: id , partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: Account.current.id , to_invoke: 'probe_reports' })
    return if reports_config.blank?
    @config_hash = reports_config.with_indifferent_access
    @delayed_schedule = delayed_schedule
    @frequency = @config_hash[:reports_frequency]
    time_args = parsed_time
    @hour, @min, @day = time_args[:hour], time_args[:min], time_args[:day]
  end

  def add_schedule
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, construct_args('enque_job'))
  end

  def remove_schedule
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, construct_args('deque_job'))
  end

  private

  def construct_args(method)
    @args[:method] = method.freeze
    @args[:partition] = KairosWrapper::RECURRING
    return @args if method.eql?('deque_job')
    @args[:recurrence_data] = recurrence
    @args[:scheduled_time] = scheduled_time
    @args
  end

  def scheduled_time
    current_time = Time.now.utc
    if @frequency.eql?('weekly')
      rule = IceCube::Rule.weekly.second_of_minute(00).minute_of_hour(@min).hour_of_day(@hour).day(@day)
    else
      rule = IceCube::Rule.daily.second_of_minute(00).minute_of_hour(@min).hour_of_day(@hour)
    end
    ice_cube_schedule = IceCube::Schedule.new(current_time)
    ice_cube_schedule.add_recurrence_rule(rule)
    if @delayed_schedule
      time = @frequency.eql?('weekly') ? ice_cube_schedule.next_occurrence(current_time) + 1.week : ice_cube_schedule.next_occurrence(current_time) + 1.day
    else
      time = ice_cube_schedule.next_occurrence(current_time)
    end
    time.iso8601
  end

  def recurrence
    {
      recurring: {
        cron: cron_expression,
        timezone: ActiveSupport::TimeZone.find_tzinfo('UTC').identifier
      }
    }
  end

  def cron_expression
    @frequency.eql?('weekly') ? "#{@min} #{@hour} * * #{@day}" : "#{@min} #{@hour} * * *"
  end

  def parsed_time
    report_time = @config_hash[:report_at].in_time_zone('UTC')
    { hour: report_time.hour, min: report_time.min, day: @config_hash[:report_day].to_i }
  end
end
