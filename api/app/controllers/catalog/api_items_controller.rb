# frozen_string_literal: true

class Catalog::ApiItemsController < ApiApplicationController
  include Catalog::ItemApiMethods
  around_replica_for(actions: %i[index show search])

  prepend_before_action_for_account :set_workspace_param, mode: :msp
  before_action :validate_item_access, only: [:show]
  before_action :load_category, only: [:index]
  before_action :validate_user_search_scope, :can_assume_passed_user, only: [:search]

  def show
    super
    render_view(Catalog::ItemBlueprint, @item, 200,  {view: :public_api, root: :service_item})
  end

  def index
    super
    render_view(Catalog::ItemBlueprint, @items, 200, {view: :public_api_index, root: :service_items})
  end

  def search
    @response_data = search_items
    render '/response', status: :ok
  end

  private

  def set_workspace_param
    params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def feature_name
    FeatureConstants::SERVICE_CATALOG
  end

  def load_object
    @item = Account.current.catalog_items.active.includes(:additional_items, :visible_fields).find_by(display_id: params[:id])
    raise(ActiveRecord::RecordNotFound) unless @item
  end

  def validate_item_access
    return if current_user.user_workspace_ids(:edit_service_catalog).include?(@item.workspace_id)
    access_denied
  end

  def load_category
    return unless params[:category_id]
    @category = current_workspace.catalog_categories.find_by(id: params[:category_id])
    render_errors({category_id: "Invalid category"}) unless @category
  end

  def validate_user_search_scope
    render_request_error(:email_not_found, 422) unless search_user_scope
  end

  def can_assume_passed_user
    return if valid_search_user_email?
    access_denied unless is_allowed_to_assume?(search_user_scope)
  end

  def search_user_scope
    @_search_user_scope ||= begin
      return current_user if valid_search_user_email?
      current_account.users.find_by(email: params[:user_email])
    end
  end

  def valid_search_user_email?
    params[:user_email].blank? || params[:user_email] == current_user.email
  end

  def search_items
    Catalog::ServiceItems::ApiSearch.new(params: params, user: search_user_scope).call
  end

  def scoper
    current_context = WorkspaceStrategies::Helpers::ServiceCatalog.fetch(:scoper, @category)
    items = current_context.catalog_items.active.includes(:additional_items, :visible_fields)
    items = items.accessible_to_client(construct_applicable_to_workspace_id(params[:applicable_to_workspace_id])) if params[:applicable_to_workspace_id].present? && params[:applicable_to_workspace_id].to_i != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    items
  end

  def validate_filter_params
    params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *WorkspaceStrategies::Helpers::ServiceCatalog.fetch('permitted_item_filter_params'))
    @filter = Catalog::ApiItemFilterValidation.new(params, nil, true)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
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
    Account.current.catalog_items
  end
end
