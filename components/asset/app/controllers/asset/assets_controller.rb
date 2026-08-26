# frozen_string_literal: true

class Asset::AssetsController < Asset::ApplicationController
  include Asset::AssetLoadObjectsHelper
  include EmberCloudFilesHelper
  include Asset::ActivitiesHelper
  include Asset::MkpSourceIntegrationUtil
  include PrimaryWorkspaceConcern
  include Workspace::MoveWsHelper
  include Workspace::ApiHelper

  skip_before_action :load_object, only: [:states, :hierarchy]
  around_replica_for(actions: %i[index show components contracts search])
  before_action :validate_url_params, only: [:show, :components, :contracts, :requests, :search, :hierarchy]
  before_action :load_object_sideload_properties, only: [:show]
  before_action :validate_fetch_assets, :fetch_asset_delegator, only: [:index], if: :associate_asset_methods?
  before_action :list_query_params_delegator, only: [:index]

  before_action :assign_protected, only: [:create, :update]
  before_action :build_attachments, only: [:create, :update], if: :private_api?
  before_action :set_marketplace_sources, only: [:create, :update], if: :mkp_source_integration?
  before_action :validate_move_ws_params, :sanitize_move_ws_params, only: [:move_workspace]
  before_action :validate_and_load_ci_type, only: [:hierarchy]

  def index
    fetch_assets and return if associate_asset_methods?
    super
    render_view(Asset::ConfigItemBlueprint, @items, :ok, blueprinter_options)
  end

  def hierarchy
    per_page = params[:per_page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
    order_by = params[:order_by] || Asset::AssetConstants::DEFAULT_ORDER_BY
    order_type = params[:order_type] || Asset::AssetConstants::DEFAULT_ORDER_TYPE

    hierarchical_assets = @ci_type.fetch_subtree_ci_items_per_page(
      page,
      per_page,
      nil,
      nil
    ).order("#{order_by} #{order_type}")
    add_link_header(page: (page + 1)) if hierarchical_assets.next_page.present?
    add_total_entries(hierarchical_assets.total_entries)

    render_view(Asset::ConfigItemBlueprint, hierarchical_assets, :ok, blueprinter_options)
  end

  def create
    if @item.save
      render_view(Asset::ConfigItemBlueprint, @item, :created, blueprinter_options, true, location_path)
    else
      render_custom_errors
    end
  end

  def update
    if @item.update(params[cname])
      render_view(Asset::ConfigItemBlueprint, @item, :ok, blueprinter_options)
    else
      render_custom_errors
    end
  end

  def show
    sideload_associations if @asset_filter.include_array.present?
    render_view(Asset::ConfigItemBlueprint, @item, :ok, blueprinter_options)
  end

  def destroy
    if @item.update(deleted: true)
      head :no_content
    else
      render_errors(@item.errors)
    end
  end

  def delete_forever
    if @item.update(deleted: true, trashed: true)
      SidekiqWorker.enqueue(Asset::DestroyCmdbConfigItems, { asset_ids: @item.id })
      head :no_content
    else
      render_errors(@item.errors)
    end
  end

  def restore
    @item.deleted = @item.disabled = false
    if @item.save
      head :no_content
    else
      render_errors(@item.errors)
    end
  end

  def requests
    # Here private API is intended for mobile. In this only tickets/changes will be shown.
    request_type = params[:request_type]
    if private_api?
      if request_type.present?
        render_view(Asset::RequestBlueprint, paginate_items(@item.send("unresolved_#{request_type}")), 200, {view: "unresolved_#{request_type}".to_sym,  root: request_type, meta: { count: @item.send("unresolved_#{request_type}_count")}})
      else
        # This is intended for mobile. In this only tickets/changes will be shown.
        modules = params[:type] ? [Asset::AssetConstants::TYPE_TO_MODEL_CLASS_MAPPING[params[:type].to_sym]] : CommonConstants::ATTACH_MODULES[0..1]
        render_view(Asset::RequestBlueprint, paginate_items(get_requests(modules)), 200, {view: :public_api, root: :requests, ticket_pcr_status: load_statuses })
      end
    else
      render_view(Asset::RequestBlueprint, paginate_items(get_requests(CommonConstants::ATTACH_MODULES)), 200, {view: :public_api, root: :requests, ticket_pcr_status: load_statuses })
    end
  end

  def components
    render_view(Asset::ComponentBlueprint, paginate_items(@item.cmdb_components), 200, {view: :public_api, root: :components})
  end

	def contracts
		contracts = @item.active_contracts.paginate(page: page, per_page: per_page)
		options = {view: :contracts, root: :contracts}
		options[:meta] = ListMetaBuilder.new(contracts) if private_api?
		render_view(Contract::LicenseBlueprint, contracts, :ok, options)
	end

  def issues
    render_view(Asset::ConfigItemBlueprint, @item, 200, { view: :issues })
  end

  def search
    params[:ids_to_exclude] = @asset_filter.ids_to_exclude
    items, total_matches = Asset::SearchAssets.new(current_account, current_user, params).autocomplete_search
    items = paginate_items(items) if params[:q].blank?
    render_view(Asset::ConfigItemBlueprint, items, 200, { view: :search, root: :results, meta: { count: total_matches }})
  end

  def states
    asset_states = current_account.ci_asset_states.visible.order_by_position
    render_view(Asset::CiTypeFieldValuesBlueprint, asset_states, 200, view: :private_api_index, root: :states)
	end

	def activities
		transformed_activities = map_activities((Cmdb::AssetActivities.new(@item, params).load_activities || []))
		start_token = transformed_activities.last&.delete(:start_token)
		@response_data = { activities:  transformed_activities }
		@response_data[:meta] = { start_token: start_token } if transformed_activities.present? && start_token.present?
		render '/response', status: :ok
	end

  def move_workspace
    if @item.update(params[cname])
      render_view(Asset::ConfigItemBlueprint, @item, :ok, blueprinter_options)
    else
      render_custom_errors
    end
  end

  private

  def scoper
    current_account.config_items.includes([:sources, :source_mappings])
  end

  def fetch_assets
    params['search_term'].present? ? search_request_items : send("load_#{params['filter_type']}")
    render_view(Asset::ConfigItemBlueprint, @items, 200, {view: :fetch_assets, user_needed: action_name.to_sym == :fulfill_assets, root: :assets, meta: (ListMetaBuilder.new(@items))})
  end

  def associate_asset_methods?
    private_api? && Asset::AssetConstants::FILTER_TYPE.include?(params['filter_type'])
  end

  def populate_asset_state_and_level_field(ci_type_id, state_id)
    @level_fields_mapping = Cmdb::CiType.level_fields_mapping(ci_type_id)
    @asset_states = Cmdb::CiTypeFieldValues.find_by(state_id: state_id).name if state_id.present?
  end

  def populate_domain_names(domain_ids)
    return if domain_ids.blank?
    @domain_names = current_account.domains.where(id: Array(domain_ids)).pluck(:id, :name).to_h
  end

  def load_object
    @item = scoper.permissible(current_user).find_by(display_id: params[:id])
    log_and_render_404 and return unless @item
    check_active_asset if update? || destroy?
  end

  def check_active_asset
    render_errors({id: :inactive_asset}) and return unless @item.is_active?
  end

  def load_object_sideload_properties
    return unless @item && sideload_options.include?('type_fields')

    if @item.hardware?
      state_id = @item.cmdb_ci_level_0_field.integer_ci_01
      domain_id = @item.cmdb_ci_level_0_field.bigint_ci_03
      populate_domain_names domain_id
    end
    populate_asset_state_and_level_field(@item.ci_type_id, state_id)
  end

  def load_objects
    @items = asset_records
    return if filter_assets_v1? && @items.nil? # Rendering request error is handled in helper. Remove this line on backward compatability cleanup.
    load_type_fields_properties(@items) if @items.present? && sideload_options.include?('type_fields')
    add_link_header(page: (page + 1)) if @items.next_page.present?
    add_total_entries(@items.total_entries)
  end

  def load_type_fields_properties(results)
    state_ids, domain_ids = Set.new, Set.new
    ci_type_ids = Set.new(results.map(&:ci_type_id))
    results.select { |ci| ci.hardware? }.each do |ci|
      state_ids << ci.cmdb_ci_level_0_field&.integer_ci_01
      domain_ids << ci.cmdb_ci_level_0_field&.bigint_ci_03
    end
    @asset_states = Cmdb::CiTypeFieldValues.select([:state_id, :name]).where(['state_id in (?)', state_ids]).each_with_object({}) { |rec, obj| obj[rec.state_id] = rec.name }
    populate_domain_names domain_ids
    @level_fields_mapping = Cmdb::CiType.level_fields_mapping(ci_type_ids)
    sideload_options.each { |_association| increment_api_credit_by(2) }
  end

  def sideload_associations
    @asset_filter.include_array.each { increment_api_credit_by(1) }
  end

  # Validation methods - START
  # Validate for Create and Update
  def validate_params
    params[cname].delete('workspace_id') if Workspace.single_workspace_mode
    ParamsHelper.assign_and_clean_params(Asset::AssetConstants::API_FIELD_MAPPING_INVERT, params[cname])
    return unless valid_asset_type_id? && valid_asset_type?
    load_type_fields
    if params[cname].key?(:level_field_attributes)
      permitted_level_fields = @level_fields_mapping[@ci_type_id.to_i].map { |field| field['name'] }
      permitted_level_fields.concat(Asset::AssetConstants::FINANCE_FIELDS) # depreciation_id and salvage
      permitted_level_fields.concat(Asset::AssetConstants::D42_API_TYPE_FIELDS) if RequestStore.read(:channel_api)
    end
    accessor_hash = {'level_field_attributes' => permitted_level_fields}
    accessor_hash['mkp_app_ids'] = Asset::AssetConstants::MKP_APP_IDS if RequestStore.read(:channel_api)
    params[cname] = params[cname].permit(*permitted_fields, accessor_hash)
    params[:ci_type] = @ci_type
    asset_filter = validator.new(params, @item, string_request_params?)
    render_custom_errors(asset_filter, true) unless asset_filter.valid?
  end

  def permitted_fields
    fields = Asset::AssetConstants.default_fields
    fields |= [:attachments, :shared_attachments, cloud_attachments: [:attachment_url, :name, :provider]] if private_api? && (create? || update?)
    fields |= Asset::AssetConstants::D42_API_FIELDS if RequestStore.read(:channel_api)
    fields |= ['created_at'] if create? && partner_migration?
    fields
  end

  def validator
    Asset::AssetValidation
  end

    def filter_validator
      Asset::AssetFilterValidation
    end

		def valid_asset_type_id?
			@ci_type_id = params[cname][:ci_type_id]
			render_errors({ asset_type_id: :blank }) and return false if action_name.to_sym == :create && @ci_type_id.nil?
			render_errors({ asset_type_id: :datatype_mismatch} , { expected_data_type: Integer }) and return false if !@ci_type_id.respond_to?(:to_i) || (@ci_type_id && !@ci_type_id.integer?)
			@ci_type_id = @item.ci_type_id if @ci_type_id.blank? && @item.present?
			true
		end

		def valid_asset_type?
			@ci_type = Cmdb::CiType.find_from_cache({ id: @ci_type_id}, true)
			render_errors({ asset_type_id: :invalid_ci_type}, {ci_type: @ci_type_id}) and return false if @ci_type.nil?
			render_errors({ asset_type_id: :disabled_ci_type}, {ci_type: @ci_type_id}) and return false if @ci_type.disabled?
			true
		end

  def load_type_fields
    @level_fields_mapping = Cmdb::CiType.level_fields_mapping(@ci_type_id)
  end

  def sanitize_params
    asset_delegator = Asset::AssetDelegator.new(params[cname], params[:action], @item)
    render_custom_errors(asset_delegator, true) and return unless asset_delegator.valid?
    prepare_array_fields(%w(attachments))
    build_attachment_attributes
    params[cname][:impact] = Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY.key(params[cname][:impact]) if params[cname][:impact]
    params[cname][:usage_type] = Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key(params[cname][:usage_type]) if params[cname][:usage_type]
    if params[cname].key?(:user_email)
      params[cname].delete(:user_email)
      params[cname][:user_id] = asset_delegator.user_from_email.id if asset_delegator.user_from_email.present?
    end
    asset_state_field = asset_delegator.special_fields[:default_asset_state]
    map_asset_state(asset_state_field) if asset_state_field
    set_department_and_user_id(asset_delegator.department_id_from_name, asset_delegator.user_id) if RequestStore.read(:channel_api) && params[cname].key?(:department_name)
    return unless params[cname][:level_field_attributes]
    set_product_id(asset_delegator.product_id_from_name, asset_delegator.special_fields[:default_product]) if RequestStore.read(:channel_api) && params[cname][:level_field_attributes].key?(:product)
    fields_to_create_values = asset_delegator.type_fields.where(field_type: %w[default_os default_domain]).group_by(&:field_type)
    os_field = fields_to_create_values['default_os']&.first
    create_os_entry(os_field,  params[cname][:level_field_attributes][os_field.name.to_sym]) if os_field && params[cname][:level_field_attributes][os_field.name.to_sym]
    domain_field = fields_to_create_values['default_domain']&.first
    create_domain_entry(domain_field, params[cname][:level_field_attributes][domain_field.name.to_sym].downcase.strip) if domain_field && params[cname][:level_field_attributes][domain_field.name.to_sym]
    params[cname][:level_field_attributes][asset_state_field] = @asset_states.keys.first if params[cname][:level_field_attributes][asset_state_field]
    health_field = "health_#{Cmdb::CiType.services.id}"
    health = params[cname][:level_field_attributes][health_field]
    (params[cname][:level_field_attributes][health_field] = Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY.key(health.parameterize('_'))) if health.present?
    # salvage and depreciation_id are given by the user inside type fields but it is moved to the parent hash since they are present in config_item table
    Asset::AssetConstants::FINANCE_FIELDS.each { |key| params[cname][key] = params[cname][:level_field_attributes].delete(key) if params[cname][:level_field_attributes].key?(key) }
  end

  def assign_protected
    return unless @attachments && !private_api?
    build_normal_attachments(@item, @attachments)
  end

  def build_attachment_attributes
    @attachments = params[cname].delete(:attachments)
    @attachments = @attachments.map { |att| { resource: att } } and return if @attachments && !private_api?
    @cloud_attachments = params[cname].delete(:cloud_attachments)
    @shared_attachments = params[cname].delete(:shared_attachments)
  end

  def build_attachments
    associate_attachments(@attachments) if @attachments
    build_cloud_files_attachments(@item, @cloud_attachments) if @cloud_attachments
  end

  def set_department_and_user_id(department_id_from_name, user_id)
    params[cname].delete(:department_name)
    params[cname][:department_id] = department_id_from_name
    params[cname][:user_id] = user_id
  end

  def set_product_id(product_id_from_name, product_level_field)
    params[cname][:level_field_attributes].delete(:product)
    params[cname][:level_field_attributes][product_level_field] = product_id_from_name
  end

  def valid_content_type?
    return true if super
    allowed_content_types = ApiConstants::ALLOWED_CONTENT_TYPES_WITH_ATTACHMENTS[action_name.to_sym]
    allowed_content_types.include?(request.content_mime_type.ref)
  end

  # Validate for Index
  def validate_filter_params
    return if associate_asset_methods?
  	params.permit(permissible_filter_params)
    @asset_filter = filter_validator.create(params.merge(cname: cname, channel_api: channel_api?))
    render_errors(@asset_filter.errors, @asset_filter.error_options) unless @asset_filter.valid?
  end

  def permissible_filter_params
    permissible_params = ApiConstants::DEFAULT_INDEX_FIELDS + Asset::AssetConstants::INDEX_FIELDS
    permissible_params += Asset::AssetConstants::MOBILE_API_FIELDS if private_api?
    permissible_params += Asset::AssetConstants::INDEX_FILTER_FIELDS if current_account.itam_list_api_enhancement?
    if params[:query].present?
      permissible_params -= Asset::AssetConstants::EXCLUDED_FIELDS_FOR_FILTER_V1
    elsif (params[:search].present? || params[:filter].present?) && !private_api?
      permissible_params -= Asset::AssetConstants::EXCLUDED_FIELDS_FOR_SEARCH_WITH_FILTER
      permissible_params << "per_page" if current_account.asset_filter_page_limit?
    end
    permissible_params << "workspace_id"
    permissible_params
  end

  def list_query_params_delegator
    asset_delegator = Asset::FilterAssetDelegator.new(params)
    render_custom_errors(asset_delegator, true) and return unless asset_delegator.valid?
  end

  # Validate for Show
  def validate_url_params
    params.permit(permissible_url_params)
    @asset_filter = Asset::AssetFilterValidation.create(params)
    render_errors(@asset_filter.errors, @asset_filter.error_options) unless @asset_filter.valid?
  end

  def permissible_url_params
    permissible_params = ApiConstants::DEFAULT_PARAMS.dup
    if show?
      permissible_params += Asset::AssetConstants::SHOW_FIELDS
      permissible_params += Asset::AssetConstants::MOBILE_API_FIELDS if private_api?
    elsif private_api? && params[:action] == 'requests'
      permissible_params += Asset::AssetConstants::REQUESTS_FIELDS + ApiConstants::PAGINATE_FIELDS
      permissible_params += Asset::AssetConstants::TYPE_FIELDS if is_native_mobile?
    elsif params[:action].eql?('search')
      permissible_params += Asset::SearchAssets::AUTOCOMPLETE_SEARCH_PARAMS
    elsif private_api? && params[:action].eql?('hierarchy') # validate for hierarchy endpoint
      permissible_params += Asset::AssetConstants::MOBILE_API_FIELDS + Asset::AssetConstants::HIERARCHY_FIELDS + ApiConstants::DEFAULT_INDEX_FIELDS
    else
      permissible_params += ApiConstants::PAGINATE_FIELDS
    end
    permissible_params
  end

  def validate_and_load_ci_type
    @ci_type = Cmdb::CiType.find_from_cache({ id: params[:asset_type_id] }, true)
    render_errors({ asset_type_id: :invalid_ci_type }, { ci_type: params[:asset_type_id] }) and return unless @ci_type
  end

  def sanitize_move_ws_params
    sanitize_ws_move_parameters(:manage_ci, :agent_id, true)
  end

  def validate_move_ws
    params[cname] = params.require(cname).permit(*([:workspace_id, :group_id, :agent_id]))
  end

  def validate_fetch_assets
    constant = "Asset::AssetConstants::#{params['filter_type'].upcase}_FIELDS"
    params.permit(*constant.constantize, *ApiConstants::DEFAULT_INDEX_FIELDS)
    @asset_list = Asset::AssetFilterValidation.create(params)
    render_errors(@asset_list.errors, @asset_list.error_options) unless @asset_list.valid?
  end

  def fetch_asset_delegator
    asset_delegator = Asset::FetchAssetDelegator.new(params)
    render_custom_errors(asset_delegator, true) and return unless asset_delegator.valid?
    @ticket = asset_delegator.ticket
    @ci_type = asset_delegator.ci_type if asset_delegator.ci_type
    @requester = asset_delegator.user if asset_delegator.user
  end
  # Validation methods - END

  def create_os_entry(os_field, os_value)
    os_field.picklist_values.create(value: os_value)
  end

  def create_domain_entry(domain_field, domain_name)
    params[cname][:level_field_attributes][domain_field.name.to_sym] = current_account.domains.find_or_create_by(name: domain_name).id
    @domain_names = { params[cname][:level_field_attributes][domain_field.name.to_sym] => domain_name }
  end

  def map_asset_state(asset_state_field)
    state_name = params[cname][:level_field_attributes][asset_state_field]&.strip if params[cname][:level_field_attributes] && params[cname][:level_field_attributes][asset_state_field]
    state_name = @item.state_name if state_name.blank? && params[:action] == 'update'
    @asset_states = Cmdb::CiTypeFieldValues.where(name: state_name).pluck(:state_id, :name).to_h
  end

  def blueprinter_options
    options = if index? || params[:action] == 'hierarchy'
      { root: :assets, view: :public_api_index, association: params[:association].to_s.to_bool }
    else
      view = private_api? ? :private_api_show : :public_api_show
      { root: :asset, view: view, association: params[:association].to_s.to_bool }
    end
    if show_type_fields?
      options.merge!(type_field_render_options)
    else
      sideload_options.include?('source_asset_ids') ? options.merge!(source_asset_ids: true) : options
    end
  end

  def type_field_render_options
    {
      type_fields: show_type_fields?,
      level_fields_mapping: @level_fields_mapping,
      asset_states: @asset_states,
      domain_names: @domain_names,
      hardware_id: Cmdb::CiType.hardware.id
    }
  end

  def show_type_fields?
    @_show_type_fields ||= (create? || update? || sideload_options.include?('type_fields'))
  end

  def location_path
    'api_asset_url'
  end

  def sideload_options
    (@asset_filter&.include_array) || []
  end

  def feature_name
    (action_name.to_sym == :contracts) ? FeatureConstants::LICENSES : FeatureConstants::CMDB
  end

  def get_order_clause
    order_type = params[:order_type] || Asset::AssetConstants::DEFAULT_ORDER_TYPE
    if params[:order_by].present? # results order might be inconsistent with non-uniq column, sorting with another uniq column by order-type either default or from param.
      "#{params[:order_by]} #{order_type}, #{Asset::AssetConstants::DEFAULT_ORDER_BY} #{order_type}"
    else
      "#{Asset::AssetConstants::DEFAULT_ORDER_BY} #{order_type}"
    end
  end

  # Overridden in /components/asset/app/controllers/asset/services_controller.rb since this will also fetch the permanently deleted asset till the worker destroys it when params[:trashed] is set.
  def get_conditions
    global_ws = params[:workspace_id].present? && params[:workspace_id].to_i.in?([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::WORKSPACE_DISPLAY_ID_ZERO])
    workspace_condition = (params[:workspace_id].present? && !(global_ws)) ?
                          ActiveRecord::Base.sanitize_sql_array([' AND cmdb_config_items.workspace_id = ?', params[:workspace_id]]) : nil
    conditional_clause = current_account.itam_list_api_enhancement? ? [workspace_condition, filter_conditions].compact.join : workspace_condition
    (params[:trashed] == 'true') ? ["(cmdb_config_items.deleted = 1 OR cmdb_config_items.disabled = 1) #{conditional_clause}"] : ["#{active_assets_condition(conditional_clause)}"]
  end

  def active_assets_condition(wkp_condition)
    active_assets_clause = 'cmdb_config_items.deleted = 0 AND cmdb_config_items.disabled = 0'
    wkp_condition.present? ? "#{active_assets_clause} #{wkp_condition}" : active_assets_clause
  end

  def filter_conditions
    conditions = []
    conditions << ActiveRecord::Base.sanitize_sql_array([' AND cmdb_config_items.ci_type_id = ?', params[:asset_type_id]]) if params[:asset_type_id].present?
    conditions << location_filter_condition if params.key?(:location_id)
    conditions << ActiveRecord::Base.sanitize_sql_array([' AND cmdb_config_items.roots_ref_id = ? AND cmdb_ci_level_0_fields.integer_ci_01 = ?', Cmdb::CmdbConstants::CI_TYPES[:hardware], Account.current.cached_asset_states[params[:asset_state].strip]]) if params[:asset_state].present?
    conditions.join
  end

  def location_filter_condition
    if params[:location_id].present?
      ActiveRecord::Base.sanitize_sql_array([' AND cmdb_config_items.location_id = ?', params[:location_id]])
    else
      ActiveRecord::Base.sanitize_sql_array([' AND cmdb_config_items.location_id IS NULL'])
    end
  end

  def join_clause
    params[:asset_state].present? ? :cmdb_ci_level_0_field : nil
  end

  def asset_preloads
    return [] if sideload_options.blank?
    Asset::AssetConstants::TYPE_FIELDS_PRELOAD if sideload_options.include?('type_fields')
  end

  def es_models
    if asset_preloads.present?
      # deep_dup will not work well with Arrays (till Rails 4 - https://apidock.com/rails/Hash/deep_dup#1534-This-method-does-not-correctly-dup-arrays),
      # so be sure while modifying the ASSET_ASSOCIATIONS constant and for
      # the same reason why 'associations' array is not defined in the constant
      es_model_hash = Asset::AssetConstants::ASSET_ASSOCIATIONS.deep_dup
      es_model_hash['configitem'][:associations] = asset_preloads
      es_model_hash
    else
      Asset::AssetConstants::ASSET_ASSOCIATIONS
    end
  end

  def es_params
    es_params = {
      trashed:        ((params[:trashed] == 'true') ? true : false),
      sort_by:        params[:order_by] || Asset::AssetConstants::DEFAULT_ORDER_BY,
      sort_direction: params[:order_type] || Asset::AssetConstants::DEFAULT_ORDER_TYPE,
      page: page # for offset calculation in search-service side
    }
    fq = Workspace::PermissibleQuery::AssetsGlobalSearch.build(current_user).to_s
    es_params[:freshquery] = fq if fq.present?
    es_params
  end

  def set_custom_errors(item = @item)
    ErrorHelper.rename_error_fields(Asset::AssetConstants::API_FIELD_MAPPING, item)
  end

  def search_request_items
    load_loaner_filter and return if @ticket&.loaner_service_request?
    args = get_search_args
    args.merge!(ci_type_id: params[:ci_type_id]) if params[:ci_type_id]
    args.merge!(user_id: params[:requester_id]) if params[:requester_id]
    args.merge!(usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('permanent')) if @ticket&.service_request?
    @items, _total_matches = Asset::SearchAssets.new(current_account, current_user, args).autocomplete_search
  end

  def get_search_args
    {
      q: params[:search_term],
      qf: Cmdb::CmdbHelper::ES_V2_DISPLAY_ORDER_VS_COL_HASH.key(params[:order_by] || Asset::AssetConstants::DEFAULT_FULFILL_ORDER_BY),
      ids_to_exclude: params[:filter_type].eql?('fulfill_filter') ? fulfill_search_exclude_ids : @ticket&.config_items&.pluck(:display_id),
      page: params[:page],
      per_page: params[:per_page],
      sort_order: params[:order_type] || Asset::AssetConstants::DEFAULT_FULFILL_ORDER_TYPE,
      dialog_search: false,
      associations: [:department, :location]
    }
  end

  def fulfill_search_exclude_ids
    return @ticket.config_items.where(roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).pluck(:display_id) if @ci_type.is_hardware?
    current_account.config_items.joins(:cmdb_ci_level_0_field).where("cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.quantity_field.to_s} = ? and cmdb_config_items.roots_ref_id = ?", 0, Cmdb::CmdbConstants::CI_TYPES[:consumable]).pluck(:display_id)
  end

  def load_fulfill_filter
    ids_to_exclude = @ci_type.is_consumable? ? [] : @ticket.config_items.where(roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).ids
    @items = scoper.fulfill_request_items(@ci_type, params[:product_id]).exclude_assigned_items(ids_to_exclude).permissible(current_user).active.paginate(page: params[:page] || 1, per_page: params[:per_page] || 30)
  end

  def load_ticket_filter
    @usage_type = [Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('permanent')]
    @usage_type << Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('loaner') if @requester && params[:source] == 'mkp' || @ticket.nil? && !@requester && !@ci_type_id || @ticket && !@ticket.service_request? && !@requester && !@ci_type
    ids_to_exclude = @ticket ? @ticket.config_items.ids : []
    @items = scoper.fetch_assets(@usage_type, @ci_type, @requester).exclude_assigned_items(ids_to_exclude).permissible(current_user).active.paginate(page: params[:page] || 1, per_page: params[:per_page] || 30)
  end

  def load_loaner_filter
    @req_item = @ticket.get_requested_loaner_item
    location_id = @req_item.location_id
    ids_to_exclude = get_reserved_assets
    @items = scoper.loaner_assets(@req_item.item.ci_type_id, @req_item.item.product_id, location_id, params[:search_term]).permissible(current_user).active.exclude_assigned_items(ids_to_exclude).paginate(page: params[:page] || 1, per_page: params[:per_page] || 30)
  end

  def get_reserved_assets
    from = @req_item.from_date
    to = @req_item.to_date
    current_account.cmdb_requests.where(["cmdb_requests.requestable_type = 'Catalog::RequestedItem' and cmdb_requests.from_date < ? && cmdb_requests.to_date > ?", to, from]).uniq.pluck(:item_id)
  end

  def error_options_mappings
    Asset::AssetConstants::API_FIELD_MAPPING
  end

  def load_statuses
    ticket_pcr_status = {}.tap do |hsh|
      ticket_statuses = current_account.ticket_status_values_from_cache.each_with_object({}) do |rec, obj|
        obj[rec.status_id] = rec.name
      end
      TicketConstants::TICKET_MODELS.each do |ticket_model|
        hsh[ticket_model] = ticket_statuses
      end
    end

    ticket_pcr_status['Helpdesk::ArchivedDB::Ticket'] = current_account.ticket_status_values_from_cache.each_with_object({}) do |rec, obj|
      obj[rec.status_id] = rec.name
    end

    %i(problem change release).each do |mod|
      statuses = Itil::Status.get_status_from_cache(current_account, mod)
      k = statuses.first.custom_field_type.split('Field').first

      ticket_pcr_status[k] = statuses.each_with_object({}) do |rec, obj|
        obj[rec.status_id] = rec.name
      end
    end

    ticket_pcr_status
  end

  def get_requests(req_type = [])
    @item.cmdb_requests.includes(:requestable).where(requestable_type: req_type).order(:id)
  end

  def set_marketplace_sources
    source = Cmdb::CmdbHelper::MKP_APP_AUTHORS.key(mkp_app_name)
    @item.from_mkp_discovery = true
    RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[source]
  end

  def map_activities(activities)
		activities.each do |act|
			act[:created_at] = Time.zone.parse(act[:created_at]).utc.iso8601
      act[:content] = sanitize_data(act[:content], true)
      act[:sub_contents] = sanitize_data(act[:sub_contents], false)
			act.except!(:timestamp, :before_time)
		end
	end

  def self.wrap_params
    [:asset, exclude: [], format: [:json, :multipart_form]]
  end

  wrap_parameters(*wrap_params)
end
