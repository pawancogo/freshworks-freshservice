# frozen_string_literal: true
class Asset::RelationshipsController < Asset::ApplicationController
  include Cmdb::ApiCmdbHelper
  include AsyncApiJobsHelper
  include Asset::RelationshipConcern

  around_replica_for(actions: %i[index show node_relationships])
  before_action :validate_filter_params, only: [:index, :node_relationships]
  before_action :load_module_object, only: [:node_relationships]
  skip_before_action :before_load_object, :load_object, :after_load_object, only: [:bulk_destroy, :node_relationships, :bulk_create]
  skip_before_action :check_privilege, :check_day_pass_usage_with_user_time_zone, :build_object, only: [:create]
  before_action :validate_bulk_destroy_params, :filter_valid_relationship_ids, :load_destroy_objects, :validate_not_found_ids, only: [:bulk_destroy]
  before_action :validate_bulk_params, only: [:bulk_create]
  before_action :add_additional_credits, only: [:bulk_destroy, :bulk_create], unless: -> { private_api? || channel_api? }
  before_action :validate_params, :validate_user_ids, :sanitize_param_values_for_agent, :delegator_validation, :sanitize_params, :set_asset_display_id_to_id_hash, :sanitize_param_field_values, only: [:create]

  def index
    super
    render_view(Asset::RelationshipBlueprint, @items, 200, { view: :public_api_index, root: :relationships })
  end

  def show
    render_view(Asset::RelationshipBlueprint, @item, 200, { view: :public_api_index, root: :relationship })
  end

  def bulk_destroy
    destroyed_items_message = []
    if @items.present?
      destroyed_items_message = @items.map { |item|  {id: item.id, http_code: HTTP::Status::NO_CONTENT } }
      deleted_at_time = Time.now.utc
      @items.update_all(deleted: true, updated_at: deleted_at_time)
      @http_statuses << HTTP::Status::NO_CONTENT
      SidekiqWorker.enqueue(Asset::DestroyCiRelationships, {deleted_at: deleted_at_time, channel_api: RequestStore.read(:channel_api)})
    end
    status = (@http_statuses.size > 1) ? :multi_status : @http_statuses[0]
    @response_data = @invalid_id_errors.concat(destroyed_items_message)
    render '/response', status: status
  end

  def node_relationships
    load_objects
    render_view(Asset::RelationshipBlueprint, @items, 200, { view: :public_api_index, root: :relationships })
  end

  def bulk_create
    request_id = request.uuid
    update_job_details_in_redis(Account.current.id, request_id, { 'status_id': ASYNC_API_JOB_STATUSES['QUEUED'], 'user_id': @current_user.id})
    store_in_s3('request', request_id, { relationships: params[cname][:relationships], current_user_id: @current_user.id, channel: channel_api? })
    SidekiqWorker.enqueue(Asset::RelationshipWorker, { request_id: request_id, action: 'create_relationships' })
    @response_data = async_api_response(request_id)
    status = :accepted
    render '/response', status: status
  end

  def create # private api enpoint to process and create relationship with public request payload.
    result = Asset::RelationshipHandler.new(current_account).create(params[cname])
    @item = result[:relationship]
    if result[:success]
      render_view(Asset::RelationshipBlueprint, @item, 201, { view: :public_api_index, root: :relationship })
    else
      render_custom_errors
    end
  end

  private

  def scoper
    current_account.ci_relationships
  end

  def validate_filter_params
    permissible_params = ApiConstants::DEFAULT_PARAMS + ApiConstants::PAGINATE_FIELDS
    permissible_params.push('module_name') if action_name.to_sym == :node_relationships
    params.permit(permissible_params)
    filter = Asset::RelationshipFilterValidation.create(params)
    render_errors(filter.errors, filter.error_options) unless filter.valid?
  end

  def validate_url_params
    params.permit(ApiConstants::DEFAULT_PARAMS)
  end

  def accessible_permit_keys
    RELATIONSHIPS_PUBLIC_CREATE_FIELDS
  end

  # single create validation - start
  def validate_params
    relationship_validation = Asset::RelationshipFilterValidation.create(params)
    render_custom_errors(relationship_validation, true) unless relationship_validation.valid?
  end

  def delegator_validation
    relationship_delegator_validation = Asset::RelationshipDelegator.create(params[cname], cname)
    render_custom_errors(relationship_delegator_validation, true) unless relationship_delegator_validation.valid?
  end
  # single create validation - end

  def sanitize_params
    ParamsHelper.assign_and_clean_params(PUBLIC_CREATE_FIELD_MAPPING, params[cname])
  end

  def load_objects
    if index?
      items = scoper.includes(:primary, :secondary).order(order_clause)
    else
      node_type = @module_obj.class.to_s
      items = scoper.where('(primary_type = ? and primary_id = ?) or (secondary_type = ? and secondary_id = ?)', node_type, @module_obj.id, node_type, @module_obj.id).includes(:primary, :secondary).order(order_clause)
    end
    super(items)
  end

  def order_clause
    { DEFAULT_ORDER_BY => DEFAULT_ORDER_TYPE }
  end

  # Bulk destroy validation - start
  def validate_bulk_destroy_params
    params.permit(Asset::RelationshipConstants::RELATIONSHIPS_DELETE_FIELD, ApiConstants::DEFAULT_PARAMS)
    render_errors({ids: :missing_field}) and return if params[:ids].blank?
    @input_ids = params[:ids].split(',').map { |id|  id.to_i }
    render_request_error(:max_relationships, 400) and return if @input_ids.size > MAX_BULK_ITEMS
  end

  def filter_valid_relationship_ids
    relationships = scoper.where(id:  @input_ids.select { |id| id > 0 })
    @invalid_ids = @input_ids - relationships.map(&:id)
    @non_permisible_ids = collect_invalid_relationship_ids(relationships, 'Cmdb::ConfigItem', current_account.config_items)
    @non_permisible_ids += collect_invalid_relationship_ids(relationships, 'Cmdb::Application', current_account.cmdb_applications)
    @input_ids = @input_ids - (@non_permisible_ids + @invalid_ids)
  end

  def after_load_object
    privilege = destroy? ? :manage_ci : :view_ci
    validate_workspace_permission(privilege, @item.public_send('primary')) and return if ['Cmdb::ConfigItem', 'Cmdb::Application'].include? @item.primary_type
    validate_workspace_permission(privilege, @item.public_send('secondary')) and return if ['Cmdb::ConfigItem', 'Cmdb::Application'].include? @item.secondary_type
  end

  def validate_workspace_permission(privilege, object)
    access_denied unless current_user.privilege?(privilege, object, options: { workspace_id: object.workspace_id })
  end

  def collect_invalid_relationship_ids(relationships, mod_name, mod_scoper)
    mod_ids = relationships.each_with_object([]) do |rel, ids|
      ids << rel.primary_id if rel.primary_type == mod_name
      ids << rel.secondary_id if rel.secondary_type == mod_name
    end.uniq

    perm_mod_ids = mod_scoper.permissible(current_user).where(id: mod_ids).ids

    relationships.each_with_object([]) do |rel, non_per_rels|
      is_invalid_relation =
        (rel.primary_type == mod_name && perm_mod_ids.exclude?(rel.primary_id)) ||
        (rel.secondary_type == mod_name && perm_mod_ids.exclude?(rel.secondary_id))

      non_per_rels << rel.id if is_invalid_relation
    end
  end

  def validate_not_found_ids
    @invalid_id_errors = @invalid_ids ? @invalid_ids.map { |id| { id: id, http_code: ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], error: construct_error_message_for_bulk_operation(:invalid_id, :ids, nil, id: id)} } : []
    @invalid_id_errors += @non_permisible_ids.map { |id| { id: id, http_code: ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:access_denied], error: construct_error_message_for_bulk_operation(:inaccessible_relationship, :ids, nil, relationship: id) } } if @non_permisible_ids.present?
    @http_statuses = @invalid_ids.present? ? [ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found]] : []
    @http_statuses << ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:access_denied] if @non_permisible_ids.present?
  end
  # Bulk destroy validation - end

  def load_destroy_objects
    @items = scoper.where(id: @input_ids)
  end

  def construct_error_message_for_bulk_operation(code, field, nested_field, option)
    { code: code, field: field, nested_field: nested_field, message: BaseError.new(code, option).message }
  end

  def bulk_request_size # called for bulk_destroy & bulk_create action.
    ( (action_name.to_sym == :bulk_destroy) ? @input_ids.size : @create_entities.size )
  end
end
