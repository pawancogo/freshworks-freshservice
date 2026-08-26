# frozen_string_literal: true

module StatusPage
  module ModuleMappings
    # Base service class for cleaning up module mappings.
    # Subclasses should implement `module_type_value` and `nullify_refs` methods.
    class CleanupService < ::ApplicationService
      BATCH_SIZE = 300

      # @param status_page_id [Integer, nil] - for status page deletion (uses callbacks)
      # If nil = account-wide cleanup (direct delete + bulk update)
      # Refactor this to split into account level and status page level cleanup services.
      def initialize(status_page_id: nil)
        @status_page_id = status_page_id
      end

      def call
        if status_page_id
          # Status page deletion - use destroy for callbacks to handle status_page_ref_id
          cleanup_for_status_page
        else
          # Account cleanup - direct delete + bulk update for performance
          cleanup_for_account
        end
      end

      private

      attr_reader :status_page_id

      # To be implemented by subclasses
      def module_type_value
        raise NotImplementedError
      end

      # To be implemented by subclasses
      def nullify_refs(module_ids)
        raise NotImplementedError
      end

      def base_scope
        scope = ModuleMapping.where(module_type: module_type_value)
        scope = scope.where(status_page_id: status_page_id) if status_page_id
        scope
      end

      # Status page deletion: Let callbacks handle status_page_ref_id
      # Since each ticket can have incident on other status pages, we need to update status_page_ref_id accordingly.
      # TODO: After the status_page_ref_id dependency is removed, we can directly call delete_all on the base_scope
      def cleanup_for_status_page
        base_scope.find_each(batch_size: BATCH_SIZE, &:destroy)
      end

      # Account cleanup: Direct delete on mappings table
      # Process per batch to avoid memory issues with large datasets
      # Note: Tickets use individual updates to trigger callbacks (central push, ES reindex)
      # Maintenance windows use bulk update_all for performance
      def cleanup_for_account
        base_scope.in_batches(of: BATCH_SIZE) do |batch|
          module_ids = batch.pluck(:module_id)
          batch.delete_all
          nullify_refs(module_ids) if module_ids.present?
        end
      end
    end
  end
end
