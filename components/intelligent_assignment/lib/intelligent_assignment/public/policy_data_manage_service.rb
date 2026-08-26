# frozen_string_literal: true

module IntelligentAssignment
  module Public
    class PolicyDataManageService
      class << self
        def execute(operation:, account:)
          case operation
          when 'create'
            handle_create(account)
          when 'delete'
            handle_delete(account)
          else
            raise ArgumentError, "Unknown operation: #{operation.inspect}"
          end
        end

        private

        def handle_create(account)
          return if Current.workspace_creation_seeding
          account.workspaces_from_cache.each do |workspace|
            next if workspace.global_workspace?
            template_type = Workspace::TEMPLATE_TYPE_BY_ID[workspace.template_type]
            Seeds::Workspace::Itsm::AssignmentPolicies.new(workspace_id: workspace.display_id).safe_send("seed_#{template_type}_workspace_assignment_policies", template_type)
          end
        end

        def handle_delete(account)
          account.assignment_policies.destroy_all
        end
      end
    end
  end
end
