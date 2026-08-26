# frozen_string_literal: true

module ServiceObjects
  module Catalog
    class FetchRootLevelCategoriesService

      def self.call(scoper:, sort_order:, applicable_to_workspace_id: nil, visibility: nil)
        new(scoper, sort_order, applicable_to_workspace_id, visibility).call
      end

      def initialize(scoper, sort_order, applicable_to_workspace_id, visibility)
        @scoper = scoper
        @current_sort_order = sort_order
        @applicable_to_workspace_id = applicable_to_workspace_id
        @visibility = visibility
      end

      def call
        sorted_parent_categories = if @applicable_to_workspace_id.present?
          find_root_categories_with_applicable_to_workspace_id
        else
          sort_parent_categories(@scoper.categories_at_depth_level(0))
        end
        return [] if sorted_parent_categories.blank?
        ::Catalog::CategoryBlueprint.render_as_hash(
          sorted_parent_categories,
          view: :category_with_hierarchy
        )
      end

      def fetch_root_level_categories
        sort_parent_categories(@scoper.categories_at_depth_level(0))
      end

      private

      def sort_parent_categories(categories)
        categories.sorted_by_order(@current_sort_order)
      end

      def find_root_categories_with_applicable_to_workspace_id
        @scoper.categories_at_depth_level(0).sorted_by_order(@current_sort_order).select do |cat|
          cat.catalog_items.accessible_to_client(@applicable_to_workspace_id).exists? || cat.descendants.client_applicable(@applicable_to_workspace_id, @visibility).exists?
        end
      end
    end
  end
end
