# frozen_string_literal: true
module Problem
  module Public
    class FieldService
      def self.remove_due_by_field
        field = Workspace.current.problem_fields.detect { |f| f.field_type == 'default_due_by' }
        field.update!(deleted: true) if field
        clear_field_cache
      end

      private

      def self.clear_field_cache
        current_account.clear_problem_fields_from_cache
        # Workspace.current is always global here.
        Cache::Memcache::Workspace.clear_field_caches(account_id: current_account.id, entity: 'Itil::ProblemField', workspace_id: Workspace.current.display_id)
      end

      def self.current_account
        Account.current
      end
    end
  end
end
