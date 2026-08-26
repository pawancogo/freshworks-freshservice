# frozen_string_literal: true

module Solution
  module DeleteRestoreConcern
    extend ActiveSupport::Concern
    include SoftDeleteSharedConcern

    included do
      before_action :check_soft_delete_feature, only: [:permanent_delete, :restore, :meta, :bulk_restore]
    end

    # Soft delete action (replaces destroy when feature flag is enabled)
    def destroy
      if current_account.er_solution_soft_delete?
        @item.soft_delete!(current_user)
        head :no_content
      else
        super
      end
    end

    # Permanently delete a soft-deleted item
    def permanent_delete
      deleted_item.permanent_delete!
      head :no_content
    end

    # Restore a soft-deleted item
    def restore
      if deleted_item.restore!
        render_restore_response
      else
        render_custom_errors(deleted_item)
      end
    end

    private

    # Load a soft-deleted item for restore/permanent delete actions
    # Override this method in controllers to specify the correct scope
    # Returns the deleted item
    def deleted_item
      @_deleted_item ||= base_items_scope.only_deleted.find(params[:id])
    end

    def render_restore_response
      head :ok
    end
  end
end
