class Helpdesk::SlaDetail < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  self.table_name =  "sla_details" 
  self.primary_key = :id

  belongs_to_account
  belongs_to :sla_policy, class_name: "Helpdesk::SlaPolicy", inverse_of: :sla_details
  before_create :set_account_id

  before_save :check_sla_time

  # unit values for each unit.
  TIME_UNITS = {
    1 => 60, # min
    2 => 3600, # hours
    3 => 86400, # days
    4 => 2592000 # months
  }
  TIME_UNITS_BY_SECONDS = TIME_UNITS.invert

  RESPONSETIME = [
    [ :half,    I18n.t('half'),  1800 ], 
    [ :one,      I18n.t('one'),      3600 ], 
    [ :two,      I18n.t('two'),      7200 ], 
    [ :four,     I18n.t('four'),     14400 ], 
    [ :eight,    I18n.t('eight'),     28800 ], 
    [ :twelve,   I18n.t('twelve'),    43200 ], 
    [ :day,      I18n.t('day'),      86400 ],
    [ :twoday,   I18n.t('twoday'),     172800 ], 
    [ :threeday, I18n.t('threeday'),     259200 ]
  ]

  ONE_DAY_IN_SECONDS = 86400

  RESPONSETIME_OPTIONS = RESPONSETIME.map { |i| [i[1], i[2]] }
  RESPONSETIME_NAMES_BY_KEY = Hash[*RESPONSETIME.map { |i| [i[2], i[1]] }.flatten]
  RESPONSETIME_KEYS_BY_TOKEN = Hash[*RESPONSETIME.map { |i| [i[0], i[2]] }.flatten]

  RESOLUTIONTIME = [
    [ :half,    I18n.t('half'),  1800 ], 
    [ :one,      I18n.t('one'),      3600 ], 
    [ :two,      I18n.t('two'),      7200 ], 
    [ :four,     I18n.t('four'),     14400 ], 
    [ :eight,    I18n.t('eight'),     28800 ], 
    [ :twelve,   I18n.t('twelve'),    43200 ], 
    [ :day,      I18n.t('day'),      86400 ],
    [ :twoday,   I18n.t('twoday'),     172800 ], 
    [ :threeday, I18n.t('threeday'),     259200 ],
    [ :oneweek, I18n.t('oneweek'),     604800 ],
    [ :twoweek, I18n.t('twoweek'),     1209600 ],
    [ :onemonth, I18n.t('onemonth'),   2592000 ],
    [ :twomonth, I18n.t('twomonth'),   5184000 ],
    [ :threemonth, I18n.t('threemonth'),   7776000 ],
    [ :sixmonth, I18n.t('sixmonth'),   15811200 ],
    [ :oneyear, I18n.t('oneyear'),   31536000 ]
  ]

  SLA_OPTIONS = [
    [:minutes, 'sla.minutes', 60],
    [:hours, 'sla.hours', 3600],
    [:days, 'sla.days', 86400],
    [:months, 'sla.months', 2592000]
  ]

  SLA_OPTIONS_BY_SEC = Hash[*SLA_OPTIONS.map { |i| [i[2], i[1]] }.flatten]

  SECONDS = [
    [:five_mins_in_seconds, 300],
    [:fifteen_mins_in_seconds, 900],
    [:max_seconds_by_days, 31536000],
    [:max_seconds_by_months, 31104000]
  ]

  SECONDS_RANGE = Hash[*SECONDS.map { |i| [i[0], i[1]] }.flatten]

  RESOLUTIONTIME_OPTIONS = RESOLUTIONTIME.map { |i| [i[1], i[2]] }
  RESOLUTIONTIME_OPTIONS_FOR_SELECT = RESOLUTIONTIME.map { |i| [i[2], i[1]] }
  RESOLUTIONTIME_NAMES_BY_KEY = Hash[*RESOLUTIONTIME.map { |i| [i[2], i[1]] }.flatten]
  RESOLUTIONTIME_KEYS_BY_TOKEN = Hash[*RESOLUTIONTIME.map { |i| [i[0], i[2]] }.flatten]

  PREMIUM_TIME_OPTIONS = [ 
    [I18n.t('premium_sla_times.five_minutes'),300], 
    [I18n.t('premium_sla_times.ten_minutes'),600], 
    [I18n.t('premium_sla_times.fifteen_minutes'), 900] 
  ]

  PRIORITIES = [
    [ 'low',       "Low",         1 ], 
    [ 'medium',    "Medium",      2 ], 
    [ 'high',      "High",        3 ], 
    [ 'urgent',    "Urgent",      4 ]
  ]

  PRIORITY_OPTIONS = PRIORITIES.map { |i| [i[1], i[2]] }
  PRIORITY_NAMES_BY_KEY = Hash[*PRIORITIES.map { |i| [i[2], i[0]] }.flatten]
  PRIORITY_KEYS_BY_TOKEN = Hash[*PRIORITIES.map { |i| [i[0], i[2]] }.flatten]

  SLA_TIME = [
      [ :business,       'admin.home.index.business-hours',      false ],
      [ :calendar,    'sla_policy.calendar_time',      true ],
  ]

  SLA_TIME_OPTIONS = SLA_TIME.map { |i| [i[1], i[2]] }
  SLA_TIME_BY_KEY = Hash[*SLA_TIME.map { |i| [i[2], i[0]] }.flatten]
  SLA_TIME_BY_TOKEN = Hash[*SLA_TIME.map { |i| [i[0], i[2]] }.flatten]

  default_scope { order("priority DESC") }

  handle_sandbox_operation parent_module: 'helpdesk/sla_policy', parent_column: :sla_policy_id

  def calculate_due_by(created_time, total_time_worked, calendar)
    calculate_due(created_time, resolution_time, total_time_worked, calendar,{
      type: :resolution_time
    })
  end

  def calculate_frDue_by(created_time, total_time_worked, calendar)
    calculate_due(created_time, response_time.seconds, total_time_worked, calendar, {
      type: :response_time
    })
  end

  def self.sla_options
    SLA_OPTIONS.map { |i| [I18n.t(i[1]), i[2]] }
  end

  def self.sla_time_options
    SLA_TIME_OPTIONS.map { |element| [I18n.t(element[0]), element[1]] }
  end

  private

    def business_time(sla_time, from_time, calendar, type=nil)
      if sla_time.modulo(ONE_DAY_IN_SECONDS).zero? && is_in_day_or_month_format?(type)
        fact = sla_time.div(ONE_DAY_IN_SECONDS)
        business_days = fact.business_days
        business_days.business_calendar_config = calendar
        business_days.after(from_time)
      else
        business_minute = sla_time.div(60).business_minute
        business_minute.business_calendar_config = calendar
        business_minute.after(from_time)
      end
    end

    def set_account_id
      self.account_id = get_parent_policy.account_id
    end

    def get_parent_policy
      sla_policy
    end

    def check_sla_time
      min_seconds = Account.current.get_sla_min_response_time
      min_seconds = !min_seconds.nil? ? min_seconds.to_i : SECONDS_RANGE[:fifteen_mins_in_seconds]

      self.response_time = (response_time >= min_seconds) ? ((response_time <= SECONDS_RANGE[:max_seconds_by_days]) ? response_time : SECONDS_RANGE[:max_seconds_by_months]) : min_seconds if get_parent_policy.is_a?(Helpdesk::SlaPolicy) && get_parent_policy.ticket?
      self.resolution_time = resolution_time >= min_seconds ? (resolution_time <= SECONDS_RANGE[:max_seconds_by_days] ? resolution_time : SECONDS_RANGE[:max_seconds_by_months]) : min_seconds
      Rails.logger.info "Calculated SLA, response_time: #{response_time}, resolution_time: #{resolution_time}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
    end
    
    # New Dueby Calculation Logic

    def calculate_due(created_time, resolution_time_in_seconds, total_time_worked, calendar, options={})
      Rails.logger.info "Calculate due date, args:: sla_detail: #{self} created_time: #{created_time}, resolution_time_in_seconds: #{resolution_time_in_seconds}, total_time_worked: #{total_time_worked}, calendar: #{calendar}, options: #{options}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
      if override_bhrs
       total_time_worked > resolution_time_in_seconds ? (created_time + resolution_time_in_seconds) : (Time.zone.now + (resolution_time_in_seconds - total_time_worked))
      else
        business_seconds = convert_to_business_seconds(resolution_time_in_seconds,calendar, options[:type])
        if total_time_worked > business_seconds 
          business_time(resolution_time_in_seconds, created_time, calendar, options[:type])
        else
          due_date = business_time(resolution_time_in_seconds, Time.zone.now, calendar, options[:type])
          if total_time_worked > 60 # 1 minute
            business_minute = total_time_worked.div(60).business_minute
            business_minute.business_calendar_config = calendar
            due_date = business_minute.before(due_date)
          end
          Rails.logger.info "Calculated due date:: #{due_date}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
          due_date
        end
      end
    end

    def convert_to_business_seconds(resolution_time_in_seconds, calendar, type=nil)
      Rails.logger.info "Convert to business seconds args:: sla_detail: #{self}, resolution_time_in_seconds: #{resolution_time_in_seconds}, calendar: #{calendar}, type: #{type}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
      if resolution_time_in_seconds.modulo(ONE_DAY_IN_SECONDS).zero? && is_in_day_or_month_format?(type)
        fact = resolution_time_in_seconds.div(ONE_DAY_IN_SECONDS)
        business_days = fact.business_days
        business_days.business_calendar_config = calendar
        current_time = Time.zone.now
        business_time_from_now = business_days.after(current_time)
        resolution_time_in_seconds = (current_time.business_time_until(business_time_from_now, calendar)).ceil
      end
      Rails.logger.info "Calculated resolution_time_in_seconds: #{resolution_time_in_seconds}, sla_detail: #{self}, account: #{Account.current.id}" rescue false if Account.current.csk_l2_logs?
      resolution_time_in_seconds
    end
    # END of new Logic 

    # check if time unit is days or months.
    def is_current_unit_in_days_or_months?(type)
      format_in_seconds = TIME_UNITS[self.safe_send("#{type}_unit")]
      format_in_seconds.eql?(RESOLUTIONTIME_KEYS_BY_TOKEN[:day]) || format_in_seconds.eql?(RESOLUTIONTIME_KEYS_BY_TOKEN[:onemonth])
    end

    def is_format_set?(type)
      self.safe_send("#{type}_unit").present?
    end

    def is_in_day_or_month_format?(type)
      type.nil? || !is_format_set?(type) || is_current_unit_in_days_or_months?(type)
    end
end
