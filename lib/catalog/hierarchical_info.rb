# frozen_string_literal: true

module Catalog
  module HierarchicalInfo
    include Catalog::CategoryConfigHelper

    private

    def catagory_info_with_hierarchy(category_id = nil)
      category_hierarchy_info = {}
      category_hierarchy_info[:categories] = category_hierarchy_info_from_cache
      category_hierarchy_info[:meta_info] = get_meta_info(category_id) if category_id
      category_hierarchy_info
    end

    def load_parent_level
      return if params[:catalog_category][:parent_id].blank?
      raise ActiveRecord::RecordNotFound unless parent_category
      params[:catalog_category][:ancestry] = [parent_category.ancestry, parent_category.id].compact.join("/").presence
      params[:catalog_category].delete(:parent_id)
    end

    def parent_category
      scoper.find_by(id: params[:catalog_category][:parent_id])
    end

    def fetch_children(category_id, page, per_page, applicable_to_workspace_id, visibility)
      ServiceObjects::Catalog::FetchCategoryChildrenService.call(
        category_id: params[:id],
        scoper: scoper,
        page: page,
        per_page: per_page,
        is_non_admin_portal: false,
        is_native_mobile: is_native_mobile?,
        applicable_to_workspace_id: applicable_to_workspace_id,
        visibility: visibility
      )
    end

    def accessible_categories(hierarchy_level = 0)
      scoper.where(ancestry_depth: hierarchy_level).includes(:category_hierarchy)
    end

    def hierarchy_info_cache
      info = catagory_info_with_hierarchy
      Array(info.is_a?(Hash) ? info[:categories] : info).index_by { |h| h[:id] }
    end

    def category_hierarchy_enabled?
      Account.current.itsm_category_hierarchy?
    end

    def required_categories_in_hierarchy?
      params[:category_hierarchy].to_s.to_bool
    end

    def get_meta_info(category_id)
      meta_info = {}
      category = scoper.find_by(id: category_id)
      return meta_info unless category
      meta_info[:id] = category.id
      meta_info[:name] = category.name
      meta_info[:sub_category_level] = category.find_category_depth
      meta_info[:category_portal_customization_enabled] = !!Account.current.portal_category_customization_enabled?
      meta_info[:support_portal_v1] = !Account.current.support_v2?
      meta_info
    end

    def category_destroy
      if should_show_category_hierarchy?
        ServiceObjects::Catalog::DeleteCategoryService.call(current_category: @category, current_user: current_user)
      else
        @category.destroy
      end
    end

    def check_if_item_exists?
      if @category.catalog_items.active.present?
        message = I18n.t('catalog.category.parent_category_cant_deletion_message')
        render json: { errors: [message] }, status: :unprocessable_entity and return
      elsif @category.item_exists_in_sub_level?
        message = I18n.t('catalog.category.sub_category_cant_deletion_message')
        render json: { errors: [message] }, status: :unprocessable_entity and return
      end
    end
  end
end
