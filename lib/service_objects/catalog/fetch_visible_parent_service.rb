# frozen_string_literal: true
module ServiceObjects
  module Catalog
    class FetchVisibleParentService < ApplicationService
      include AccountAdditionalSettings::AdditionalSettings

      def self.call(include_draft:, category_id:, applicable_to_workspace_id:[], apply_portal_ws_scope: false)
        new(include_draft, category_id, applicable_to_workspace_id, apply_portal_ws_scope).call
      end

      def initialize(include_draft, category_id, applicable_to_workspace_id, apply_portal_ws_scope)
        @include_draft = include_draft
        @category_id = category_id
        @applicable_to_workspace_id = applicable_to_workspace_id
        @apply_portal_ws_scope = apply_portal_ws_scope
      end

      def call
        all_categories = @include_draft ? scoper.all_accessible_categories : scoper.visible
        accessible_categories = ::User.current ? all_categories.visible_categories(::User.current).order(category_sort_order_sql) : all_categories.order(category_sort_order_sql)
        accessible_categories = accessible_categories.client_applicable(@applicable_to_workspace_id) if @applicable_to_workspace_id.present?
        fetch_user_acessible_parent_categories(accessible_categories)
      end

      private

      def scoper
        scope = ::Account.current.catalog_categories_v2.includes(:category_hierarchy)
        scope = scope.from_portal_workspaces if @apply_portal_ws_scope
        scope
      end

      # below function will give result of parent categories
      # eg: if account has 1->2->3 (3 level categories)
      # current user has access to 3
      # categories should be shown hierarchical order  to access 3 if hierarchy enabled & acessing from agent/support v2
      # if all accessible category id are root, then we don't need further db load & return that info
      # if all accessible category ids have mixed of root and sub levels, then only root level alone should be given

      def fetch_user_acessible_parent_categories(categories)
        sorted_parent_categories_hash = {}
        return store_in_result_hash(categories, sorted_parent_categories_hash) if all_root_categories?(categories)
        accessible_category_ids = fetch_accessible_ancestry_categories(categories)
        return categories if accessible_category_ids.empty?
        fetch_root_in_all_accessible(accessible_category_ids, categories, sorted_parent_categories_hash)
      end

      def fetch_root_in_all_accessible(accessible_category_ids, categories, sorted_parent_categories_hash)
        all_level_category_ids = (accessible_category_ids + categories.map(&:id)).uniq
        sorted_categories = fetch_sorted_category(all_level_category_ids)
        selected_category = find_selected_category if @category_id && all_level_category_ids.include?(@category_id.to_i)
        sorted_parent_categories_hash = store_in_result_hash(sorted_categories, sorted_parent_categories_hash, selected_category)
        sorted_parent_categories_hash[:parent_ids] ||= accessible_category_ids
        sorted_parent_categories_hash
      end

      def fetch_accessible_ancestry_categories(categories)
        categories.each_with_object(Set.new) do |cat, ids|
          next if cat.ancestry.blank?
          cat.ancestry.split('/').each { |id| ids << id.to_i }
        end.to_a
      end

      def all_root_categories?(categories)
        categories.all? { |c| c.ancestry_depth.to_i == 0 }
      end

      def store_in_result_hash(sorted_categories, sorted_parent_categories_hash, selected_category = nil)
        sorted_parent_categories_hash[:categories] = sorted_categories
        sorted_parent_categories_hash[:selected_category] = selected_category || find_selected_category  if @category_id
        sorted_parent_categories_hash
      end

      def find_selected_category
        scoper.where(id: @category_id.to_i)
      end

      def fetch_sorted_category(all_category_ids)
        scoper
         .where(id: all_category_ids, ancestry_depth: 0)
         .order(category_sort_order_sql)
      end

      def category_sort_order_sql
        sort_order = get_catalog_category_sort_order(::Account.current)
        if sort_order == ::Catalog::Category::CATEGORY_SORT_ORDER[:az]
          Arel.sql('catalog_categories.name COLLATE utf8mb4_general_ci')
        else
          Arel.sql('global_position = 0, global_position ASC')
        end
      end
    end
  end
end
