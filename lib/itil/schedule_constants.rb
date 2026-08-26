module Itil::ScheduleConstants
  FREQUENCY = [
					[:monthly, "itil.schedule.monthly", 1],
					[:weekly, "itil.schedule.weekly", 2],
					[:one_time_schedule, "itil.schedule.one_time_schedule", 3],
					[:hourly, "itil.schedule.hourly", 4],
					[:daily, "itil.schedule.daily", 5],
					[:yearly, "itil.schedule.yearly", 6]
				]

	FREQUENCY_NAMES_BY_KEY = Hash[*FREQUENCY.map { |i| [i[2], i[1]] }.flatten]
  	FREQUENCY_KEYS_BY_TOKEN = Hash[*FREQUENCY.map { |i| [i[0], i[2]] }.flatten]
  	FREQUENCY_NAMES_BY_SYMBOL = Hash[*FREQUENCY.map { |i| [i[0], i[1]] }.flatten]

  	SCHEDULE_TYPE = [
  						[:ticket, "itil.schedule.create_ticket", 1]
  					]

  	SCHEDULE_TYPE_NAMES_BY_KEY = Hash[*SCHEDULE_TYPE.map { |i| [i[2], i[1]] }.flatten]
  	SCHEDULE_TYPE_KEYS_BY_TOKEN = Hash[*SCHEDULE_TYPE.map { |i| [i[0], i[2]] }.flatten]
  	SCHEDULE_TYPE_NAMES_BY_SYMBOL = Hash[*SCHEDULE_TYPE.map { |i| [i[0], i[1]] }.flatten]
    SCHEDULE_TYPE_TOKEN_BY_KEY = Hash[*SCHEDULE_TYPE.map { |i| [i[2], i[0]] }.flatten]

  	SCHEDULE_ENDS_TYPE = [
  							[:ends_on, 'itil.schedule.ends_type.ends_on', 1],
  							[:never_ends, 'itil.schedule.ends_type.never_ends', 2],
  							[:max_no_of_occurrences, 'itil.schedule.ends_type.max_no_of_occurrences', 3]
  						]

  	SCHEDULE_ENDS_TYPE_NAMES_BY_KEY = Hash[*SCHEDULE_ENDS_TYPE.map { |i| [i[2], i[1]] }.flatten]
  	SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN = Hash[*SCHEDULE_ENDS_TYPE.map { |i| [i[0], i[2]] }.flatten]
  	SCHEDULE_ENDS_TYPE_NAMES_BY_SYMBOL = Hash[*SCHEDULE_ENDS_TYPE.map { |i| [i[0], i[1]] }.flatten]

  	STATUS = [
  				[:stopped,  'itil.schedule.stopped', 1],
  				[:running, 'itil.schedule.running', 2],
  				[:on_hold, 'itil.schedule.pause', 3]
  			]

  	STATUS_NAMES_BY_KEY = Hash[*STATUS.map { |i| [i[2], i[1]] }.flatten]
  	STATUS_KEYS_BY_TOKEN = Hash[*STATUS.map { |i| [i[0], i[2]] }.flatten]
  	STATUS_NAMES_BY_SYMBOL = Hash[*STATUS.map { |i| [i[0], i[1]] }.flatten]

    SCHEDULE_TYPE_CLASS = [
                            [:ticket, 'ScheduleType::Handlers::Ticket', 1]
                            ]

    SCHEDULE_TYPE_CLASS_NAMES_BY_KEY = Hash[*SCHEDULE_TYPE_CLASS.map { |i| [i[2], i[1]] }.flatten]
    SCHEDULE_TYPE_CLASS_KEYS_BY_TOKEN = Hash[*SCHEDULE_TYPE_CLASS.map { |i| [i[0], i[2]] }.flatten]
    SCHEDULE_TYPE_CLASS_NAMES_BY_SYMBOL = Hash[*SCHEDULE_TYPE_CLASS.map { |i| [i[0], i[1]] }.flatten]
    REPEAT_MONTHLY_WEEKS = [
      [:first_week, "itil.schedule.relative.month_weeks.first_week", 1],
      [:second_week, "itil.schedule.relative.month_weeks.second_week", 2],
      [:third_week, "itil.schedule.relative.month_weeks.third_week", 3],
      [:fourth_week, "itil.schedule.relative.month_weeks.fourth_week", 4],
      [:fifth_week, "itil.schedule.relative.month_weeks.fifth_week", 5]
    ]
	MONTHLY_SCHEDULE_TYPE = [
		["itil.schedule.relative.specific_week", "specific_week"],
		["itil.schedule.relative.specific_day", "specific_day"],
	].to_h.freeze
	FREQUENCY_TYPE = [
		["itil.schedule.relative.day", Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:daily]],
		["itil.schedule.relative.week", Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:weekly]],
		["itil.schedule.relative.month", Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly]],
		["itil.schedule.relative.year", Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:yearly]]
	].to_h.freeze
end
