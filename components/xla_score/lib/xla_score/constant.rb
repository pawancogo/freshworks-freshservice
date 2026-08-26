# frozen_string_literal: true

module XlaScore
  # Constants shared across XLA score computation.
  module Constant
    # Frontend operator tokens that differ from the RuleEngine's canonical names.
    # TODO: once frontend aligns with RuleEngine operators, drop this and consume
    # the action_data values directly.
    OPERATOR_ALIASES = {
      'lesser_than_or_equal'  => 'less_than_or_eql',
      'lesser_than'           => 'less_than',
      'greater_than_or_equal' => 'greater_than_or_eql',
      'equals'                => 'is',
      'not_equals'            => 'is_not'
    }.freeze

    # ActiveSupport::Duration handles all of these natively (e.g. 30.days, 2.months).
    # Anything else (e.g. "boolean", or no unit) passes through unchanged.
    TIME_UNITS = %w[seconds minutes hours days weeks months].freeze

    # Themes are evaluated in this order and must align with Policy::Constants::XLA_ACTION_THEMES.
    THEMES = %i[reliability quality effort].freeze

    # Both raw theme scores and the composite XLA score are clamped to this range.
    SCORE_RANGE = (0..100).freeze

    SCORE_LEVEL_ENUM = { poor: 0, average: 1, good: 2, excellent: 3 }.freeze

    DEFAULT_THEME_SCORE = 100
    DEFAULT_OVERALL_THEME_WEIGHT = 100

    DEFAULT_XLA_SCORE_LEVELS = {
      poor: { lower_bound: 0, upper_bound: 25 },
      average: { lower_bound: 26, upper_bound: 50 },
      good: { lower_bound: 51, upper_bound: 75 },
      excellent: { lower_bound: 76, upper_bound: 100 }
    }.freeze

    # --- protips constants ----

    # --- deviation_indicator: description of scoring impact ---
    INDICATOR_BONUS    = 'BONUS'.freeze
    INDICATOR_BREACHED = 'BREACHED'.freeze
    INDICATOR_STABLE   = 'STABLE'.freeze

    # --- sub_attribute_state enum. ---
    # BREACHED       -> deduction rule matched (points already deducted)
    # BONUS          -> reward rule matched (points already earned). Shown in
    #                    detailed_parameters only — excluded from protips_sub_attributes.
    # AT_RISK        -> no match, deduction rule configured, current value
    #                    within AT_RISK_RATIO of the deduction threshold.
    #                    Only set when entity_active is true.
    # BONUS_ELIGIBLE -> no match, reward rule configured (still reachable).
    #                    Only set when entity_active is true.
    # STABLE         -> no match, value comfortably inside safe band, or
    #                    entity already in terminal state (resolved/closed still
    #                    surfaces STABLE in protips — AT_RISK / BONUS_ELIGIBLE
    #                    are inactive-only; BONUS stays detailed-parameters-only).
    STATE_BREACHED       = 'BREACHED'.freeze
    STATE_BONUS          = 'BONUS'.freeze
    STATE_AT_RISK        = 'AT_RISK'.freeze
    STATE_BONUS_ELIGIBLE = 'BONUS_ELIGIBLE'.freeze
    STATE_STABLE         = 'STABLE'.freeze

    # Pro-tip priority class. Lower number = appears earlier. Mirrors the
    # P1 > P2 > P3 > P4 ordering in the product spec:
    #   * P1 AT_RISK         -- prevent a breach (most actionable)
    #   * P2 BREACHED        -- recover / contain already-lost points
    #   * P3 BONUS_ELIGIBLE  -- unlock upside (matched BONUS is not a pro-tip)
    #   * P4 STABLE          -- neutral sustain copy
    PROTIP_STATE_PRIORITY = {
      STATE_AT_RISK        => 0,
      STATE_BREACHED       => 1,
      STATE_BONUS_ELIGIBLE => 2,
      STATE_STABLE         => 3
    }.freeze

    # Maximum number of pro-tips returned in protips_sub_attributes. The
    # detailed_parameters payload is unaffected -- this cap only governs
    # the curated agent-facing list.
    MAX_PROTIPS = 4

    # A deduction rule that hasn't matched yet is flagged AT_RISK when the
    # current value is within this fraction of the rule's threshold. Tuned
    # conservatively: at 0.8, a `> 7` rule flags AT_RISK when value >= 5.6.
    AT_RISK_RATIO = 0.8
  end
end
