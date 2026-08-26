module Admin::SecurityHelper
  DEFAULT_SESSION_TIMEOUT_TIME = 1209600 # 14 days
  SECONDS_IN_MINUTE = 60
  SECONDS_IN_HOUR = 3600
  SECONDS_IN_DAY = 86400
  MINIMUM_SESSION_TIMEOUT = 300 # 5 minutes
  MAXIMUM_SESSION_TIMEOUT = 31536000 # 365 days

  SESSION_TIMEOUT_OPTIONS = [
    [:minutes, 'sla.minutes', 60],
    [:hours, 'sla.hours', 3600],
    [:days, 'sla.days', 86400]
  ]


  def get_value seconds, select_field=false
    seconds = DEFAULT_SESSION_TIMEOUT_TIME unless seconds.present?
    seconds = seconds.to_f # For enabling decimal division
    if !(seconds/SECONDS_IN_DAY).zero? and (seconds/SECONDS_IN_DAY) % 1 == 0
        return SECONDS_IN_DAY if select_field
        return (seconds/SECONDS_IN_DAY).to_i
    elsif !(seconds/SECONDS_IN_HOUR).zero? and (seconds/SECONDS_IN_HOUR) % 1 == 0
        return SECONDS_IN_HOUR if select_field
        return (seconds/SECONDS_IN_HOUR).to_i
    elsif !(seconds/SECONDS_IN_MINUTE).zero? and (seconds/SECONDS_IN_MINUTE) % 1 == 0
        return SECONDS_IN_MINUTE if select_field
        return (seconds/SECONDS_IN_MINUTE).to_i
    end
  end


  def session_timeout_options
    SESSION_TIMEOUT_OPTIONS.map { |i| [I18n.t(i[1]), i[2]] }
  end
end
