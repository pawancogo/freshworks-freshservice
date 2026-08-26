# frozen_string_literal: true

module RiskProfiles
  class ScoreCalculationService
    include Itil::LookupMethods
    attr_reader :entity_hash, :risk_profile, :score, :risk_score_details

    def initialize(entity_hash:, risk_profile:)
      @entity_hash = entity_hash
      @risk_profile = risk_profile
      @score = 0.0
      @risk_score_details = []
      validate!
    end

    def call
      return self if profile_field_conditions.empty?

      factors = compute_factors
      @score = calculate_overall_score
      @risk_score_details = build_sorted_details(factors)
      self
    end

    private

    def compute_factors
      @numerator = 0.0
      @denominator = 0.0
      factors = []

      profile_field_conditions.each do |field_name, _field_config|
        factor = evaluate_field(field_name)
        factors << factor if factor
      end

      factors.each do |factor|
        factor[:score] = @denominator.zero? ? 0.0 : (factor[:weighted_score] / @denominator)
        factor.delete(:weighted_score)
      end
      factors
    end

    def evaluate_field(field_name)
      weight = profile_weightage_distribution[field_name].to_i
      matching_score, matched_condition = get_matching_score_for_field(
        entity_hash.with_indifferent_access, profile_field_conditions[field_name]
      )
      max_score = get_max_score_for_field(profile_field_conditions[field_name]).to_f

      @numerator += weight * matching_score.to_f
      @denominator += weight * max_score

      return nil unless matched_condition

      enriched_condition = enrich_condition_with_profile_data(field_name, matched_condition)
      { conditions: enriched_condition, weighted_score: weight * matching_score.to_f }
    end

    def calculate_overall_score
      @denominator.zero? ? 0.0 : (@numerator / @denominator)
    end

    def build_sorted_details(factors)
      factors
        .sort_by { |f| -f[:score] }
        .flat_map { |f| f[:conditions] }
    end

    def profile_field_conditions
      @profile_field_conditions ||= risk_profile.field_conditions
    end

    def profile_weightage_distribution
      @profile_weightage_distribution ||= risk_profile.weightage_distribution
    end

    def get_matching_score_for_field(entity, field_condition)
      return [0, nil] unless field_condition

      condition_groups = field_condition['condition_groups'] || []
      return [0, nil] if condition_groups.empty?

      # Sort condition groups by score (highest first) for evaluation order
      sorted_groups = condition_groups.sort_by { |group| -(group['score'].to_i) }

      # Find first matching condition group
      sorted_groups.each do |group|
        return [group['score'].to_i, group['conditions']] if evaluate_condition_group(entity, group)
      end

      [0, nil]
    end

    def get_max_score_for_field(field_condition)
      return 0 unless field_condition

      condition_groups = field_condition['condition_groups'] || []
      return 0 if condition_groups.empty?

      condition_groups.map { |group| group['score'].to_i }.max || 0
    end

    def evaluate_condition_group(entity, group)
      match_type = group['match_type'] || 'any'
      conditions = group['conditions'] || []

      case match_type
      when 'all'
        conditions.all? { |condition| evaluate_condition(entity, condition) }
      when 'any'
        conditions.any? { |condition| evaluate_condition(entity, condition) }
      else
        false
      end
    end

    def evaluate_condition(entity, condition)
      parsed_condition = parse_date_condition(condition)
      match_type = condition['match_type'] || 'any'

      Va::HashBasedNestedConditionEvaluator.new(entity, match_type.to_sym).process_block([parsed_condition])

    end

    def parse_date_condition(condition)
      return condition unless ['is_in_the_range'].include?(condition['operator'])

      condition.dup.tap do |parsed|
        parsed['value'] = parsed['value'].map(&:to_date) if parsed['value'].is_a?(Array)
      end
    end

    ENRICHABLE_FIELDS = %i[department_id group_id owner_id requester_id].freeze
    SUPPORTED_OPERATORS = %w[is is_not includes does_not_include].freeze

    def enrich_condition_with_profile_data(field_name, conditions)
      return conditions unless enrichable_field?(field_name, conditions.dig(0, :operator))

      conditions.each do |condition|
        values = Array(condition[:value])
        condition[:value_hash] = resolve_value_hash(field_name, values)&.stringify_keys
      end
      conditions
    end

    def enrichable_field?(field_name, operator)
      (ENRICHABLE_FIELDS.include?(field_name.to_sym) || lookup_field?(field_name)) && SUPPORTED_OPERATORS.include?(operator)
    end

    def lookup_field?(field_name)
      risk_profile_workspace.memoized_change_lookup_fields.key?(field_name) ||
        risk_profile_workspace.memoized_change_multi_lookup_fields.key?(field_name)
    end

    def resolve_value_hash(field_name, values)
      int_values = values.map(&:to_i)
      case field_name.to_sym
      when :department_id then resolve_departments(int_values)
      when :group_id      then resolve_from_cache(int_values, groups_hash)
      when :owner_id      then resolve_from_cache(int_values, agents_hash)
      when :requester_id  then resolve_requesters(int_values)
      else                     resolve_lookup_values(field_name, int_values)
      end
    end

    def resolve_departments(ids)
      Account.current.departments.where(id: ids).pluck(:id, :name).to_h
    end

    def resolve_requesters(ids)
      Account.current.users.where(id: ids).pluck(:id, :name).to_h
    end

    def resolve_from_cache(ids, cache_hash)
      ids.each_with_object({}) { |id, h| h[id] = cache_hash[id] if cache_hash.key?(id) }
    end

    def resolve_lookup_values(field_name, ids)
      enrich_lookup_field_values(field_name, ids).to_h { |item| [item[:id], item[:value]] }
    end

    def enrich_lookup_field_values(field_name, values)
      field = risk_profile_workspace.memoized_change_lookup_fields[field_name] || risk_profile_workspace.memoized_change_multi_lookup_fields[field_name]
      lookup_field_values(field, values, true)
    end

    def agents_hash
      @agents_hash ||= Account.current.agents_from_cache.to_h { |a| [a.user_id, a.user.name] }
    end

    def groups_hash
      @groups_hash ||= Account.current.groups_from_cache.to_h { |g| [g.id, g.name] }
    end

    def risk_profile_workspace
      @risk_profile_workspace ||= risk_profile.workspace
    end

    def validate!
      raise ArgumentError, 'Entity cannot be nil' if entity_hash.nil?
      raise ArgumentError, 'Risk profile cannot be nil' if risk_profile.nil?
    end
  end
end
