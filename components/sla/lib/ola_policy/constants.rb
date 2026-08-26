# frozen_string_literal: true
module OlaPolicy
  module Constants
    PARENT_ENTITY_VALUE_TO_KEY_MAP = { 'ticket' => 0,
                                       'problem' => 1,
                                       'change' => 2,
                                       'release' => 3 }.freeze

    PARENT_ENTITY_KEY_TO_VALUE_MAP = PARENT_ENTITY_VALUE_TO_KEY_MAP.map { |k, v| [v, k] }.to_h.freeze
    TASK_FORMS = PARENT_ENTITY_VALUE_TO_KEY_MAP.keys.map { |mod| mod + "_task_form" }.freeze
    EVALUATE_ON_VALID_KEYS =  PARENT_ENTITY_VALUE_TO_KEY_MAP.keys + %w[requester workspace] + TASK_FORMS
    MAX_OLA_POLICY_PER_MODULE = 100
    ESCALATION_LEVELS = [
      [:level1, 1],
      [:level2, 2],
      [:level3, 3]
    ]
    API_INDEX_KEY_MAPPING = { time: :escalation_time, agents_id: :agents, ag_list: :groups }
    SECONDS_IN_YEAR = 31536000
    SECONDS_IN_WEEK = 1.week.seconds.to_i + 900 # buffer of 15 minutes
    SECONDS_IN_MONTH = 1.month.seconds.to_i
    MAX_CONDITIONS_ALLOWED = 20
    OLA_RESOLUTION_DEFAULT_TIME_IN_SECONDS = 1.day.seconds.to_i
    OLA_RESOLUTION_DEFAULT_TIME_UNIT_FOR_HOUR = 2
  end
end
