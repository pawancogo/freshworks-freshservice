# frozen_string_literal: true
class Workflow::Recurrence::Base
  INDEX_SCHEDULE_TIME_FORMAT = {
    '12h' => '%I:%M%P GMT %:z',
    '24h' => '%H:%M GMT %:z'
  }

  def initialize(schedule_data)
    @schedule_data = schedule_data
  end

  def next_occurrence
    ice_cube_schedule = IceCube::Schedule.new(schedule_zone_current_time)
    ice_cube_schedule.add_recurrence_rule(recurrence_rule)

    ice_cube_schedule.next_occurrence(schedule_zone_current_time)
  end

  def validate
    @schedule_data.validate_timezone
  end

  def recurrence_rule
    raise NotImplementedError
  end

  def index_list_info
    raise NotImplementedError
  end

  def schedule_zone_current_time
    @_schedule_zone_current_time ||= @schedule_data.timezone.now
  end

  def recurrance_for_kairos
    {
      recurring: {
        cron: cron_expression,
        timezone: @schedule_data.timezone.tzinfo.identifier
      }
    }
  end

  def cron_expression
    raise NotImplementedError
  end

  def formatted_hour_min
    local_hour_min.strftime(INDEX_SCHEDULE_TIME_FORMAT[time_format])
  end

  def local_hour_min
    @schedule_data.timezone.local(
      Time.zone.now.year,
      Time.zone.now.month,
      Time.zone.now.day,
      @schedule_data.hour,
      @schedule_data.minute
    )
  end

  def time_format
    (User.current && User.current.time_format) || Account.current.time_format
  end
end
