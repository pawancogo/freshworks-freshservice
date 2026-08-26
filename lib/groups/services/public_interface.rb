# frozen_string_literal: true
module Groups
  module Services
    class PublicInterface
      def agent_groups_name_by_id(workspace: Workspace)
        workspace.bound_identifier.groups_from_cache.each_with_object({}) do |group, agent_group_hash|
          agent_group_hash[group.id] = CGI.unescapeHTML(group.name)
        end
      end

      def requester_groups_name_by_id
        WorkspaceStrategies::Helpers::RequesterGroup.fetch(:filter_component_choices)
      end
    end
  end
end
