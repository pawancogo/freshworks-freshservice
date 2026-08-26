# frozen_string_literal: true

module ServiceObjects
  module Catalog
    class DeleteCategoryService < ApplicationService
      include Cache::Memcache::Catalog::Category

      def self.call(current_category:, current_user:)
        new(current_category, current_user).call
      end

      def initialize(current_category, current_user)
        @current_category = current_category
        @current_user = current_user
      end

      def call
        begin
          sub_category_info = @current_category.subtree
          ::Catalog::Category.bulk_handle_configuration(sub_category_info, [], :CatalogCategoryConfiguration)
          sub_category_info_detail = collect_sub_category_info(sub_category_info)
          ActiveRecord::Base.transaction do
            update_hierarchy_info
            sub_category_info.delete_all
          end
          clear_catalog_hierarchy_cache
          SidekiqWorker.enqueue(
            ::Catalog::CategoryPushtoCentralWorker,
            sub_category_info_detail: sub_category_info_detail,
            account: sub_category_info_detail.first[:account_id],
            workspace_id: sub_category_info_detail.first[:workspace_id],
            current_user_id: @current_user.id,
            client_ip: Thread.current[:client_ip]
          )

          # The following was removed since we no longer use it. Please confirm:
          # parent_category.update_hierarchical_info if parent_category
        rescue => e
          NewRelic::Agent.notice_error(e, account_id: @current_category.account_id)
        end
      end

      def collect_sub_category_info(categories)
        sub_category_info = categories.map do |category|
          {
            id: category.id,
            name: category.name,
            created_at: category.created_at,
            updated_at: category.updated_at,
            workspace_id: category.workspace_id,
            position: category.position,
            visibility: category.visibility,
            account_id: category.account_id
          }
        end
        sub_category_info
      end

      def update_hierarchy_info
        parent = @current_category.parent
        return unless parent
        children_scope = parent.children.where.not(id: @current_category.id)
        has_other_children = children_scope.exists?
        parent.category_hierarchy&.update(has_sub_category: false) unless has_other_children
      end
    end
  end
end
