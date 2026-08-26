# frozen_string_literal: true

class Asset::AssetTypesController < Asset::ApplicationController
  include Asset::AssetTypeConstants

  skip_before_action :load_object, only: [:subtypes]
  before_action :validate_subtypes_params, :validate_source_for_subtypes, only: [:subtypes]
  before_action :load_object_by_ref_id, only: [:subtypes]

  def index
    if private_api? && params[:filter].eql?('list_all')
      list_all_asset_types
    else
      super
      render_view(blueprint, @items, :ok, {view: :public_api_index, root: :asset_types})
    end
  end

  def create
    if @item.save
      render_view(blueprint, @item, 201, {view: :public_api_index, root: :asset_type}, true, 'asset_type_url')
    else
      render_custom_errors
    end
  end

  def show
    super
    render_view(blueprint, @item, :ok, {view: :public_api_index, root: :asset_type})
  end

  def update
    super
    render_view(blueprint, @item, :ok, {view: :public_api_index, root: :asset_type})
  end

  def subtypes
    load_subtypes
    render_view(blueprint, @items, :ok, { view: fetch_view_for_subtypes, root: :asset_types })
  end

  private

  def fetch_view_for_subtypes
    @is_mkp_source ? :mkp_api_index : :public_api_index
  end

  def validate_filter_params
    params.permit(ApiConstants::DEFAULT_INDEX_FIELDS + %w[filter])
    @filter = Asset::AssetTypesValidation.new(params, nil, true)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
	end

  def feature_name
    :cmdb
  end

  def scoper
    current_account.ci_types
  end

  def load_objects
    items = scoper.order(order_clause)
    super(items)
  end

  def load_object_by_ref_id
    @item = scoper.find_by(ref_id: params[:ref_id])
    log_and_render_404 unless @item
  end

  def load_subtypes
    @items = scoper.where('ref_id >= ? AND ref_id <= ?', @item.ref_id, Cmdb::CiType.max_ref_id(@item.ref_id)).order(order_clause)
  end

  def after_load_object
    if update? && params[cname].include?(:visible)
      @item.errors.add(:id, :invalid_action, message: 'Custom asset types cannot be disabled/enabled') if !@item.is_default?
      @item.errors.add(:id, :invalid_action, message: 'Cannot enable since parent asset type is disabled') if @item.parent_disabled?
      render_custom_errors if @item.errors.any?
    end
    @item.enable_disable_recursively = true if update? && params[cname].include?(:visible)
  end

  def order_clause
    if private_api?
      { params['order_by'] || 'ref_id' => params['order_type'] || ApiConstants::ORDER_TYPE.first }
    else
    { 'ref_id' => ApiConstants::ORDER_TYPE.first }
    end
  end

  def list_all_asset_types
    ci_types = scoper.visible.select(:id, :label).order(order_clause)
    render_view(blueprint, ci_types, 200, {view: :summary, root: :asset_types})
  end

  def validate_subtypes_params
    render_errors({ ref_id: :missing_field }) if params[:ref_id].blank?
  end

  # For the mkp use case, we have implemented source to subtypes.
  def validate_source_for_subtypes
    return unless params.key?(:source)
    sanitized_source = params[:source].to_s.strip.downcase
    if sanitized_source == 'mkp'
      @is_mkp_source = true
    else
      render_errors({ source: :invalid_value })
    end
  end

  def accessible_permit_keys
    create? ? (partner_migration? ? (CREATE_FIELDS | ['created_at']) : CREATE_FIELDS) : UPDATE_FIELDS
  end

  def validate_params
    ParamsHelper.assign_and_clean_params(FIELD_MAPPINGS.invert, params[cname])
    asset_type_filter = Asset::AssetTypeFilterValidation.new(params)
    render_custom_errors(asset_type_filter, true) and return unless asset_type_filter.valid?
  end

  def sanitize_params
    set_create_params if create?
    params[cname][:disabled] = !params[cname][:disabled] if update? && params[cname].include?(:disabled)
    asset_type_delegator = Asset::AssetTypeDelegator.new(params[cname].merge({action: @action}))
    render_custom_errors(asset_type_delegator, true) unless asset_type_delegator.valid?
 end

  def set_create_params
    params[cname][:parent_ci_type] = params[cname][:parent_id]
  end

  def blueprint
    Asset::CiTypeBlueprint
  end

  def set_custom_errors(item = @item)
    ErrorHelper.rename_error_fields(FIELD_MAPPINGS, item)
  end

  def error_options_mappings
    FIELD_MAPPINGS
  end

  def allowed_to_access?
    (current_action?('subtypes') && ember_source?) ? access_on_action? : super
  end

  def access_on_action?
    case action
    when :subtypes
      api_current_user.privilege?(:view_ci) || api_current_user.privilege?(:view_alerts) ||
        api_current_user.privilege?(:configure_alert_management) || api_current_user.privilege?(:manage_tickets) || api_current_user.privilege?(:view_changes)
    else
      api_current_user.privilege?(:view_ci)
    end
  end
end
