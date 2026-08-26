# frozen_string_literal: true

module Problem
  module Formserv
    class FormservDataFetcher
      def fetch(form_scope:, workspace_id: nil)
        form = resolve_form(form_scope, workspace_id)
        return nil unless form

        form.fields
      end

      private

      def resolve_form(form_scope, workspace_id)
        if form_scope == "global"
          Account.current.global_problem_form
        else
          workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i]
          workspace&.workspace_problem_form
        end
      end
    end
  end
end
