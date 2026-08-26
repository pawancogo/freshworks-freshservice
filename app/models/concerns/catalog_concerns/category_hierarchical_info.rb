# frozen_string_literal: true
module CatalogConcerns
  module CategoryHierarchicalInfo
    extend ActiveSupport::Concern

    def update_hierarchical_info
      current_level = self
      update_previous_parent if saved_change_to_ancestry? && model_changes[:ancestry].first
      category_hierarchy_info = current_level.category_hierarchy || current_level.build_category_hierarchy
      category_hierarchy_info = current_level.get_current_catalog_info(category_hierarchy_info)
      update_hierarchical_val(category_hierarchy_info)
      parent_category = current_level.parent
      return unless parent_category
      return if parent_category.category_hierarchy&.has_sub_category
      parent_category.update_hierarchical_info
    end

    def update_previous_parent
      old_ancestry = model_changes[:ancestry].first
      old_parent_id = old_ancestry.to_s.split('/').last
      old_parent = Account.current.catalog_categories.find_by(id: old_parent_id) if old_parent_id.present? && old_parent_id.to_i != 0
      return unless old_parent
      old_parent_hierarchy = old_parent.category_hierarchy || old_parent.build_category_hierarchy
      old_parent_hierarchy.has_sub_category = old_parent.children.exists?
      update_hierarchical_val(old_parent_hierarchy)
    end

    def get_parent_id_from_ancestry
      return nil if ancestry.blank?
      parent_id = ancestry.split('/').last
      parent_id.present? ? parent_id.to_i : nil
    end

    def update_parent_hierarchy_on_destroy
      return unless parent
      hierarchy = parent.category_hierarchy || parent.build_category_hierarchy
      hierarchy.has_sub_category = parent.children.where.not(id: id).any?
      hierarchy.save!
    end

    def update_hierarchical_val(category_hierarchy_info)
      category_hierarchy_info.save!
      clear_catalog_hierarchy_cache
    end

    def get_current_catalog_info(category_hierarchy_info)
      category_hierarchy_info.has_sub_category = children.any?
      category_hierarchy_info.order = category_hierarchy_info.order || Catalog::Category::CATEGORY_SORT_ORDER[:az]
      category_hierarchy_info.workspace_id = workspace_id
      category_hierarchy_info
    end

    def find_category_depth
      category_max_depth = get_max_category_depth
      return category_max_depth if category_max_depth == 0
      (depth == 0) ? category_max_depth : (category_max_depth - depth)
    end

    def get_max_category_depth
      descendants.maximum(:ancestry_depth) || 0
    end

    def fetch_hierarchy_info
      slice('has_sub_category', 'order')
    end

    def item_exists_in_sub_level?
      category = scoper.find_by(id: id)
      Catalog::Item.where(category_id: category.descendant_ids).active.any?
    end

    def scoper
      if Workspace.current.display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        Account.current.catalog_categories
      else
        Workspace.current.catalog_categories
      end
    end
  end
end
