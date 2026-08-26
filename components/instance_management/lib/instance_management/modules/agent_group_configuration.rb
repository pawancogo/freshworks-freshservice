# frozen_string_literal: true

module InstanceManagement
  module Modules
    class AgentGroupConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Workspace.current.groups.includes(%i[business_calendar agent_groups])
      end

      def find_config_by_api_name(api_name, workspace = Workspace.current)
        Account.current.groups.find_by(api_name: api_name)
      end

      def export(model)
        GroupBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(group, api_name, model_hash, import_options = {})
        api_name = api_name + '_' + Workspace.current.api_name if workspace_config_migration? # WS-Tools: Need to revalidate on microservice logic
        group ||= scoper.new(api_name: api_name)
        model_hash[:business_calendar_id] = resolve(:BusinessCalendarConfiguration, model_hash.delete(:business_calendar), save_partially_completed: true)
        model_hash[:escalate_to] = resolve(:UserConfiguration, model_hash.delete(:escalate_to))
        transform_agent_groups(group, model_hash)
        group.assign_attributes(model_hash)
        group.name = Workspace.current.name + '-' + model_hash[:name] if workspace_config_migration?
        group.save!
        import_result(:completed, group)
      end

      private

      def transform_agent_groups(group, model_hash)
        agent_group_mappings = model_hash.delete(:agent_groups)

        agent_group_hash = group.new_record? ? {} : group.agent_groups.map { |ag| [ag.user_id, ag.id] }.to_h
        agent_groups_attributes = []
        agent_group_mappings.each do |agent_group|
          user_id = resolve(:UserConfiguration, agent_group.delete(:user_api_name), { save_partially_completed: true, no_retry: true })
          next unless user_id
          agent_group[:id] = agent_group_hash[user_id]
          agent_group[:user_id] = user_id
          agent_group[:workspace_id] = Workspace.current.display_id
          agent_groups_attributes << agent_group
        end

        user_ids = agent_groups_attributes.map { |agent_group| agent_group[:user_id] }.compact

        group.agent_groups.each do |agent_group|
          next if user_ids.include?(agent_group.user_id)
          agent_groups_attributes << { id: agent_group.id, group_id: agent_group.group_id, user_id: agent_group.user_id, _destroy: true }
        end

        model_hash[:agent_groups_attributes] = agent_groups_attributes
      end

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/agent_groups/#{model.id}/edit"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/agent_groups"
      end
    end
  end
end
