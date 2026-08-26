# frozen_string_literal: true

module Policy
  module Constants
    # Module types that policies can be associated with
    # Extend this as new modules are added (e.g., ticket, problem, release, etc.)
    MODULE_TYPE = {
      change: 1,
      ticket: 2
    }.deep_freeze

    POLICY_TYPE = {
      risk_policy: 1,
      xla_policy: 2
    }.deep_freeze

    STATUS = {
      published: 1,
      draft: 2
    }.deep_freeze

    MODULE_TYPES = MODULE_TYPE.stringify_keys.keys
    POLICY_TYPES = POLICY_TYPE.stringify_keys.keys
    MODULE_TYPE_BY_KEY = MODULE_TYPE.invert
    POLICY_TYPE_BY_KEY = POLICY_TYPE.invert

    # Allowed rule names per theme for action_data.conditions. Only these themes and rules are valid for XLA.
    # reliability: Resolution time (due_by)
    # quality: Update frequency, First reply time, Reopen rate, Public reassignment rate, Resolution note
    # effort: Ticket updates by Requester, Number of Requester response
    XLA_THEME_RULES = {
      'reliability' => %w[due_by],
      'quality' => %w[avg_agent_response_time fr_due_by reopen_rate public_reassignment_rate resolution_note],
      'effort' => %w[ticket_updates_by_requester requester_response_count]
    }.deep_freeze

    # XLA action_data theme keys for theme_weightages and conditions grouping (derived from XLA_THEME_RULES).
    XLA_ACTION_THEMES = XLA_THEME_RULES.keys.freeze

    ACTION_DATA_KEYS = {
      [:change, :risk_policy] => %i[risk_profile_id survey_id].freeze,
      [:ticket, :xla_policy] => %i[theme_weightages conditions].freeze
    }.deep_freeze

    POLICY_DETAIL_SERIALIZED_JSON_FIELDS = %i[condition_data action_data].freeze
  end
end
