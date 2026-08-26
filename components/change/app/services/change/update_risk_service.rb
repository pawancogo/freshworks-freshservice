# frozen_string_literal: true

module Change
  class UpdateRiskService
    def initialize(change:, workspace:, risk_score:)
      @change = change
      @workspace = workspace
      @floored_risk_score = risk_score&.floor
    end

    def call
      return unless @floored_risk_score
      @change.skip_workflow_execution = true
      risk_level = compute_risk_level
      return unless risk_level
      @change.risk_calculated_by_policy_computation = true
      @change.risk = risk_level
      @change.save!
    end

    def compute_risk_level
      thresholds = @workspace.change_risk_threshold
      thresholds.each do |risk_level, range|
        return risk_level.to_s.to_i if @floored_risk_score.between?(range[0], range[1])
      end
      nil
    end
  end
end
