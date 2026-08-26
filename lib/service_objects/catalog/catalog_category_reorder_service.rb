# frozen_string_literal: true

module ServiceObjects
  module Catalog
    class CatalogCategoryReorderService
      include Helpdesk::ReorderUtility
      include AccountAdditionalSettings::AdditionalSettings
      include Cache::Memcache::Catalog::Category

      def self.call(order_params:, scoper:, has_parent:, account:)
        new(order_params, scoper, has_parent, account).call
      end

      def initialize(order_params, scoper, has_parent, account)
        @order_params = order_params
        @scoper = scoper
        @has_parent = has_parent
        @current_account = account
      end

      def call
        order_by = @order_params[:order_by]
        return unless ::Catalog::Category::CATEGORY_SORT_ORDER.key?(order_by.to_sym)
        sort_categories(order_by)
      end

      private

      def set_sort_order_to_parent(parent, order_by)
        parent.category_hierarchy.update(order: order_by)
      end

      def sort_categories(order_by)
        ActiveRecord::Base.transaction do
          if @has_parent
            children = @scoper.children
            custom_reorder(children, @order_params[:reorderlist]) if order_by == ::Catalog::Category::CATEGORY_SORT_ORDER[:custom]
            set_sort_order_to_parent(@scoper, order_by)
          else
            custom_reorder(@scoper.categories_at_depth_level(0), @order_params[:reorderlist]) if order_by == ::Catalog::Category::CATEGORY_SORT_ORDER[:custom]
            set_catalog_category_sort_order(@current_account, order_by)
          end
        end
        clear_catalog_hierarchy_cache
      end

      def custom_reorder(scoper, reorderlist)
        begin
          reorder_categories(scoper, reorderlist)
        rescue => e
          Rails.logger.info "Custom Reorder for Categories Failed Due to : #{e.message}"
          raise e
        end
      end
    end
  end
end
