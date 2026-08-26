# frozen_string_literal: true

module TimeTracking
  class ConfigValidation < ApiValidation
    attr_accessor :time_sheet_configs, :ticket_time_entry_configs, :problem_time_entry_configs, :change_time_entry_configs, :release_time_entry_configs

    validates :time_sheet_configs, data_type: { rules: Hash }, hash: {
      start_day_of_week: { data_type: { rules: Integer, allow_nil: false, required: false}, custom_numericality: { only_integer: true, allow_nil: false, greater_than_or_equal_to: 0, less_than_or_equal_to: 6 } }
    }
    validates :ticket_time_entry_configs, data_type: { rules: Hash }, hash: {
      auto_start_timer: { data_type: { rules: 'Boolean', required: false } },
      disable_time_tracking_by_status_ids: { data_type: { rules: Array , allow_nil: true, required: false }, array: { custom_numericality: { only_integer: true, greater_than: 0 } } }
    }
    validates :problem_time_entry_configs, data_type: { rules: Hash }, hash: {
      auto_start_timer: { data_type: { rules: 'Boolean', required: false } },
      disable_time_tracking_by_status_ids: { data_type: { rules: Array , allow_nil: true, required: false }, array: { custom_numericality: { only_integer: true, greater_than: 0 } } }
    }
    validates :change_time_entry_configs, data_type: { rules: Hash }, hash: {
      auto_start_timer: { data_type: { rules: 'Boolean', required: false } },
      disable_time_tracking_by_status_ids: { data_type: { rules: Array , allow_nil: true, required: false }, array: { custom_numericality: { only_integer: true, greater_than: 0 } } }
    }
    validates :release_time_entry_configs, data_type: { rules: Hash }, hash: {
      auto_start_timer: { data_type: { rules: 'Boolean', required: false } },
      disable_time_tracking_by_status_ids: { data_type: { rules: Array , allow_nil: true, required: false } , array: { custom_numericality: { only_integer: true, greater_than: 0 } } }
    }
  end
end
