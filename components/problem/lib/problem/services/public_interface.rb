# frozen_string_literal: true
module Problem
  module Services
    class PublicInterface
      def problem_status_by_key(account: Account.current, find_by_key: :id, status_value:)
        account.problem_statuses.find_by(find_by_key => status_value)
      end

      def load_entity(entity_id:, entity_type: ::Itil::Problem, current_account: ::Account.current)
        current_account.problems.find_by(display_id: entity_id)
      end

      def all_problem_fields_from_cache(workspace: Workspace.current)
        workspace.all_problem_fields_from_cache
      end
    end
  end
end
