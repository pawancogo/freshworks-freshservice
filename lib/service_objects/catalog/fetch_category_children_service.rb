# frozen_string_literal: true
module ServiceObjects
  module Catalog
    class FetchCategoryChildrenService < ApplicationService
      include Cache::Memcache::Catalog::Category

      def self.call(category_id:, scoper:, page:, per_page:, is_non_admin_portal:, is_native_mobile:, applicable_to_workspace_id: [], visibility: nil)
        new(category_id, scoper, page, per_page, is_non_admin_portal, is_native_mobile, applicable_to_workspace_id, visibility).call
      end

      def initialize(category_id, scoper, page, per_page, is_non_admin_portal, is_native_mobile, applicable_to_workspace_id, visibility)
        @category_id = category_id
        @scoper = scoper
        @page = page if page.present?
        @per_page = per_page if per_page.present?
        @is_non_admin_portal = is_non_admin_portal
        @is_native_mobile = is_native_mobile
        @applicable_to_workspace_id = applicable_to_workspace_id
        @visibility = visibility
      end

      def call
        all_category_ids = []
        category = @scoper.find_by(id: @category_id)
        return [] unless category
        if admin_in_agent_portal?
          child_categories = fetch_admin_child_categories(category)
          return [] if child_categories.blank?
        else
          child_categories, all_category_ids = fetch_agent_requester_child_categories(category)
          return [] if child_categories.blank?
        end
        format_child_categories(child_categories, all_category_ids)
      end

      private

      def fetch_admin_child_categories(category)
        sort_order = category.category_hierarchy&.order
        children = category.children
        children = children.client_applicable(@applicable_to_workspace_id, @visibility) if @applicable_to_workspace_id.present?
        if @page.present? && @per_page.present?
          children.includes(:category_hierarchy).sorted_by_order(sort_order).paginate(page: @page, per_page: @per_page)
        else
          children.includes(:category_hierarchy).sorted_by_order(sort_order)
        end
      end

      def get_hierarchy_info(categories, all_category_ids)
        options = {}
        if @is_non_admin_portal
          fetch_non_admin_page_data(categories, all_category_ids, options)
        else
          fetch_admin_page_data(categories, all_category_ids, options)
        end
      end

      def fetch_admin_page_data(categories, all_category_ids, options)
        ::Catalog::CategoryBlueprint.render_as_hash(categories, view: :category_with_hierarchy)
      end

      def fetch_non_admin_page_data(categories, all_category_ids, options)
        if translations_supported?
          options[:translate] = true
          set_request_locale
          options[:translation_contexts] = ::Catalog::Category.preload_category_translations(categories)
        end
        options[:view] = :support
        options[:parent_ids] = all_category_ids
        ::Catalog::CategoryBlueprint.render_as_json(categories, options)
      end

      def set_request_locale
        I18n.locale = ::User.current&.language || ::Account.current&.language || I18n.default_locale
      end

      def build_paginate_info(child_category_info, categories)
        {
          data: child_category_info,
          meta: {
          show_more: categories.next_page.present?,
          current_page: categories.current_page,
          next_page: categories.next_page,
          total_pages: categories.total_pages,
          total_entries: categories.total_entries,
          per_page: categories.per_page
          }
        }
      end

      def format_child_categories(sorted_child_categories, all_category_ids)
        if @page.present? && @per_page.present?
          child_category_info = get_hierarchy_info(sorted_child_categories, all_category_ids)
          build_paginate_info(child_category_info, sorted_child_categories)
        else
          sorted_child_categories
        end
      end

      # fetch_agent_requester_child_categories will give accessible children/accessible children's parent of current category
      # sample scenario
      # category id: 158. 158 has hierarchy 158 ->160 -> 161
      # direct case: user has accessibility for 160, it will be fetched by path ids.
      # if user has accessibility for 161.
      # path ids will give [158, 160, 161]. during fetch_child_visible_categories we will add depth as category.depth +1.
      # result will be 160 for both the cases

      def fetch_agent_requester_child_categories(category)
        all_descendants = fetch_all_descendants(category)
        return all_descendants if all_descendants.empty?
        all_descendants = all_descendants.client_applicable(@applicable_to_workspace_id, @visibility) if @applicable_to_workspace_id.present?
        all_accessible_sub_category_ids =
          all_descendants.each_with_object(Set.new) do |cat, ids|
            next if cat.ancestry.blank?
            cat.ancestry.split('/').each { |id| ids << id.to_i }
          end.to_a

        child_category_ids = all_descendants.map(&:path_ids).flatten.uniq
        [ fetch_child_visible_categories(child_category_ids, category), all_accessible_sub_category_ids ]
      end

      def fetch_all_descendants(category)
        category.descendants.includes(:category_hierarchy).visible.visible_categories(::User.current)
      end

      def fetch_child_visible_categories(all_category_ids, category)
        sort_order = category.category_hierarchy&.order
        if @page.present? && @per_page.present?
          @scoper
            .where(id: all_category_ids, ancestry_depth: category.depth + 1).sorted_by_order(sort_order).includes(:category_hierarchy).paginate(page: @page, per_page: @per_page)
        else
          @scoper
            .where(id: all_category_ids, ancestry_depth: category.depth + 1).sorted_by_order(sort_order).includes(:category_hierarchy)
        end
      end

      def admin_in_agent_portal?
        ::User.current.agent? && !@is_non_admin_portal
      end

      def translations_supported?
        !@is_native_mobile
      end
    end
  end
end
