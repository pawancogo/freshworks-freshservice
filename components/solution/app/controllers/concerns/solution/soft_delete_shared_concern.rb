# frozen_string_literal: true

module Solution
  module SoftDeleteSharedConcern
    extend ActiveSupport::Concern

    private

    # Check if soft delete feature is enabled
    def check_soft_delete_feature
      render_request_error(:require_feature, 403, feature: 'er_solution_soft_delete') unless current_account.er_solution_soft_delete?
    end

    # Get the base scope for items (used to query deleted items by chaining .only_deleted)
    # Returns the default scope for the model, which can then be filtered to get deleted items
    # Infers scope from controller name, can be overridden if needed
    def base_items_scope
      case controller_name
      when 'articles_v2'
        current_account.solution_articles
      when 'folders_v2'
        current_account.folders
      when 'categories_v2'
        current_account.solution_categories
      else
        raise NotImplementedError, "#{self.class.name} must implement base_items_scope"
      end
    end
  end
end
