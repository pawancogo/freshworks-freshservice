# frozen_string_literal: true
class Asset::RelationshipMapsController < Asset::ApplicationController
  include Asset::RelationshipConstants
  include AsyncApiJobsHelper
  include Asset::RelationshipConcern

  skip_before_action :check_privilege, :check_day_pass_usage_with_user_time_zone, :build_object, only: [:create]
  skip_before_action :before_load_object, :load_object, :after_load_object, only: [:bulk_create, :fetch_nodes, :node_detail, :node_relationships]

  around_replica_for(actions: %i[fetch_nodes node_detail node_relationships])
  before_action :validate_filter_params, only: [:node_relationships]
  before_action :validate_params, :delegator_validation, :sanitize_params, :set_asset_display_id_to_id_hash, :sanitize_param_field_values, only: [:create]
  before_action :load_module_object, only: [:bulk_create, :node_relationships]
  before_action :validate_bulk_params, only: [:bulk_create]
  before_action :load_node_object, only: [:node_detail]
  before_action :validate_url_params, :load_ci_type, :load_nodes, only: [:fetch_nodes]

  def create
    result = Asset::RelationshipHandler.new(current_account).create(params[cname])
    @item = result[:relationship]
    if result[:success]
      @response_data = {
        location_url: "/api/_/relationships/#{@item.id}"
      }
      render '/response', status: 201
    else
      render_custom_errors
    end
  end

  # rubocop:disable Metrics/AbcSize
  def bulk_create
    request_id = request.uuid
    update_job_details_in_redis(Account.current.id, request_id, { 'status_id': ASYNC_API_JOB_STATUSES['QUEUED'], 'user_id': @current_user.id})
    store_in_s3('request', request_id, { relationships: params[cname][:relationships], module_name: params[:module_name], id: params[:id].to_i, current_user_id: @current_user.id })
    SidekiqWorker.enqueue(Asset::RelationshipMapWorker, { request_id: request_id, action: 'create_relationships' })
    @response_data = async_api_response(request_id)
    status = :accepted
    render '/response', status: status
  end
  # rubocop:enable Metrics/AbcSize

  def node_detail
    render_view(Asset::RelationshipNodeDetailBlueprint, @node_obj, 200, { view: params[:module_name].singularize.to_sym })
  end

  def fetch_nodes
    render_view(Asset::RelationshipMapFetchNodesBlueprint, @nodes, 200, construct_options)
  end

  def node_relationships
    load_objects
    render_view(Asset::RelationshipBlueprint, { nodes: @res[:unique_nodes], edges: @res[:edges] }, 200, construct_options)
  end

  private

  def validate_url_params
    params.permit(ApiConstants::DEFAULT_PARAMS + Asset::RelationshipConstants::FETCH_NODES_PARAMS)
    validation_filter = Asset::RelationshipMapFilterValidation.create(params)
    render_errors(validation_filter.errors, validation_filter.error_options) unless validation_filter.valid?
  end

  def process_filter_params
    params[:level] = params[:level].present? ? params[:level].to_i : Asset::RelationshipConstants::MINIMUM_LEVEL
  end

  def validate_filter_params
    process_filter_params
    permissible_params = ApiConstants::DEFAULT_INDEX_FIELDS - Asset::RelationshipConstants::DEFAULT_EXCLUDED_FIELDS_PRIVATE + Asset::RelationshipConstants::RELATIONSHIPS_INDEX_FIELDS_PRIVATE
    params.permit(permissible_params)
    filter = Asset::RelationshipMapFilterValidation.create(params)
    render_errors(filter.errors, filter.error_options) unless filter.valid?
  end

  def accessible_permit_keys
    RELATIONSHIPS_PRIVATE_CREATE_FIELDS
  end

  # single create validation - start
  def validate_params
    relationship_validation = Asset::RelationshipMapFilterValidation.create(params)
    render_custom_errors(relationship_validation, true) unless relationship_validation.valid?
  end

  def delegator_validation
    relationship_delegator_validation = Asset::RelationshipDelegator.create(params[cname], cname)
    render_custom_errors(relationship_delegator_validation, true) unless relationship_delegator_validation.valid?
  end
  # single create validation - end

  def sanitize_params
    @stream = params[cname][:relationship_type][:stream]
    ParamsHelper.assign_and_clean_params(CREATE_FIELD_MAPPING, params[cname])
    ParamsHelper.assign_nested_params_to_params(CREATE_NESTED_FIELD_MAPPING, params[cname], RELATIONSHIP_CREATE_NESTED_FIELD)
  end

  def sanitize_param_field_values
    super
    swap_field_values if @stream == 'up'
  end

  # rubocop:disable Metrics/AbcSize
  def swap_field_values
    params[cname][:primary_id], params[cname][:secondary_id] = params[cname][:secondary_id], params[cname][:primary_id]
    params[cname][:primary_type], params[cname][:secondary_type] = params[cname][:secondary_type], params[cname][:primary_type]
  end
  # rubocop:enable Metrics/AbcSize

  def load_nodes
    if params[:option].eql?('assets')
      items = current_account.config_items.permissible(current_user).active.where(conditions).order(:id)
    else
      node_association = (MODULES_WITH_ALT_ASSOCIATION_NAME[params[:option].to_sym] || params[:option])

      scope = current_account.safe_send(node_association)
      scope = scope.permissible(current_user) if node_association == 'cmdb_applications'

      items = scope.where(conditions).includes(associated_models).order(:id)
    end
    @nodes_count = items.count
    @nodes = paginate_items(items)
  end

  def load_objects
    # TODO: update this to switch_case when the LoadRelationship class is created for more modules
    class_constant = params[:module_name].eql?('services') ? Asset::Service::LoadRelationship : Asset::LoadRelationship
    @res = class_constant.new(account: current_account, module_name: params[:module_name], module_obj: @module_obj, node_type: @module_obj.class.to_s, level: params[:level], ci_types_map: load_ci_types, current_user: current_user).call
  end

  def load_ci_types
    current_account.ci_types.each_with_object({}) { |rec, hs| hs[rec.id] = rec }
  end

  def conditions
    if params[:option].eql?('assets') && @ci_type.present?
      conditional_query = ['ci_type_id in (?)', @ci_type.visible_subtree_ids]
    elsif params[:option].eql?('applications') && params[:status].present?
      conditional_query = softwar_status_condition
    end
    if params[:option].eql?(params[:module_name])
      conditional_query ||= []
      current_node_cond = exclude_current_node
      conditional_query[0] = (conditional_query.present? ? "(#{conditional_query[0]}) AND #{current_node_cond[0]}" : current_node_cond[0])
      conditional_query.concat(current_node_cond[1..-1])
    end
    conditional_query
  end

  def softwar_status_condition
    status_query = []
    status_query << (params[:status].eql?('discovered') ? 'cmdb_applications.status_id is NULL or cmdb_applications.status_id = ?' : 'cmdb_applications.status_id = ?')
    status_query << Cmdb::Application::STATUS_KEYS_BY_LABELS[params[:status].to_sym]
    status_query
  end

  def exclude_current_node
    id_query = (params[:option].eql?('assets') ? 'display_id != ?' : "#{Asset::RelationshipConstants::NODE_TABLE_BY_MODULE_NAME[params[:option].to_sym]}.id != ?" )
    [id_query, params[:id]]
  end

  def associated_models
    [:user] if params[:option].eql?('agents')
  end

  def load_ci_type
    return unless params[:ci_type_id].present?
    @ci_type = Cmdb::CiType.find_from_cache({id: params[:ci_type_id]})
    log_and_render_404(params[:ci_type_id]) unless @ci_type.present?
  end

  def construct_options
    case @action
    when :node_relationships
      {
        view: :private_api_index,
        root: :relationships,
        meta: {
          node_count: @res[:unique_nodes].size,
          edge_count: @res[:edges].size,
          max_relationships_per_level_reached: @res[:max_relationships_per_level_reached]
        }
      }
    when :fetch_nodes
      {
        view: params[:option].singularize.to_sym,
        root: :nodes,
        meta: {
          count: @nodes_count
        }
      }
    end
  end

  def set_custom_errors(item)
    ErrorHelper.rename_error_fields(MODEL_FIELD_TO_PRIVATE_PARAM_FIELD, item)
  end

  def load_node_object
    conditions = { }
    association_name = NODE_TYPE_TO_ACCOUNT_ASSOCIATION_NAME[params[:module_name].to_sym]
    association_name.eql?('config_items') ? conditions[:display_id] = params[:id] : conditions[:id] = params[:id]
    @node_obj = current_account.send(association_name).find_by(conditions)
    log_and_render_404(params[:id]) unless @node_obj
  end
end
