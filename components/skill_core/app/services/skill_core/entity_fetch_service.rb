# frozen_string_literal: true

module SkillCore
  class EntityFetchService
    class << self
      def fetch_tickets(display_ids:, workspace: ::Workspace.current)
        load_tickets(display_ids: display_ids, workspace: workspace, apply_permission: false)
      end

      def fetch_permissible_tickets(display_ids:, workspace: ::Workspace.current, user: ::User.current)
        load_tickets(display_ids: display_ids, workspace: workspace, user: user, apply_permission: true)
      end

      private

      def load_tickets(display_ids:, workspace:, user: nil, apply_permission:)
        return [] if display_ids.blank?

        tickets = scoped_relation(workspace.tickets.visible, user, apply_permission).where(display_id: display_ids)

        tickets += scoped_relation(workspace.account.archived_tickets, user, apply_permission).where(display_id: display_ids, workspace_id: workspace.id) if workspace.account.ticket_archival?

        tickets
      end

      def scoped_relation(scope, user, apply_permission)
        return scope unless apply_permission

        scope.permissible(user)
      end
    end
  end
end
