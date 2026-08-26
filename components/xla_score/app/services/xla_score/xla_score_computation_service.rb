# frozen_string_literal: true

# Evaluates an XLA policy's action_data against an entity's metrics hash and
# returns the three theme scores, the weighted composite XLA score, the band
# level (poor/average/good/excellent) for each, and a rich `meta` payload that
# is persisted alongside the scores for later stale reads.
#
# Scoring semantics (per XlaActionDataNormalizer):
#   * Each metric under a theme stores rules in one pre-sorted :any array
#     -- deductions first (severity-first), then rewards (generosity-first).
#   * First-match-wins: the earliest matching rule's score is the metric's
#     adjustment; later rules are ignored.
#   * Theme score   = DEFAULT_THEME_SCORE + sum(metric adjustments), clamped 0..100.
#     Persisted on the 0..100 scale so that band levels map meaningfully.
#   * Composite XLA = weight-averaged theme scores, clamped.
#   * Unweighted themes (weight == 0) did not participate in scoring -- their
#     persisted score and score_level are both nil. resolve_level(nil) returns nil.
#
# `meta` is self-describing so that downstream services (e.g. the live score
# API and its pro-tips companion) can re-render without re-querying the policy
# when the policy is deleted or deactivated:
#
#   meta = {
#     theme_weightages: { reliability: 20, quality: 40, effort: 40 },
#     metrics: {
#       due_by: {
#         matched_rule:  { field_type:, operator:, value:, unit:, score: },
#         current_value: 85,     # value from entity_metrics_hash at compute-time
#         deduction:     true,   # convenience flag: matched_rule.score < 0
#         reward:        false   # convenience flag: matched_rule.score > 0
#       },
#       ...
#     }
#   }

module XlaScore
  class XlaScoreComputationService
    include XlaScore

    attr_reader :entity_metrics_hash, :action_data, :protips_display_overrides

    def initialize(entity_metrics_hash:, action_data:, protips_display_overrides: {})
      @entity_metrics_hash = entity_metrics_hash
      @action_data         = action_data
      @protips_display_overrides   = protips_display_overrides || {}
    end

    def call
      return if entity_metrics_hash.blank? || action_data.blank?

      weights    = action_data[:theme_weightages] || {}
      conditions = action_data[:conditions] || {}
      theme_scores, metrics_meta, weighted_sum = accumulate_theme_scores(weights, conditions)
      composite_score = clamp(weighted_sum.to_f / DEFAULT_OVERALL_THEME_WEIGHT)
      build_result(theme_scores, composite_score, metrics_meta, weights)
    end

    private

    def accumulate_theme_scores(weights, conditions)
      theme_scores = {}
      metrics_meta = {}
      weighted_sum = 0

      THEMES.each do |theme|
        weight = weights[theme].to_i
        if weight.positive?
          theme_scores[theme], theme_meta = score_theme(conditions[theme])
          metrics_meta.merge!(theme_meta)
        else
          theme_scores[theme] = nil
        end
        weighted_sum += (theme_scores[theme].to_i * weight)
      end

      [theme_scores, metrics_meta, weighted_sum]
    end

    # Returns [clamped_theme_score, meta_by_metric]. meta_by_metric records,
    # for every metric under the theme:
    #   * the matched rule hash (or nil if none matched) -- used by the live
    #     score API to surface "which rule fired"
    #   * the current_value from entity_metrics_hash that the rules were
    #     evaluated against -- persisted for stale rendering
    #   * deduction / reward booleans (convenience flags derived from the
    #     matched rule's score sign)
    def score_theme(metric_blocks)
      adjustment = 0
      meta       = {}

      metric_blocks.each do |metric_name, metric_block|
        matched_rule  = first_matching_rule(metric_block)
        matched_score = matched_rule ? matched_rule[:score].to_i : 0
        field_type    = metric_block[:any].first&.dig(:field_type)&.to_sym
        current_value = field_type ? entity_metrics_hash[field_type] : nil

        adjustment += matched_score
        meta[metric_name.to_sym] = {
          matched_rule:  matched_rule,
          current_value: current_value,
          deduction:     matched_score.negative?,
          reward:        matched_score.positive?
        }
      end

      [clamp(DEFAULT_THEME_SCORE + adjustment), meta]
    end

    def first_matching_rule(metric_block)
      metric_block[:any].find { |rule| rule_matches?(rule) }
    end

    def rule_matches?(rule)
      evaluator_rule = {
        name:        rule[:field_type].to_sym,
        operator:    OPERATOR_ALIASES.fetch(rule[:operator].to_s, rule[:operator].to_s),
        value:       convert_value(rule[:value], rule[:unit]),
        evaluate_on: rule[:evaluate_on].to_sym
      }
      Va::HashBasedNestedConditionEvaluator.new(entity_metrics_hash, :all).process_block([evaluator_rule])
    end

    # Entity metrics store time in seconds, so convert time-unit rule values
    # via ActiveSupport::Duration. Non-time units (boolean, unit-less
    # percentage / count metrics) pass through unchanged.
    def convert_value(value, unit)
      unit_str = unit.to_s
      return value unless TIME_UNITS.include?(unit_str)

      value.to_i.public_send(unit_str).to_i
    end

    # Assembles the persisted payload. `meta` is self-describing: it carries
    # the theme weightages (so stale base-view rendering can compute
    # per-theme max_score even when the policy has been deleted) and the
    # per-metric matched_rule + current_value (so the pro-tips service can
    # re-derive the detailed view from meta alone for the slice of state it
    # needs).
    def build_result(theme_scores, composite_score, metrics_meta, theme_weightages)
      result = {
        xla_score:       composite_score,
        xla_score_level: resolve_level(composite_score),
        meta: {
          theme_weightages:  theme_weightages,
          metrics:           metrics_meta,
          protips_display_overrides: protips_display_overrides
        }
      }
      THEMES.each do |theme|
        score = theme_scores[theme]
        result[:"#{theme}_score"]       = score
        result[:"#{theme}_score_level"] = resolve_level(score)
      end
      result
    end

    # Maps a numeric score to its SCORE_LEVEL_ENUM integer using the
    # account-tunable bands from XlaScore.score_levels.
    def resolve_level(score)
      return nil if score.nil?

      level_value = score_levels.find do |_level, bounds|
        score.between?(bounds[:lower_bound].to_i, bounds[:upper_bound].to_i)
      end&.first

      SCORE_LEVEL_ENUM[level_value]
    end

    def clamp(value)
      value.round.clamp(SCORE_RANGE.min, SCORE_RANGE.max)
    end
  end
end
