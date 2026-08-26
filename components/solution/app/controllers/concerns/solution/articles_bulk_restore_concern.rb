# frozen_string_literal: true

module Solution
  module ArticlesBulkRestoreConcern
    extend ActiveSupport::Concern
    include SoftDeleteSharedConcern

    included do
      before_action :validate_bulk_operation_limit, only: [:bulk_restore]
    end

    # Uses @items and @unprivileged_ids set by filter_restore_param_ids -> check_load_privilege(..., only_deleted: true).
    # Same permission flow as bulk_delete, with only_deleted scope and drafts_folder.only_deleted.
    def bulk_restore
      failed_ids = []

      @items.each do |item|
        begin
          item.restore!
        rescue => e
          Rails.logger.error("Failed to restore article #{item.id}: #{e.message}")
          failed_ids << item.id
        end
      end

      @restore_failed_count = failed_ids.size
      # Render response - same pattern as bulk_delete (controller defines render_bulk_restore_response)
      render_bulk_restore_response
    end

    private

    def validate_bulk_operation_limit
      return if @ids_from_params.length <= Solution::Constants::BULK_RESTORE_LIMIT

      render_base_error("Bulk operation limit exceeded. Maximum #{Solution::Constants::BULK_RESTORE_LIMIT} items allowed, but #{@ids_from_params.length} were provided.", 400)
    end
  end
end
