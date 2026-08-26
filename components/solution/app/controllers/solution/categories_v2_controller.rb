# frozen_string_literal: true

class Solution::CategoriesV2Controller < Solution::ApplicationController
  include ReorderUtilityConcern
  include Solution::SoftDeleteFilter
  include Solution::DeleteRestoreConcern
  skip_before_action :load_object, only: [:reorder, :permanent_delete, :restore]

  around_replica_for(actions: %i[show index])
  before_action_for_account :set_current_portal, mode: :itsm

  def index
    load_objects(category_index_scoper)
    associate_workspace = params[:associate_workspace].eql?('true')
    render_view(Solution::CategoryBlueprint, @items, 200,
                { view: :public_api, root: :categories, meta: category_index_meta,
                  associate_workspace: associate_workspace })
  end

  def show
    render_view(Solution::CategoryBlueprint, @item, 200, {view: :public_api, root: :category})
  end

  def create
    if @item.save
      render_view(Solution::CategoryBlueprint, @item, 201, {view: :public_api, root: :category})
    else
      render_errors(@item.errors)
    end
  end

  def update
    super
    return if performed?
    render_view(Solution::CategoryBlueprint, @item, 200, {view: :public_api, root: :category})
  end

  private

  def category_index_scoper
    @_category_index_scoper ||= scoper
  end

  def category_index_meta
    { count: categories.size, page: params[:page], per_page: params[:per_page] }
  end

  def scoper
    categories = WorkspaceStrategies::Helpers::Solution.fetch(:scoper, current_portal).solution_categories
    categories = categories.from_non_archived_workspaces.includes(:portal_solution_categories)
    categories = categories.where(workspace_id: workspace_ids) if workspace_ids.present? && !(workspace_ids.to_s.in?([Workspace::WORKSPACE_DISPLAY_ID_ZERO.to_s, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s])) && !action_name.eql?("update")
    categories = apply_deleted_filter(categories)
    apply_trash_sort(categories)
  end

  def workspace_ids
    (Array[params[:workspace_id]] + allowed_workspace_ids).compact
  end

  def allowed_workspace_ids
    return [] if User.current.can_manage_solutions?
    Workspace.fetch_accessible_workspace_ids(true)
  end

  def reorder_scoper
    current_portal.accessible_portal_solution_categories.where(solution_category_id: params[:reorderlist].keys)
  end

  def set_current_portal
    current_portal.make_current
  end

  #used in reordering category
  def get_id(item)
    item.solution_category_id.to_s
  end

  def validate_filter_params(additional_fields = [])
    additional_fields << :associate_workspace
    additional_fields << :workspace_id
    params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *additional_fields, :language, :filter, :dir, :sort_by)
    category_filter = Solution::CategoryFilterValidation.new(params, nil, true)
    render_errors(category_filter.errors, category_filter.error_options) unless category_filter.valid?
  end

  def validate_params
    category = Solution::CategoryValidation.new(params[cname])
    render_custom_errors(category, true) unless category.valid?(action)
  end

  def accessible_permit_keys
    WorkspaceStrategies::Helpers::Solution.fetch(:category_permitted_params)
  end

  def sanitize_params
    return unless params[cname][:visible_in_portals]
    ParamsHelper.assign_and_clean_params({ visible_in_portals: :portal_ids }, params[cname])
    params[cname][:portal_ids].uniq!
    category_delegator = Solution::CategoryDelegator.new(params[cname])
    render_custom_errors(category_delegator, true) unless category_delegator.valid?(action)
  end

  def clear_reorder_cache(objects)
    current_account.incr_portal_cache_version
  end

  def validatable_workspace_id
    return super if Current.private_api?
    current_user.privilege?(:view_solutions, nil, options: { check_for_any_workspace: true }) ? nil : params[:workspace_id]
  end

  def category
    @_category ||= begin
      scope = categories
      scope = scope.with_deleted if current_account&.er_solution_soft_delete?
      scope.find(params[:id])
    end
  end

  def categories
    @_categories ||= Solution::SoftDeleteFilter.trash_view?(params) ? scoper.only_deleted : scoper
  end
end
