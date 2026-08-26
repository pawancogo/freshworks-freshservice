# frozen_string_literal: true

module RiskProfiles
  module RiskProfiles
    class SaveDraftService
      attr_reader :risk_profile, :delegator

      def initialize(risk_profile:, delegator:)
        @risk_profile = risk_profile
        @delegator = delegator
      end

      def call
        if risk_profile.draft?
          update_existing_draft_risk_profile
        else
          save_as_draft_for_active_risk_profile
        end
      end

      private

      def update_existing_draft_risk_profile
        delegator.item = risk_profile
        return failure_response(delegator.errors) unless delegator.valid?
        call_update_service(risk_profile: risk_profile, delegator: delegator)
      end

      def save_as_draft_for_active_risk_profile
        existing_draft = risk_profile.draft_risk_profile
        if existing_draft
          update_existing_draft_profile(existing_draft)
        else
          build_draft
        end
      end

      def update_existing_draft_profile(profile)
        call_update_service(risk_profile: profile, delegator: delegator)
      end

      def build_draft
        draft_params = delegator.permitted_params.merge(status: :draft, published_risk_profile_id: risk_profile.id)
        draft_delegator = RiskProfileDelegator.new(
          action_name: :create,
          workspace: delegator.workspace,
          cname: delegator.cname,
          account_id: delegator.account_id,
          permitted_params: draft_params
        )
        call_create_service(workspace: delegator.workspace, delegator: draft_delegator)
      end

      def call_update_service(risk_profile:, delegator:)
        UpdateService.new(risk_profile: risk_profile, delegator: delegator).call
      end

      def call_create_service(workspace:, delegator:)
        CreateService.new(workspace: workspace, delegator: delegator).call
      end

      def failure_response(errors)
        { success: false, errors: errors }
      end
    end
  end
end
