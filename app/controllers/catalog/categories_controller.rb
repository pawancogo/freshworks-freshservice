class Catalog::CategoriesController < Admin::AdminController
  include Catalog::ItemApiMethods
  include Helpdesk::ReorderUtility
  include Catalog::AdminWorkspaceUtils
  include AccountAdditionalSettings::AdditionalSettings
  include Catalog::HierarchicalInfo
  include Cache::Memcache::Catalog::Category
  include Helpdesk::CatalogUtility

  before_action { |c| c.requires_feature :service_catalog }
  before_action :log_all_params, only: [:create, :update]
  before_action :hierarchy_enabled?, only: [:move_categories]
  before_action :validate_and_load_requester, only: [:index, :items] , if: :api_call?
  before_action :action_allowed?, only: [:edit, :update, :destroy, :create]
  before_action :load_category, only: [:edit, :update, :destroy, :items]
  before_action :load_all_items, only: [:items]
  before_action :check_if_item_exists?, only: [:destroy] , if: :category_hierarchy_enabled?

  def mod
    :service_catalog
  end

  def new
    @category = scoper.new
    render partial: 'form'
  end

  def edit
    render partial: 'form'
  end

  def create
    if parent_id? && !should_show_category_hierarchy?
      render json: { errors: ['Category creation with parent is not allowed when category hierarchy is disabled'] }, status: :unprocessable_entity
      return
    end

    load_parent_level if category_hierarchy_enabled?
    category = scoper.new(params[:catalog_category])
    if category.save
      # TODO: Remove flash when utilising this API for Ember.
      if category_hierarchy_enabled?
        flash[:notice] = t('catalog.category.service_category_created')
        render json:  render_category_json(category), status: :created
      else
        flash[:notice] = t("catalog.category.created", name: CGI.unescapeHTML(category.name))
        render json:  category, status: :created
      end
    else
      render json: category.errors, status: :unprocessable_entity
    end
  end

  def update
    if @category.update(params[:catalog_category])
      if category_hierarchy_enabled?
        flash[:notice] = t('catalog.category.service_category_updated')
        render json: render_category_json(@category), status: :ok
      else
        flash[:notice] = t("catalog.category.updated", name: CGI.unescapeHTML(@category.name))
        render json:  @category, status: :ok
      end
    else
      render json: @category.errors, status: :unprocessable_entity
    end
  end

  def destroy
    if category_destroy
      flash[:notice] = t("catalog.category.deleted", name: CGI.unescapeHTML(@category.name))
      head :no_content
    else
      render json: @category.errors, status: :unprocessable_entity
    end
  end

  def index
    render json: visible_categories_with_hierarchy
  end

  def items
    render :json => @all_items
  end

  def categories_reorder
    if category_hierarchy_enabled?
      begin
        ServiceObjects::Catalog::CatalogCategoryReorderService.call(order_params: params, scoper: scoper, has_parent: false, account: current_account)
        respond_to do |format|
          format.html { redirect_to reorder_redirect_url }
          format.js { head :ok }
        end
      rescue
        flash[:error] = t('catalog.category.category_save_failure')
      end
    else
      order_by = params[:order_by] || Catalog::Category::CATEGORY_SORT_ORDER[:custom]
      set_catalog_category_sort_order(current_account, order_by)
      if order_by == Catalog::Category::CATEGORY_SORT_ORDER[:custom]
        global_reorder
      else
        respond_to do |format|
          format.html { redirect_to reorder_redirect_url }
          format.js { head :ok }
        end
      end
    end
  end

  def child_categories_reorder
    parent = load_category
    begin
      ServiceObjects::Catalog::CatalogCategoryReorderService.call(order_params: params, scoper: parent, has_parent: true, account: current_account)
      respond_to do |format|
        format.html { redirect_to reorder_redirect_url }
        format.js { head :ok }
      end
    rescue
      flash[:error] = t('catalog.category.category_save_failure')
    end
  end

  def parent_path
    render json: catagory_info_with_hierarchy(params[:id])
  end

  def children
    page = params[:page] || 1
    per_page = 30
    applicable_to_workspace_id = construct_applicable_to_workspace_id(params[:applicable_to_workspace_id]) if params[:applicable_to_workspace_id].present? && params[:applicable_to_workspace_id].to_i != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    visibility = Catalog::ItemConstants::DRAFT_AND_PUBLISHED_VISIBILITY
    child_item_info = fetch_children(params[:id], page, per_page, applicable_to_workspace_id, visibility)
    head :not_found && return unless child_item_info
    render json: child_item_info
  end

  def move_category_status
    render json: { catalog_category_move_in_progress: category_move_in_progress? }
  end

  def move_categories
    result = ServiceObjects::Catalog::BulkCategoryMover.new(params).call
    if !result || result[:success] == false
      handle_category_errors(result)
    else
      flash[:notice] = result[:message] if result && result[:message]
      head :ok
    end
  end

  # should handle all error messages properly instead of generic error message
  def handle_category_errors(result)
    category_name = result[:category_name] || "Unknown Category"
    # flash[:warning] = I18n.t('catalog.category.invalid_category', category: category_name)
    flash[:warning] = result[:message]
    head :ok
  end

  def category_eval_scoper
    # for multi workspace sort local workspace service category by name A - Z
    order_by_name = Catalog::Category::CATEGORY_SORT_ORDER[:az] == @sort_order
    (current_account.multi_workspace_mode? || order_by_name) ? scoper.categories_at_depth_level(0) : current_workspace.global_catalog_categories.categories_at_depth_level(0)
  end

  def view_categories
    @sort_order = get_catalog_category_sort_order(current_account)
    @new_categories_count = new_categories_count
    @categories = category_eval_scoper.sorted_by_order(@sort_order)
    respond_to do |format|
      format.html { render(partial: '/catalog/shared/view_categories') }
    end
  end

  def view_child_categories
    @parent_id = params[:id]
    @categories = ServiceObjects::Catalog::FetchCategoryChildrenService.call(category_id: params[:id], scoper: scoper, page: nil, per_page: nil, is_non_admin_portal: false, is_native_mobile: is_native_mobile?)
    respond_to do |format|
      format.html { render(partial: '/catalog/shared/view_categories') }
    end
  end

	private

  def accessible_permit_keys
    [:name, :description, :workspace_id, :parent_id, :ancestry]
  end

  def permit_cname
    :catalog_category
  end

  def allowed_permit_action?
    [:create, :update].include?(action_name.to_sym)
  end

  def log_all_params
    Rails.logger.info("All params from Catalog Categories controller #{action_name}: #{params['catalog_category']}")
    key = Redis::RedisKeys.key(:catalog_categories_controller_params, action_name)
    BaseRedis.sadd(key, params[:catalog_category]&.keys)
  end

  def reorder_redirect_url
    flash[:notice] = t("catalog.category.category_save_message") unless params[:reorder_slient].present? && params[:reorder_slient].to_s == "true"
    resource_locator(:catalog_items, :index)
  end

  def scoper
    current_workspace.catalog_categories
  end
  alias_method :reorder_scoper, :scoper

  def load_category
    @category = visible_categories.find(params[:id])
  end

  def load_all_items
    @all_items = visible_items
    @all_items = @all_items.accessible_to_client(construct_applicable_to_workspace_id(params[:applicable_to_workspace_id])) if params[:applicable_to_workspace_id].present?
    @all_items = @all_items.order(:name).paginate(page: params[:page], per_page: 20)
  end

  def visible_categories_with_hierarchy
    @requester ? requester_visible_categories : fetch_categories
  end

  def visible_categories
    @requester ? requester_visible_categories : scoper
  end

  def requester_visible_categories
    scoper.visible.client_applicable(@requester.tagged_workspace_id).visible_categories(@requester)
  end

  def fetch_categories
    (category_hierarchy_enabled? && required_categories_in_hierarchy?) ? parent_level_categories : scoper
  end

  def parent_level_categories
    @sort_order = get_catalog_category_sort_order(current_account)
    @new_categories_count = new_categories_count
    applicable_to_workspace_id = construct_applicable_to_workspace_id(params[:applicable_to_workspace_id]) if params[:applicable_to_workspace_id].present? && params[:applicable_to_workspace_id].to_i != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    visibility = Catalog::ItemConstants::DRAFT_AND_PUBLISHED_VISIBILITY
    @categories = ServiceObjects::Catalog::FetchRootLevelCategoriesService.call(scoper: scoper.includes(:category_hierarchy), sort_order: @sort_order, applicable_to_workspace_id: applicable_to_workspace_id, visibility: visibility)
  end

  def item_scoper
    (@category || current_workspace).catalog_items.active
  end

  def render_category_json(category)
    Catalog::CategoryBlueprint.render_as_hash(category, view: :category_with_hierarchy)
  end

  def hierarchy_enabled?
    return if category_hierarchy_enabled?
    render_request_error(:require_feature, 403, feature: :itsm_category_hierarchy )
  end

  def action_allowed?
    return true unless category_hierarchy_enabled?
    return unless ServiceObjects::Catalog::CategoryMoveInProgressChecker.new.call
    flash[:notice] = t("catalog.category.category_move_message")
    resource_locator(:catalog_items, :index)
  end

  def category_move_in_progress?
    ServiceObjects::Catalog::CategoryMoveInProgressChecker.new.call
  end

  def parent_id?
    params[:catalog_category] && params[:catalog_category][:parent_id].present?
  end
end
