module Helpdesk::CatalogUtility
  include AccountAdditionalSettings::AdditionalSettings

  def global_categories(current_user = nil, include_draft = false)
    @current_user = current_user
    sort_order = get_catalog_category_sort_order(current_account)
    if sort_order == Catalog::Category::CATEGORY_SORT_ORDER[:az]
      category_eval_scope(include_draft).order(Arel.sql('catalog_categories.name COLLATE utf8mb4_general_ci'))
    else
      category_eval_scope(include_draft).order(Arel.sql('global_position = 0, global_position ASC'))
    end
  end

  def global_categories_hierarchy_info(include_draft = false, applicable_to_workspace_id = nil, apply_portal_ws_scope: false)
    ServiceObjects::Catalog::FetchVisibleParentService.call(
      include_draft: include_draft,
      category_id: params[:category_id],
      applicable_to_workspace_id: applicable_to_workspace_id,
      apply_portal_ws_scope: apply_portal_ws_scope
    )
  end

  def should_show_category_hierarchy?
    Account.current.itsm_category_hierarchy? && !Account.current.portal_category_customization_enabled? && Account.current.support_v2?
  end

  def category_eval_scope(include_draft = false)
    scope = include_draft ? current_account.catalog_categories_v2.all_accessible_categories : current_account.catalog_categories_v2.visible
    @current_user ? scope.visible_categories(@current_user) : scope
  end

  def new_categories_count
    if should_show_category_hierarchy?
      current_account.categories_with_zero_global_position.categories_at_depth_level(0).workspace_visible.count
    else
      current_account.categories_with_zero_global_position.workspace_visible.count
    end
  end

  def catalog_categories_order_sql
    Arel.sql('global_position = 0, global_position ASC, CASE WHEN global_position = 0 THEN catalog_categories.created_at ELSE NULL END')
  end
end
