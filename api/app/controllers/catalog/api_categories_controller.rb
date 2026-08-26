# frozen_string_literal: true
class Catalog::ApiCategoriesController < ApiApplicationController

  before_action :log_and_store_cname_params, only: [:create, :update]
  around_replica_for(actions: %i[index show])
  prepend_before_action_for_account :set_workspace_param, mode: :msp

  def index
    super
    render_view(Catalog::CategoryBlueprint, @items, 200, {view: :public_api, root: :service_categories})
  end

  def show
    render_category
  end

  def create
    @item.save ? render_category : render_custom_errors
  end

  def update
    @item.update(params[cname]) ? render_category : render_custom_errors
  end

  private

  def accessible_permit_keys
    [:name, :description, :workspace_id, :parent_id, :ancestry]
  end

  def permit_cname
    :api_category
  end

  def log_and_store_cname_params
    Rails.logger.info("All params from Api categories controller #{action_name}: #{params[cname]}")
    key = Redis::RedisKeys.key(:api_categories_controller_params, action_name)
    BaseRedis.sadd(key, params[cname]&.keys)
  end

  def set_workspace_param
    params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def feature_name
    FeatureConstants::SERVICE_CATALOG
  end

  def scoper
    current_workspace.catalog_categories
  end

  def render_category
      render_view(Catalog::CategoryBlueprint, @item, 200, {view: :public_api, root: :service_category})
  end

  def build_object
    @item = scoper.new(category_params)
  end

  def category_params
    @category_params ||= params.require(:api_category).permit(:name, :description, :workspace_id, :parent_id, :ancestry)
  end

  # Only allow a trusted parameter "white list" through.
  def validate_params
    @filter = Catalog::ApiCategoryValidation.new(category_params)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def validate_filter_params
    super(%w(workspace_id))
  end

  def check_user_workspace
    return unless WorkspaceStrategies::Helpers::ServiceCatalog.fetch('access_to_workspace?')

    access_denied if Workspace.current.blank? || Workspace.current.global_workspace?
  end

  def admin_module
    true
  end

  def current_workspace
    Workspace.current
  end

  def account_scoper
    Account.current.catalog_categories
  end
end
