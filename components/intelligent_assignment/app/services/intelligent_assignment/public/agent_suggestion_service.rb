# frozen_string_literal: true

module IntelligentAssignment
  module Public
    class AgentSuggestionService < ::IntelligentAssignment::AgentSuggestService
      attr_reader :workspace, :entity, :skip_suggestion_update, :blueprint, :suggestion_update_service, :filters, :sync_status_service

      def initialize(workspace:, entity:, skip_suggestion_update: false, blueprint:, suggestion_update_service:, filters:, sync_status_service: IntelligentAssignment::Public::SyncStatusService, options: {})
        super(workspace: workspace, entity: entity, preview: false, blueprint: blueprint, filters: filters, options: options)
        @skip_suggestion_update = skip_suggestion_update
        @suggestion_update_service = suggestion_update_service
        @sync_status_service = sync_status_service
      end

      def call
        validation_failed_response = validate_before_suggestion
        return validation_failed_response if validation_failed_response.present?
        result = super
        handle_suggestion_response(result)
      end

      private

      def validate_before_suggestion
        return validation_failed_response(:sync_in_progress) if sync_status_service.call(entity.account_id)
        return validation_failed_response(:no_active_policy_present) unless active_policies_present?
        nil
      end

      def update_suggestion_response(policy_id, suggestion_applied)
        suggestion_update_service.call(entity: entity, policy_id: policy_id, suggestion_applied: suggestion_applied, skip_suggestion_update: skip_suggestion_update)
      end

      def handle_suggestion_response(result)
        response = {}
        case result[:status]
        when :suggestion_response
          suggestion_applied = result.dig(:response, :agent_id).present?
          update_suggestion_response(result[:policy_id], suggestion_applied)
          response = result[:response]
          response[:suggestion_state] = (suggestion_applied ? :suggestion_applied : :suggestion_not_received)
        when :no_matching_policy
          response = { suggestion_state: :no_matching_policy}
        when :no_response
          response = { suggestion_state: :no_response }
        end
        response
      end

      def active_policies_present?
        workspace.assignment_policies.active.any?
      end

      def validation_failed_response(key)
        { suggestion_state: key }
      end
    end
  end
end
