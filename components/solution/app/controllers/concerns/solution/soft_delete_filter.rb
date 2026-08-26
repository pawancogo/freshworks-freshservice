# frozen_string_literal: true

module Solution
  module SoftDeleteFilter
    def self.trash_view?(params)
      params[:filter] == 'trash' && Account.current.er_solution_soft_delete?
    end

    private

    # Apply deleted filter based on params[:filter] or action
    # filter=trash -> only deleted records (Trash view)
    # action=bulk_restore -> only deleted records (restore flow reuses same scoper as delete)
    # no filter (default) -> only non-deleted records (via default_scope)
    def apply_deleted_filter(scope)
      return scope.only_deleted if params[:action] == 'bulk_restore' || SoftDeleteFilter.trash_view?(params)
      scope
    end

    # Apply sort by "Deleted on" (updated_at) when in trash view with sort params
    def apply_trash_sort(scope)
      return scope unless SoftDeleteFilter.trash_view?(params)
      dir = (params[:dir] == 'asc') ? 'asc' : 'desc'
      scope.reorder(updated_at: dir.to_sym)
    end
  end
end
