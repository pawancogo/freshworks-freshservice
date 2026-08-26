# frozen_string_literal: true

module StatusPage
  module Maintenance
    # Service for cleaning up maintenance window module mappings
    class CleanupService < ModuleMappings::CleanupService
      private

      def module_type_value
        Constants::MODULE_TYPES['Itil::ChangeWindow'.to_sym]
      end

      # module_ids are change_window ids
      # Intentionally using `update_all` as we don't need callbacks to be executed.
      def nullify_refs(change_window_ids)
        current_account.change_windows
          .where(id: change_window_ids)
          .update_all(status_page_ref_id: nil)
      end
    end
  end
end
