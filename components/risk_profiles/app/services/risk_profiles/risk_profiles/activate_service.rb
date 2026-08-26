# frozen_string_literal: true

module RiskProfiles
  module RiskProfiles
    class ActivateService
      attr_reader :risk_profile, :delegator

      def initialize(risk_profile:, delegator:)
        @risk_profile = risk_profile
        @delegator = delegator
      end

      def call
        delegator.item = risk_profile
        return failure_response(delegator.errors) unless delegator.valid?

        if risk_profile.active?
          update_active_risk_profile
        elsif parent_profile.present?
          promote_draft_to_parent
        else
          promote_standalone_draft
        end
      end

      private

      def update_active_risk_profile
        call_update_service(risk_profile: risk_profile, delegator: delegator)
      end

      def promote_draft_to_parent
        parent = parent_profile
        result = nil
        ::RiskProfiles::RiskProfile.transaction do
          update_result = call_update_service(risk_profile: parent, delegator: delegator)
          destroy_result = update_result[:success] ? call_destroy_service(risk_profile: risk_profile, delegator: delegator) : nil

          if update_result[:success] && destroy_result[:success]
            result = { success: true, risk_profile: parent }
          else
            result = update_result[:success] ? destroy_result : update_result
            raise ActiveRecord::Rollback
          end
        end
        result
      end

      def promote_standalone_draft
        # Need a delegator that includes status: active so the update persists it
        update_params = delegator.permitted_params.merge(status: ::RiskProfiles::Public::Constants::RISK_PROFILE_STATUS[:active])
        update_delegator = RiskProfileDelegator.new(
          action_name: :update,
          workspace: delegator.workspace,
          cname: delegator.cname,
          account_id: delegator.account_id,
          record: risk_profile,
          permitted_params: update_params
        )
        call_update_service(risk_profile: risk_profile, delegator: update_delegator)
      end

      def call_update_service(risk_profile:, delegator:)
        UpdateService.new(risk_profile: risk_profile, delegator: delegator).call
      end

      def call_destroy_service(risk_profile:, delegator:)
        DestroyService.new(risk_profile: risk_profile, delegator: delegator).call
      end

      def parent_profile
        return nil if risk_profile.published_risk_profile_id.blank?
        @parent_profile ||= delegator.workspace.change_risk_profiles.find_by(id: risk_profile.published_risk_profile_id)
      end

      def failure_response(errors)
        { success: false, errors: errors }
      end
    end
  end
end
