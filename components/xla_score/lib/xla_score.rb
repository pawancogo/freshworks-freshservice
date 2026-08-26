# frozen_string_literal: true

require 'xla_score/engine'
require 'xla_score/constant'

module XlaScore
  include XlaScore::Constant

  def score_levels
    return @score_levels if defined?(@score_levels)

    config = ::Config.get_object(:xla)&.config
    levels = config&.dig('xla_score_levels')
    @score_levels = levels.presence || DEFAULT_XLA_SCORE_LEVELS
  end
end
