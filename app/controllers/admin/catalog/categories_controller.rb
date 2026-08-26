class Admin::Catalog::CategoriesController < Admin::AdminController
  include Helpdesk::ReorderUtility
  include AccountAdditionalSettings::AdditionalSettings
  include Catalog::HierarchicalInfo
  include Cache::Memcache::Catalog::Category
  include Helpdesk::CatalogUtility

  before_action { |c| c.requires_feature :service_catalog }
  before_action :log_all_params, only: [:update]
  before_action :hierarchy_enabled?, only: [:index, :children]
  before_action :load_category, only: [:edit, :update, :destroy]
  before_action :validate_global_categories_path, only: [:index, :children]
  before_action :check_if_item_exists?, only: [:destroy] , if: :category_hierarchy_enabled?
  def edit
    render partial: '/catalog/categories/form'
  end

  def update
    if @category.update(params[:catalog_category])
      flash[:notice] = t("catalog.category.updated", name: CGI::escapeHTML(@category.name))
      render json: @category, status: :ok
    else
      render json: @category.errors, status: :unprocessable_entity
    end
  end

  def destroy
    if category_destroy
      flash[:notice] = t("catalog.category.deleted", name: CGI::escapeHTML(@category.name))
      head :no_content
    else
      render json: @category.errors, status: :unprocessable_entity
    end
  end

  def categories_reorder
    if category_hierarchy_enabled?
      process_category_reorder(scoper: scoper, has_parent: false)
    else
      order_params = params[:order_by] || Catalog::Category::CATEGORY_SORT_ORDER[:custom]
      set_catalog_category_sort_order(current_account, order_params)
      if order_params == Catalog::Category::CATEGORY_SORT_ORDER[:custom]
        begin
          global_reorder
        rescue
          flash[:error] = t('catalog.category.category_save_failure')
        end
      else
        respond_to do |format|
          format.html { redirect_to  reorder_redirect_url }
          format.js { 200 }
        end
      end
    end
  end

  def child_categories_reorder
    parent = load_category
    process_category_reorder(scoper: parent, has_parent: true)
  end

  def view_categories
    @sort_order = get_catalog_category_sort_order(current_account)
    @new_categories_count = new_categories_count
    @categories = ServiceObjects::Catalog::FetchRootLevelCategoriesService.new(scoper.includes(:category_hierarchy), @sort_order, nil, nil).fetch_root_level_categories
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

  def move_category_status
    render json: { catalog_category_move_in_progress: category_move_in_progress? }
  end

  def index
    render json: parent_level_categories
  end

  def children
    page = params[:page] || 1
    per_page = 30
    render json: ServiceObjects::Catalog::FetchCategoryChildrenService.call(category_id: params[:id], scoper: scoper, page: page, per_page: per_page, is_non_admin_portal: false, is_native_mobile: is_native_mobile?)
  end

  def move_category_status
    render json: { catalog_category_move_in_progress: category_move_in_progress? }
  end

  private

  def accessible_permit_keys
    [:name, :description, :workspace_id, :parent_id, :ancestry]
  end

  def permit_cname
    :catalog_category
  end

  def allowed_permit_action?
    [:update].include?(action_name.to_sym)
  end

  def log_all_params
    Rails.logger.info("All params from Admin Catalog Categories controller #{action_name}: #{params.to_unsafe_h}")
    key = Redis::RedisKeys.key(:admin_catalog_categories_controller_params, action_name)
    BaseRedis.sadd(key, params[:catalog_category]&.keys)
  end

  def reorder_redirect_url
    flash[:notice] = t("catalog.category.category_save_message") unless params[:reorder_slient].present? && params[:reorder_slient].to_s == "true"
    resource_locator(:admin_catalog_items, :index)
  end

  def reorder_scoper
    current_account.global_catalog_categories.workspace_visible
  end
  alias_method :scoper, :reorder_scoper

  def load_category
    if params[:id].present?
      @category = current_account.catalog_categories.find(params[:id])
    else
      render json: "category id is missing in params", status: :bad_request
    end
  end

  def category_move_in_progress?
    ServiceObjects::Catalog::CategoryMoveInProgressChecker.new.call
  end

  def parent_level_categories
    @sort_order = get_catalog_category_sort_order(current_account)
    @new_categories_count = new_categories_count
    @categories = ServiceObjects::Catalog::FetchRootLevelCategoriesService.call(scoper: scoper, sort_order: @sort_order)
  end

  def validate_global_categories_path
    render file: Rails.root.join('public/404.html'), formats: [:html], status: :not_found, layout: false unless request.path.include?('ws/1/admin/catalog/categories')
  end

  def hierarchy_enabled?
    return if category_hierarchy_enabled?
    render_request_error(:require_feature, 403, feature: :itsm_category_hierarchy )
  end

  def category_move_in_progress?
    ServiceObjects::Catalog::CategoryMoveInProgressChecker.new.call
  end

  def process_category_reorder(scoper:, has_parent:)
    ServiceObjects::Catalog::CatalogCategoryReorderService.call(
      order_params: params,
      scoper: scoper,
      has_parent: has_parent,
      account: current_account
    )
    respond_success
  rescue
    flash[:error] = t('catalog.category.category_save_failure')
  end

  def respond_success
    respond_to do |format|
      format.html { redirect_to reorder_redirect_url }
      format.js   { head :ok }
    end
  end
end
