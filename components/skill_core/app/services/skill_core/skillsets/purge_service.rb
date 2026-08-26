# frozen_string_literal: true

module SkillCore
  module Skillsets
    class PurgeService
      attr_reader :workspace_id, :account, :skillset_ids

      def initialize(account: ::Account.current, workspace_id:, skillset_ids:)
        @account = account
        @workspace_id = workspace_id
        @skillset_ids = skillset_ids
      end

      def call
        return if skillset_ids.blank?

        purge_skillsets
        cleanup_associations
      end

      private

      def purge_skillsets
        deleted_skillsets.each(&:destroy!)
      end

      def cleanup_associations
        cleanup_schema_less_tickets
      end

      def cleanup_schema_less_tickets
        # skillset explainability data is not cleared; it will be updated on new skill assignment
        workspace.schema_less_tickets.update_all_in_batches(
          { long_tc10: nil },
          { long_tc10: skillset_ids },
          { exec_method_name: { push_to_central_v2: nil }, exec_method_relation: 'ticket', exec_method_class: ::Helpdesk::Ticket, select: ['helpdesk_schema_less_tickets.id', 'ticket_id'] })
      end

      def deleted_skillsets
        @_deleted_skillsets ||= workspace.skillsets.where(id: skillset_ids)
      end

      def workspace
        @_workspace ||= account.workspaces.find_by(display_id: workspace_id)
      end
    end
  end
end
