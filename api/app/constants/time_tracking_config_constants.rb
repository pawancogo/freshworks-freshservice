# frozen_string_literal: true

module TimeTrackingConfigConstants
  DAYS_OF_THE_WEEK = {
    sunday: 0,
    monday: 1,
    tuesday: 2,
    wednesday: 3,
    thursday: 4,
    friday: 5,
    saturday: 6
  }.freeze

  ITIL_MODULES_CONFIGS = {
    problem_time_entry_configs: {
      auto_start_timer: false,
      disable_time_tracking_by_status_ids: ::Itil::ProblemConstants::RESOLVED_STATUSES
    },
    change_time_entry_configs: {
      auto_start_timer: false,
      disable_time_tracking_by_status_ids: ::Itil::ChangeConstants::RESOLVED_STATUSES
    },
    release_time_entry_configs: {
      auto_start_timer: false,
      disable_time_tracking_by_status_ids: ::Itil::ReleaseConstants::RESOLVED_STATUSES
    },
  }.freeze

  DEFAULT_CONFIGS = {
    time_sheet_configs: {
      start_day_of_week: DAYS_OF_THE_WEEK[:sunday]
    },
    ticket_time_entry_configs: {
      auto_start_timer: false,
      disable_time_tracking_by_status_ids: ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES
    }
  }.freeze

  VALID_MODULES = %w[ticket problem change release].freeze

  TIME_ENTRY_CONFIG_KEYS = [
    :auto_start_timer,
    { disable_time_tracking_by_status_ids: [] }
  ].freeze

  PERMITTED_CONFIG_PARAMS = {
    time_sheet_configs: [:start_day_of_week],
    ticket_time_entry_configs: TIME_ENTRY_CONFIG_KEYS,
    change_time_entry_configs: TIME_ENTRY_CONFIG_KEYS,
    problem_time_entry_configs: TIME_ENTRY_CONFIG_KEYS,
    release_time_entry_configs: TIME_ENTRY_CONFIG_KEYS
  }.freeze
end
