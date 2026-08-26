# frozen_string_literal: true

module XlaScore
  # Pure-compute service that turns (compute meta, policy action_data) into
  # the detailed-view payload consumed by the live XLA score API:
  #   * detailed_parameters    -- flat, per-metric row describing the current
  #                               value, the threshold, scoring impact, and
  #                               state for every metric the policy configures.
  #   * protips_sub_attributes -- ordered, capped pointer list of the
  #                               metrics worth surfacing to the agent
  #                               (AT_RISK > BREACHED > BONUS_ELIGIBLE >
  #                               STABLE). STATE_BONUS (reward already matched)
  #                               is intentionally omitted — surfaced only in
  #                               detailed_parameters. STABLE remains eligible when
  #                               entity_active is false (resolved/closed), since
  #                               unmatched metrics collapse to STABLE and AT_RISK /
  #                               BONUS_ELIGIBLE are not assigned there. Sorted by priority class then
  #                               near-term XLA impact. Capped at MAX_PROTIPS.
  #                               P3 rows are not globally dropped when P1/P2
  #                               exist: sort order (P1 > P2 > P3 > P4) means
  #                               higher bands fill first and P3/P4 only occupy
  #                               slots 2–4 after P1/P2 are exhausted.
  #
  # Call sites live in the base app (Policy::Xla::LiveScoreService) so this
  # service remains entity-agnostic and extendable to any entity that adopts
  # PolicyConcerns::Xla.
  class ProTipsComputationService
    include XlaScore

    attr_reader :meta, :action_data, :entity_active

    def initialize(meta:, action_data:, entity_active: true)
      @meta          = meta.with_indifferent_access
      @action_data   = action_data
      @entity_active = entity_active
    end

    def call
      entries = build_entries
      {
        detailed_parameters:    entries,
        protips_sub_attributes: build_protips(entries)
      }
    end

    private

    # Iterates action_data.conditions (not the fixed XLA_THEME_RULES) so we
    # only surface metrics the policy actually configured -- a policy with
    # no rules for `avg_agent_response_time` will omit it from the response.
    def build_entries
      metrics_meta = meta[:metrics] || {}
      conditions   = action_data[:conditions] || {}

      THEMES.flat_map do |theme|
        metric_blocks = conditions[theme] || {}
        metric_blocks.map do |metric_name, metric_block|
          build_entry(
            theme,
            metric_name,
            metric_block,
            metrics_meta[metric_name] || {}
          )
        end
      end
    end

    def build_entry(theme, metric_name, metric_block, metric_meta)
      rules         = Array(metric_block[:any])
      matched_rule  = metric_meta[:matched_rule]
      current_value = metric_meta[:current_value]
      field_type    = rules.first&.dig(:field_type)&.to_sym
      override      = display_override_for(field_type)

      state, indicator, focus_rule = resolve_state(matched_rule, rules, current_value)

      # SLA-deadline bundle (value timestamp + elapsed_seconds + basis).
      display_value     = override.fetch(:value)           { current_value }
      display_unit      = override.fetch(:unit)            { focus_rule ? normalize_unit(focus_rule) : nil }
      display_threshold = focus_rule ? resolve_display_threshold(focus_rule, override) : nil
      policy_points     = focus_rule ? focus_rule[:score].to_i : nil

      # When the value we render is a timestamp (SLA override case), it's
      # not a comparable scalar -- deviation is computed against the
      # underlying elapsed_seconds the builder also exposed. Without that
      # the value itself is the deviation basis. Boolean values pass
      # through unchanged (true/false in the API contract); deviation
      # collapses to nil for them since true - false isn't meaningful.
      deviation_basis = override.fetch(:elapsed_seconds) { display_value }

      {
        attribute:            theme.to_s,
        sub_attribute:        metric_name.to_s,
        value:                display_value,
        deviation:            compute_deviation(deviation_basis, display_threshold),
        unit:                 display_unit,
        deviation_indicator:  indicator,
        xla_policy_threshold: display_threshold,
        xla_policy_points:    policy_points,
        sub_attribute_state:  state
      }
    end

    # Resolves the state machine for a single metric. Returns
    # `[state, indicator, focus_rule]` where `focus_rule` is the rule whose
    # threshold / score / unit populate the public fields of the response.
    #
    # Scoring (`XlaScoreComputationService`) uses first-match-wins on the
    # policy's rule order, so `matched_rule` can be a reward tier while a
    # later deduction tier is still approaching (e.g. reopen count inside a
    # "<= N is good" band but within AT_RISK_RATIO of ">= M deduct"). We
    # therefore derive nearest deduction/reward tiers first, let an active
    # entity's imminent deduction override a matched reward for display, and
    # keep a matched breach authoritative.
    def resolve_state(matched_rule, rules, current_value)
      deduction_rule = nearest_rule(rules, current_value, sign: :negative)
      reward_rule    = nearest_rule(rules, current_value, sign: :positive)

      matched_triple = resolve_state_from_matched_rule(matched_rule, deduction_rule, current_value)
      return matched_triple if matched_triple

      resolve_state_without_matched_score(deduction_rule, reward_rule, current_value)
    end

    def resolve_state_from_matched_rule(matched_rule, deduction_rule, current_value)
      return if matched_rule.blank?

      matched_rule_score = matched_rule[:score].to_i
      return [STATE_BREACHED, INDICATOR_BREACHED, matched_rule] if matched_rule_score.negative?

      return [STATE_AT_RISK, INDICATOR_STABLE, deduction_rule] if matched_reward_overridden_by_at_risk_deduction?(
        deduction_rule, current_value
      )

      return [STATE_BONUS, INDICATOR_BONUS, matched_rule] if matched_rule_score.positive?

      nil
    end

    def matched_reward_overridden_by_at_risk_deduction?(deduction_rule, current_value)
      entity_active && deduction_rule && at_risk?(current_value, deduction_rule)
    end

    def resolve_state_without_matched_score(deduction_rule, reward_rule, current_value)
      return [STATE_STABLE, INDICATOR_STABLE, reward_rule || deduction_rule] unless entity_active

      resolve_state_active_without_matched_score(deduction_rule, reward_rule, current_value)
    end

    def resolve_state_active_without_matched_score(deduction_rule, reward_rule, current_value)
      return [STATE_AT_RISK, INDICATOR_STABLE, deduction_rule] if deduction_at_risk?(deduction_rule, current_value)
      return [STATE_STABLE, INDICATOR_STABLE, deduction_rule] if deduction_rule
      return [STATE_BONUS_ELIGIBLE, INDICATOR_STABLE, reward_rule] if reward_rule

      [STATE_STABLE, INDICATOR_STABLE, nil]
    end

    def deduction_at_risk?(deduction_rule, current_value)
      deduction_rule && at_risk?(current_value, deduction_rule)
    end

    # Look up the per-field display override the metrics builder may have
    # produced. Lives at `meta[:protips_display_overrides][field_type]`.
    def display_override_for(field_type)
      meta.dig(:protips_display_overrides, field_type) || {}
    end

    def resolve_display_threshold(rule, override)
      return normalize_threshold(rule) if override.blank?

      basis            = override[:threshold_basis]
      rule_auth_value  = rule[:value]
      return rule_auth_value unless basis.is_a?(Numeric) && rule_auth_value.is_a?(Numeric)

      ((rule_auth_value.to_f * basis) / 100)
    end

    # Picks the rule whose threshold is closest to current_value in the
    # direction the rule fires, restricted to candidates of the requested
    # sign (positive = reward, negative = deduction).
    #
    # Why current_value rather than the simpler "smallest score magnitude":
    # score magnitude only correlates with proximity for monotone policies
    # (-90, -60, -10 with thresholds 200%, 150%, 100%). Authoring variants
    # (different step sizes, same operator) would mis-pick under the magnitude
    # heuristic and surface the wrong threshold/state to the agent. Going
    # off the actual approaching distance keeps the protip correct for any
    # rule arrangement (including reward tiers that use less_than).
    #
    # Falls back to worst |score| when current_value is non-numeric or no
    # tier still has positive approaching distance (see `approaching_distance`).
    def nearest_rule(rules, current_value, sign:)
      signed = rules_matching_score_sign(rules, sign)
      return nil if signed.empty?
      return signed.first unless current_value.is_a?(Numeric)

      pairs = positive_distance_pairs(signed, current_value)
      return worst_abs_score_rule(signed) if pairs.empty?

      pairs.min_by(&:first).last
    end

    def rules_matching_score_sign(rules, sign)
      rules.select { |policy_rule| rule_matches_score_sign?(policy_rule, sign) }
    end

    def rule_matches_score_sign?(policy_rule, sign)
      rule_score = policy_rule[:score].to_i
      (sign == :positive) ? rule_score.positive? : rule_score.negative?
    end

    def positive_distance_pairs(signed_rules, current_value)
      signed_rules.filter_map { |policy_rule| distance_pair_for_rule(policy_rule, current_value) }
    end

    def distance_pair_for_rule(policy_rule, current_value)
      threshold = normalize_threshold(policy_rule)
      return nil unless threshold.is_a?(Numeric)

      dist = approaching_distance(current_value, policy_rule, threshold)
      return nil if dist.nil? || dist.negative?

      [dist, policy_rule]
    end

    def worst_abs_score_rule(rules)
      rules.max_by { |pr| pr[:score].to_i.abs }
    end

    def approaching_distance(current_value, rule, threshold)
      case ::XlaScore::OPERATOR_ALIASES.fetch(rule[:operator].to_s, rule[:operator].to_s)
      when 'greater_than', 'greater_than_or_eql'
        threshold - current_value
      when 'less_than', 'less_than_or_eql'
        current_value - threshold
      when 'is', 'equals'
        (current_value - threshold).abs
      end
    end

    def at_risk?(current_value, rule)
      return false unless current_value.is_a?(Numeric)

      threshold = normalize_threshold(rule)
      return false unless threshold.is_a?(Numeric)

      case ::XlaScore::OPERATOR_ALIASES.fetch(rule[:operator].to_s, rule[:operator].to_s)
      when 'greater_than', 'greater_than_or_eql'
        threshold.positive? && current_value >= (threshold * AT_RISK_RATIO)
      when 'is', 'equals'
        band = (threshold * (1 - AT_RISK_RATIO))
        threshold.positive? && (current_value - threshold).abs <= band
      else
        false
      end
    end

    # Time-unit rule values are authored in human units (minutes, hours,
    # days) but the entity metrics are always in seconds, so we normalize
    # the rule threshold to seconds for a meaningful comparison. Non-time
    # units (count, boolean, percentage, ...) pass through unchanged.
    def normalize_threshold(rule)
      raw_value = rule[:value]
      unit      = rule[:unit].to_s
      return raw_value unless ::XlaScore::TIME_UNITS.include?(unit)

      raw_value.to_i.public_send(unit).to_i
    end

    def normalize_unit(rule)
      unit = rule[:unit].to_s
      return nil if unit.empty?

      ::XlaScore::TIME_UNITS.include?(unit) ? 'seconds' : unit
    end

    # Magnitude of distance between current and threshold. The sign of
    # `current - threshold` only carried "above vs below" info, which is
    # already conveyed by sub_attribute_state + the rule's operator. The
    # API contract is cleaner with a single positive "how far apart" value;
    # the panel renders meaning ("X past target", "X remaining") from the
    # state field.
    def compute_deviation(current_value, threshold)
      return nil if current_value.nil? || threshold.nil?
      return nil unless current_value.is_a?(Numeric) && threshold.is_a?(Numeric)

      (current_value - threshold).abs
    end

    # Curates the ordered, capped pro-tip pointer list from `entries`.
    def build_protips(entries)
      protip_rows = (0...entries.length).filter_map do |entry_idx|
        metric_row = entries[entry_idx]
        next unless protip_candidate?(metric_row)

        [metric_row, entry_idx]
      end

      sorted_rows = protip_rows.sort_by do |(metric_row, original_idx)|
        deviation = metric_row[:deviation]
        deviation_sort_key = deviation.nil? ? Float::INFINITY : deviation.to_f
        [
          PROTIP_STATE_PRIORITY.fetch(metric_row[:sub_attribute_state], 99),
          -metric_row[:xla_policy_points].to_i.abs,
          deviation_sort_key,
          original_idx
        ]
      end

      sorted_rows.first(MAX_PROTIPS).map.with_index(1) do |(metric_row, _), position|
        { sub_attribute: metric_row[:sub_attribute], position: position }
      end
    end

    def protip_candidate?(metric_row)
      PROTIP_STATE_PRIORITY.key?(metric_row[:sub_attribute_state])
    end
  end
end
