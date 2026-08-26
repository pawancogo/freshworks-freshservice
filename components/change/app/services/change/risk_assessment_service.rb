# frozen_string_literal: true

module Change
  class RiskAssessmentService
    ITIL_TYPE = 'Itil::Change'

    attr_reader :change, :workspace, :matched_policy, :risk_score, :score_details

    def initialize(change, enqueued_at: nil)
      @change = change
      @workspace = change.workspace
      @enqueued_at = enqueued_at
      @matched_policy = nil
      @risk_score = nil
      @score_details = nil
    end

    def call
      find_matching_policy
      return invoke_basic_risk_awareness unless policy_or_score_present?
      build_score_details_snapshot
      compute_profile_score
      return if stale_computation?
      persist_score
      update_change_risk
    end

    private

    def policy_or_score_present?
      matched_policy || policy_previously_applied? || score_already_calculated?
    end

    def policy_previously_applied?
      change.schema_less_data&.risk_policy_id.present?
    end

    def score_already_calculated?
      change.schema_less_data&.risk_score.present?
    end

    def invoke_basic_risk_awareness
      Change::ServiceObjects::BasicRiskAwarenessService.new(change).call
    end

    def find_matching_policy
      @matched_policy = Policy::Policies::PolicyMatcherService.new(
        entity_hash: build_entity_hash,
        workspace: workspace,
        module_type: :change,
        policy_type: :risk_policy
      ).find_matching_policy
    end

    def build_entity_hash
      @entity_hash ||= Change::ChangeBlueprint.render_as_hash(change, view: :risk_entity)
        .merge(change.custom_field_values_for_api(ms_value: :id))
        .merge(change.custom_planning_field_hash.to_h { |f| [f[:name], f[:value]] }).stringify_keys
      @entity_hash
    end

    def compute_profile_score
      risk_profile = load_risk_profile
      return unless risk_profile
      calculate_profile_score(risk_profile)
      compute_overall_score
    end

    def load_risk_profile
      profile_id = matched_policy.risk_profile_id
      return unless profile_id
      Account.current.risk_profiles.find_by(id: profile_id)
    end

    def policy_risk_assessment_config
      matched_policy.risk_assessment_config
    end

    def risk_factor_weight(risk_factor_key)
      if matched_policy.highest_severity?
        policy_risk_assessment_config[risk_factor_key][:weight]
      else
        (policy_risk_assessment_config[risk_factor_key][:weight] / 100.0)
      end
    end

    def policy_weightage_distribution
      matched_policy.weightage_distribution
    end

    def build_score_details_snapshot
      sources = {}
      profile_config = policy_risk_assessment_config[:risk_profile]
      if policy_risk_assessment_config.dig(:risk_profile, :enabled)
        sources[:risk_profile] = {
          id: profile_config[:id],
          weight: risk_factor_weight(:risk_profile),
          score: nil,
          factors: nil
        }
      end

      @score_details = { sources: sources }
    end

    def calculate_profile_score(risk_profile)
      risk_profile_score_result = RiskProfiles::ScoreCalculationService.new(entity_hash: build_entity_hash, risk_profile: risk_profile).call
      score_details[:sources][:risk_profile][:score] = (risk_profile_score_result.score * score_details[:sources][:risk_profile][:weight]) * 100.0
      score_details[:sources][:risk_profile][:factors] = risk_profile_score_result.risk_score_details
    end

    def compute_overall_score
      return unless matched_policy.highest_severity?
      @risk_score = score_details[:sources][:risk_profile][:score]

    end

    def persist_score
      return if stale_computation?
      assign_risk_policy_application_context!
      record = find_or_build_schema_less_data
      score_details[:computed_risk] = compute_risk_level
      assign_score_attributes(record)
      record.save!
    end

    def stale_computation?
      @enqueued_at && @enqueued_at < change.updated_at.to_f
    end

    def assign_risk_policy_application_context!
      previous_risk = change.risk
      previous_risk_score = change.schema_less_data&.risk_score&.floor
      change.risk_policy_application_context = {
        previous_risk: previous_risk,
        previous_risk_score: previous_risk_score
      }
    end

    def find_or_build_schema_less_data
      change.schema_less_data || change.build_schema_less_data(
        account_id: Account.current.id,
        workspace_id: workspace.display_id,
        itil_type: ITIL_TYPE
      )
    end

    def compute_risk_level
      Change::UpdateRiskService.new(change: change, workspace: matched_policy.workspace, risk_score: risk_score).compute_risk_level
    end

    def assign_score_attributes(record)
      record.risk_score = risk_score
      record.risk_policy_id = matched_policy.id
      record.risk_profile_id = matched_policy.risk_profile_id
      record.score_details = score_details.to_json
    end

    def update_change_risk
      Change::UpdateRiskService.new(change: change, workspace: matched_policy.workspace, risk_score: risk_score).call
    end
  end
end
