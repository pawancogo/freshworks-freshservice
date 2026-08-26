# frozen_string_literal: true
module TimeEntryConstants
  # ControllerConstants
  INDEX_FIELDS = %w(agent_id executed_after executed_before billable type ticket_id).freeze
  FIELDS = {all: %w(billable executed_at note time_spent timer_running task_id), edit_time_entries: %w(agent_id)}.freeze
  LOAD_OBJECT_EXCEPT = [:time_entries].freeze
  SHOW_FIELDS = %w(ticket_id)
  ATTRIBUTES_TO_BE_STRIPPED = %w(note time_spent).freeze
  VALIDATABLE_DELEGATOR_ATTRIBUTES = %w( custom_field ).freeze
end.freeze
