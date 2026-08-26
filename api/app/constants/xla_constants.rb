# frozen_string_literal: true

# Shared XLA constants used across ticket, dashboard, and filter components.
module XlaConstants
  SCORE_LEVEL_ENUM = { poor: 0, average: 1, good: 2, excellent: 3 }.freeze

  SCORE_LEVEL_BY_VALUE = SCORE_LEVEL_ENUM.invert.freeze

  VALID_LEVEL_NAMES = SCORE_LEVEL_ENUM.keys.freeze
  SCORE_DEFAULT = 100
  SCORE_LEVEL_DEFAULT = SCORE_LEVEL_BY_VALUE.keys.last
  THEMES = %i[reliability quality effort].freeze

  XLA_SCORE_KEYS = %i(xla_score reliability_score quality_score effort_score).freeze

  XLA_SCORE_LEVEL_KEYS = %i(xla_score_level reliability_score_level quality_score_level effort_score_level).freeze

  XLA_META = %i(meta).freeze

  XLA_SCORE_UPDATE_ALLOWED_KEYS = (XLA_SCORE_KEYS + XLA_SCORE_LEVEL_KEYS + XLA_META).freeze
end
