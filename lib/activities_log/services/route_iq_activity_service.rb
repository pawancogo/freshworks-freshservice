# frozen_string_literal: true

module ActivitiesLog
  module Services
    class RouteIqActivityService
      attr_reader :activity, :transformer, :agent_activity
      attr_accessor :sub_contents, :agent_assign_activity
      def initialize(activity, sub_contents, agent_assign_activity, transformer: ActivitiesLog::Transformers::ActivityTransformer.new)
        @activity = activity
        @sub_contents = sub_contents
        @agent_activity = agent_assign_activity
        @transformer = transformer
      end

      def construct_route_iq_activity
        sub_contents << I18n.t('ticket_activities.assignment_policy_trigger_message')
        assinged_agent_changes = activity[:content].dig(:system_changes, :changes, :assigned_to_agent)
        policy_link = transformer.generate_link({type: :assignment_policy, id: assinged_agent_changes.dig(:policy_id), name: assinged_agent_changes.dig(:policy_name), workspace_id: assinged_agent_changes.dig(:workspace_id)})
        sub_contents << I18n.t('ticket_activities.agent_assign_via_assignment_policy', policy_name: policy_link)
        agent_activity_statement = assinged_agent_changes.dig(:id).nil? ? "#{agent_activity} #{I18n.t('ticket_activities.agent_assignment_via_route_iq_no_agent_found')}" : agent_activity
        sub_contents << agent_activity_statement
      end
    end
  end
end
