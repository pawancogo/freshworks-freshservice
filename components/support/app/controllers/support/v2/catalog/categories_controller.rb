# frozen_string_literal: true

module Support
  module V2
    module Catalog
      class CategoriesController < Support::V2::BaseController
        DEFAULT_PER_PAGE = 30

        def children
          applicable_to_workspace_id = construct_applicable_to_workspace_id(current_user.tagged_workspace_id)
          child_item_info = ServiceObjects::Catalog::FetchCategoryChildrenService.call(
            category_id: params[:id],
            scoper: categories,
            page: page,
            per_page: DEFAULT_PER_PAGE,
            is_non_admin_portal: true,
            is_native_mobile: is_native_mobile?,
            applicable_to_workspace_id: applicable_to_workspace_id
          )
          render json: child_item_info
        end

        private

        def categories
          @_categories ||= current_account.catalog_categories_v2.from_portal_workspaces
        end

        def construct_applicable_to_workspace_id(workspace_id)
          [workspace_id.to_i, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
        end
      end
    end
  end
end
