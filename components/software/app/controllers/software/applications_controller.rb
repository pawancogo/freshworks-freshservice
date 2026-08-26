# frozen_string_literal: true

class Software::ApplicationsController < Software::ApplicationController
	include Software::ApplicationSearch
	include Cmdb::ApiCmdbHelper
  include Software::CmdbApplicationHelper
  include Workspace::MoveWsHelper
  include Workspace::ApiHelper
  include GettingStarted::AccountOnboardingConcern

  skip_before_action :load_object, only: [:bulk_destroy, :check_saas_feature, :move_discovered_apps_to_in_review, :saas_app_stats]
	before_action :validate_url_params, only: [:show, :installations, :licenses]
	before_action :set_field_mapping, only: [:create, :update, :destroy, :move_workspace]
	before_action :validate_params, :sanitize_params, :fix_app_status, :delegator_validation, only: [:create, :update]
	before_action :load_category, :load_bulk_update_objects, :remove_saas_ignored_system_objects, only: [:update]
	before_action :fix_author_type, :build_object, only: [:create]
	before_action :validate_bulk_delete_params, :load_objects, :add_additional_credits, :validate_invalid_ids, :check_contract_associations, only: [:bulk_destroy]
  before_action :check_for_licenses, only: [:destroy]
  before_action :validate_move_ws_params, :sanitize_move_ws_params, only: [:move_workspace]
  after_action :save_onboarding_progress, only: [:create], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service

	def index
		super
		render_view(Software::ApplicationBlueprint, @items, 200, construct_options(:applications))
	end

	def show
		render_view(Software::ApplicationBlueprint, @item, 200, construct_options(:application))
	end

	def installations
		data = paginate_items(@item.application_installations.preload({"config_item" => ["user","department"]}))
		render_view(Software::ApplicationInstallationBlueprint, data, 200, construct_options(:installations))
	end

	def licenses
		if private_api?
			get_active_licenses
			data = @items
		else
			data = paginate_items(@item.licenses.exclude_archived_ws)
		end
		render_view(Contract::LicenseBlueprint, data, 200, construct_options(:licenses))
	end

	def create
		if @item.save(validate: require_validation?)
			render_view(Software::ApplicationBlueprint, @item, 201, { view: :public_api_show, root: :application })
		else
			render_custom_errors
		end
	end

	def update
		if @bulk_update
			succeeded = []
			failed = []
			@valid_applications.each do |app|
				app.set_category
				app.attributes = params[cname].slice(:status_id, :category_id)
				if app.save(validate: false)
					@http_statuses[HTTP::Status::OK] ||= true
					succeeded << app
				else
					failed << construct_failed_app_hash(app)
				end
			end
			# Handling invalid app ids
			@invalid_application_ids.each do |invalid_app_id|
				failed << construct_invalid_app_id_hash(invalid_app_id)
			end
			@restricted_application.each do |restricted_app_id|
				failed << construct_restricted_app_hash(restricted_app_id)
			end
			succeeded_data = Software::ApplicationBlueprint.render_as_hash succeeded, view: :private_api_show
			@response_data = { applications: {} }
			@response_data[:applications][:succeeded] = succeeded_data
			@response_data[:applications][:failed] = failed
			status = ((@http_statuses.size > 1) ? :multi_status : @http_statuses.first[0])
			render "/response",status: status
		else
      @item.attributes = params[cname]
      if @item.save(validate: require_validation?)
				render_view(Software::ApplicationBlueprint, @item, 200, { view: :public_api_show, root: :application })
			else
				render_custom_errors
			end
		end
	end

	def move_workspace
		@item.attributes = params[cname]
		if @item.save
			render_view(Software::ApplicationBlueprint, @item, 200, { view: :public_api_show, root: :application })
		else
			render_custom_errors
		end
	end

  def destroy
    begin
      deleted_at_time = Time.now.utc
      @item.update_columns(deleted: true, updated_at: deleted_at_time)
      soft_delete_relationships([@item.id])
      SidekiqWorker.enqueue(Software::DestroyCmdbApplications, {deleted_at: deleted_at_time})
      head 204
    rescue StandardError
      render_custom_errors
    end
  end

	def bulk_destroy
		@response_data, deleted_objs = [], []
		http_statuses = {}
		http_statuses[ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found]] ||= true if @invalid_id_errors.present?
		http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true if @failed_objects.present?
		if @items.present?
			soft_delete_relationships(@items.map(&:id))
			deleted_at_time = Time.now.utc
			http_statuses[HTTP::Status::NO_CONTENT] ||= true
			deleted_objs = @items.map{|item|  {id: item.id, http_code: HTTP::Status::NO_CONTENT }}
			@items.update_all(deleted: true, updated_at: deleted_at_time)
			SidekiqWorker.enqueue(Software::DestroyCmdbApplications, {deleted_at: deleted_at_time})
		end
		@response_data.concat(deleted_objs, @invalid_id_errors, @failed_objects)
		status = ((http_statuses.size > 1) ? :multi_status : http_statuses.first[0])
		render '/response', status: status
	end

  def summary
    @response_data = @item.summary
    render "/response"
  end

  def move_discovered_apps_to_in_review
    total_apps_to_update = params[:discovered_with_publisher].to_i
    wargs = {
    	total_apps_to_update: total_apps_to_update,
    	user_id: current_user.id
    }
    SidekiqWorker.enqueue(Software::DiscoveredApplicationsToReview, wargs) if total_apps_to_update > 0
    @response_data = { success: true }
    render '/response', status: :accepted
  end

  # TODO: Should be removed after referring the existing usage by Orchestrator service to features/filter
  def check_saas_feature
    @response_data = { saas_app_management: current_account.saas_management_enabled?, pod: PodConfig['CURRENT_POD'] }
    render '/response'
  end

  def saas_app_stats
    @response_data = apps_and_users_count
    render "/response"
  end

	private

	def scoper
    current_account.cmdb_applications.permissible(current_user)
	end

	def load_object(items=scoper)
		if update? && params[:id] == "bulk"
			@bulk_update = true 
		else
			super(items)
		end
	end

	def load_objects
		records = scoper
		records = records.where(workspace_id: params[:workspace_id]) if !private_api? && validatable_workspace_id.present?
		if action_name.to_sym.eql?(:bulk_destroy)
			@input_ids = params[:ids].split(',').map{|id| id.to_i}
			render_request_error(:max_application, 400) and return if (@input_ids.size > Software::ApplicationConstants::MAX_BULK_ITEMS)
			@invalid_ids = @input_ids.select(&:negative?) #marking negative ids as invalid.
			@input_ids = @input_ids - @invalid_ids
			@items = current_account.cmdb_applications.where(id: @input_ids).where(workspace_id: current_user.user_workspace_ids(:delete_ci))
		else
		  	filter_params = {
					wf_page: 		page,
					wf_per_page: 	per_page,
					order_type: 	params[:order_type] || Software::ApplicationConstants::DEFAULT_ORDER_TYPE,
					order_by: 		params[:order_by] 	|| Software::ApplicationConstants::DEFAULT_ORDER_BY,
          includes:  [:application_category, :sources]
				}
			view = view_name
			filter_params[:includes] |= [:sources] unless view == :private_api_index
			filter_params[:includes] |= private_api? ? ((view == :private_api_index) ? [:manufacturer, :manager] : [:manufacturer, manager: :avatar]) : []
			filter_params[:filter] = params[:filter] if params[:filter].present?
      params[:discovered_view] = params[:discovered_view].eql?('true') if params[:discovered_view].present?
			if params[:search_term].present?
				results = es_search(filter_params,params[:search_term])
			else
				results = records.filter_records(params: filter_params, filter: 'Cmdb::Filters::ApplicationFilter' )
			end
			add_link_header(page: (page + 1)) if results.next_page.present?
			add_total_entries(results.total_entries)
			# results will return ActiveRecord::Relation object, need to convert into an Array
			# to access decorator methods. ActiveRecord::Relation throws no method error for decorator metods.
			@items = results[0..(per_page - 1)]
		end
	end

	# Validation methods - START
	
	# Validate for Index
	def validate_filter_params
		params[:workspace_id] = params[:workspace_id].to_i if params[:workspace_id]
		permitted_fields = ApiConstants::DEFAULT_INDEX_FIELDS - %w[order_by order_type]
		permitted_fields |= ApiConstants::WORKSPACE_FIELD
    permitted_fields |= Software::ApplicationConstants::DEVICE42_INDEX_FIELDS if RequestStore.read(:channel_api)
		private_api? ? params.permit(Software::ApplicationConstants::INDEX_FIELDS, ApiConstants::DEFAULT_INDEX_FIELDS) : params.permit(*permitted_fields)
      	@app_filter = Software::ApplicationFilterValidation.new(params)
	   	render_errors(@app_filter.errors, @app_filter.error_options) unless @app_filter.valid?
	end

	# Validate for Show, Installations and Licenses
	def validate_url_params
		if action_name.to_sym == :show
			params.permit(ApiConstants::DEFAULT_PARAMS)
		elsif private_api?
			params.permit((action_name.to_sym == :licenses) ? Software::ApplicationConstants::LICENSES_FIELDS : ApiConstants::DEFAULT_INDEX_FIELDS)
		else
			params.permit(ApiConstants::DEFAULT_INDEX_FIELDS - Software::ApplicationConstants::EXCLUDED_DEFAULT_INDEX_FIELDS)
		end
	    @app_filter = Software::ApplicationFilterValidation.new(params)
	   	render_errors(@app_filter.errors, @app_filter.error_options) unless @app_filter.valid?
	end

  def accessible_permit_keys
    permittable_params | ApiConstants::DEFAULT_PARAMS | ((create? && partner_migration?) ? ['created_at'] : [])
  end

  # Validate for Create / Update
  def validate_params
    ParamsHelper.assign_and_clean_params(@api_field_mapping.invert, params[cname]) unless @bulk_update
    # to suppress manufacturer_id while it is from freshservice application.  Since frontend(Ember code) can't able to pass this as nil.
    params[cname].delete('manufacturer_id') if(private_api? && params[cname][:manufacturer_name].present?)
    @app_filter = Software::ApplicationFilterValidation.new(params)
    build_custom_errors(@app_filter, true) unless @app_filter.valid?
    validate_usage_fields unless @app_filter.errors[:additional_data].present?
    render '/bad_request_error', status: ErrorHelper.find_http_error_code(@errors) and return if @errors
  end

  def permittable_params
    return Software::ApplicationConstants::BULK_UPDATE_FIELDS if @bulk_update
    permittable_fields = private_api? ? Software::ApplicationConstants::ALL_PRIVATE_FIELDS : Software::ApplicationConstants::ALL_FIELDS # validate if fields are visible if customer has no feature (https://github.com/freshdesk/itildesk/pull/4994/files?file-filters%5B%5D=.hbs&file-filters%5B%5D=.js&file-filters%5B%5D=.rb#r454266596)
    if ParamsHelper.hash_like?(params[cname][:additional_data])
  		permittable_fields |= Software::ApplicationConstants::ADDITIONAL_DATA_HASH 
  	else
  		permittable_fields |= Software::ApplicationConstants::ADDITIONAL_DATA
  	end
    permittable_fields |= Software::ApplicationConstants::DEVICE42_FIELDS if RequestStore.read(:channel_api)
    current_account.saas_management_enabled? ? permittable_fields + Software::ApplicationConstants::SAAS_APP_MGMT_FIELDS : permittable_fields
  end

  def bulk_request_size
    @input_ids.size
  end

	def validate_bulk_delete_params
		params.permit(Software::ApplicationConstants::BULK_DELETE_FIELDS, ApiConstants::DEFAULT_PARAMS)
		render_errors({:ids => :missing_field}) if params[:ids].blank?
	end

	def sanitize_params
	  	if @bulk_update
	  		params[cname][:ids] = params[cname][:ids].uniq if params[cname].key?(:ids)
	  		@http_statuses = {} 
		else
			params[cname][:application_type] = Cmdb::Application::APP_TYPES.key(params[cname][:application_type].to_sym) if params[cname][:application_type]
			params[cname][:category_name] = (params[cname].delete(:category) || "") if params[cname].key? :category # if category is null, marking it "" to nullify it.
			if params[cname][:source_list].is_a?(String)
				params[cname][:source_list] = RailsFullSanitizer.sanitize(params[cname][:source_list])
			else
				Cmdb::Application.sanitize_array(:source_list, params[cname])
			end
      sanitize_additional_data
		end
	end

  def sanitize_additional_data
    return if (additional_data = params[cname].delete(:additional_data)).blank?
    Software::ApplicationConstants::USAGE_FIELDS.each do |field|
      if field.eql? "last_sync_date"
        params[cname][field] = additional_data[field] ? Time.parse(additional_data[field]).utc : nil
      else
        params[cname][field] = additional_data[field] || []
      end
    end
  end

	def delegator_validation
		application_delegator = Software::ApplicationDelegator.new(params[cname], @item, action, channel_api?)
		render_custom_errors(application_delegator, true) unless application_delegator.valid?
	end

	# Validation methods - END

  def require_validation?
    return false if RequestStore.read(:channel_api) && (action_name.to_sym == :create) # skipping validation to add software with same name if already a software with same name exists under application_type: saas
    !(private_api? && params[:inline_edit].present?)
  end

  def fix_app_status
    params[cname][:status_id] = Cmdb::Application::STATUS_KEYS_BY_LABELS[(params[cname].delete(:status).try(:split) || []).join('_').to_sym] if params[cname].key? :status
  end

  def fix_author_type
    params[cname][:author_type] = Cmdb::Application::AUTHOR_TYPE[:user]
  end

	def get_active_licenses
		selects = ["cmdb_contracts.*"]
		joins = [" INNER JOIN cmdb_contract_renewals ON cmdb_contracts.id = cmdb_contract_renewals.contract_id AND cmdb_contracts.account_id = cmdb_contract_renewals.account_id "]
		conditions = ActiveRecord::Base.send(:sanitize_sql_array, [" cmdb_contract_renewals.status = ?  AND  cmdb_contract_renewals.history_type = ?", Cmdb::Contract::STATUS_KEYS_BY_TOKEN[:active], Cmdb::Contract::HISTORY_KEYS_BY_TOKEN[:current]])
		if params[:only_available].present?
			joins << ActiveRecord::Base.send(:sanitize_sql_array, [" LEFT OUTER JOIN ( select account_id, contract_id, COUNT(user_id) as used_count FROM cmdb_application_users WHERE application_id = ? GROUP BY account_id, contract_id) as cau ON cmdb_contracts.id = cau.contract_id AND cmdb_contracts.account_id = cau.account_id AND cau.contract_id is NOT NULL", @item.id])
			conditions << " AND (cau.used_count < cmdb_contract_renewals.license_count OR cau.used_count IS NULL OR cmdb_contract_renewals.license_count IS NULL)"
			selects << "cau.used_count"
		end
		archived_ws_ids = current_account.archived_ws_ids_from_cache
		conditions << " AND cmdb_contracts.workspace_id in (#{current_account.workspaces_from_cache_by_display_ids.keys.join(',')})" if archived_ws_ids.present?
		results = @item.licenses.joins(joins).preload(:current_data).where(conditions).select(selects).order(licenses_order_clause).paginate(page: page, per_page: per_page)
		add_total_entries(results.total_entries)
		@items = results[0..(per_page - 1)]
	end

	def load_category
		if @bulk_update && params[cname][:category].present?
			app_category = Cmdb::Application.find_or_create_app_category(params[cname][:category])
			if app_category.errors.present?
				render_errors({category: app_category.errors.full_messages.join(', ')}) and return
			else
				params[cname][:category_id] = app_category.id
			end
		end
	end

	def add_total_entries(total_items)
      	response.headers['X-Total-Count'] = total_items.to_s
	end

	def load_bulk_update_objects
	  	if @bulk_update
	  		@valid_applications = Cmdb::Application.where(id: params[cname][:ids]).where(workspace_id: current_user.user_workspace_ids(:manage_ci))
	  		@invalid_application_ids = params[cname][:ids] - @valid_applications.pluck(:id)
	  	end
	end

	def remove_saas_ignored_system_objects
		# if the params contain status_id and the current status is ignored and allow_status_change is false, then remove the object from the valid_applications list
		return if params[cname][:status_id].blank?
		if @bulk_update
			@restricted_application = @valid_applications.where({application_type: Cmdb::Application::APP_TYPES.key(:saas), status_id: Cmdb::Application::STATUS_KEYS_BY_LABELS[:ignored], allow_status_change: false}).ids
			@valid_applications = @valid_applications.where.not(id: @restricted_application)
		else
			# render errors if item has current status as ignored and has allow_status_change as false
			render_errors({ status_id: :application_ignore_status_change_restricted}, {code: "application_ignore_status_change_restricted"}) if @item.application_type == Cmdb::Application::APP_TYPES.key(:saas) && @item.status_id == Cmdb::Application::STATUS_KEYS_BY_LABELS[:ignored] && !@item.allow_status_change
		end
	end

	def construct_invalid_app_id_hash invalid_app_id
      	@http_statuses[ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found]] ||= true
      	{
      		id: invalid_app_id,
      		errors: { id: :invalid_id },
      		error_options: { id: { id: invalid_app_id.to_s, code: :not_found } } # not_found code renders with 404 status
      	}
	end

	def construct_restricted_app_hash(restricted_app_id)
		@http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
		{
			id: restricted_app_id,
			errors: { id: :application_ignore_status_change_restricted },
			error_options: { id: { id: restricted_app_id.to_s, code: :application_ignore_status_change_restricted } }
		}
	end

    def construct_failed_app_hash failed_app
      	@http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
      	failed_app_hash = { id: failed_app.id.to_s, errors: {}, http_code: ErrorConstants::DEFAULT_HTTP_CODE }
      	failed_app.errors.messages.each do |error_field, error_reasons|
      		failed_app_hash[:errors][error_field] = error_reasons.join(', ') #error_reasons may contain multiple validation failures for that field.
      	end
      	failed_app_hash
    end

    def paginate_items(items)
		is_array = items.is_a?(Array) # check if it is array or AR
		if action_name.to_sym == :installations
			items = items.joins(join_condition) if join_needed?
			items = items.order(order_clause)
		end
		add_total_entries(items.count)
		pagy, paginated_items = is_array ? pagy_array(items, items: per_page, page: page) : 
        pagy_countless(items, items: per_page, page: page)
		add_link_header(page: (page + 1)) if pagy.next
		paginated_items # get paginated_collection of length 'per_page'
	end

	def paginate_options(is_array = false)
		options = super(is_array)
		options.delete(:total_entries)
		options
	end

	def join_needed?
		@join_needed ||= (params[:order_by].present? && Software::AppInstallationConstants::JOIN_DEPENDENCIES.key?(params[:order_by].to_sym))
	end

	def join_condition
		joins_array = []
		order_by = params[:order_by].try(:to_sym)
		sideloads_to_join = Software::AppInstallationConstants::JOIN_DEPENDENCIES[order_by] || []
		sideloads_to_join.uniq.each do |sideload|
			sideload_info = Software::AppInstallationConstants::JOIN_INFO[sideload]
			joins_array << " #{sideload_info[:join_type]} JOIN #{sideload_info[:table]} ON #{sideload_info[:join_col]} = #{sideload_info[:table]}.id AND cmdb_application_installations.account_id = #{sideload_info[:table]}.account_id "
		end
		joins_array.join(' ')
	end

	def licenses_order_clause
		order_by_col = Software::ApplicationConstants::ORDER_BY_MAPPING.fetch(params[:order_by], params[:order_by]) || Software::ApplicationConstants::LICENSES_DEFAULT_ORDER_BY
		order_type = params[:order_type] || Software::ApplicationConstants::LICENSES_DEFAULT_ORDER_TYPE
		"#{(Software::ApplicationConstants::DELEGATED_LICENSE_FIELDS.include?(order_by_col) ? 'cmdb_contract_renewals' : 'cmdb_contracts')}.#{order_by_col} #{order_type}"
	end

	def order_clause
		order_by = params[:order_by].try(:to_sym)
		order_by_table = Software::AppInstallationConstants::JOIN_INFO[Software::AppInstallationConstants::ORDER_BY_JOIN_MAPPING.fetch(order_by, order_by)].try(:[], :table) || "cmdb_application_installations"
		order_by_col = Software::AppInstallationConstants::ORDER_BY_MAPPING.fetch(order_by, ((join_needed? && order_by) ? "name" : order_by)) || Software::AppInstallationConstants::DEFAULT_ORDER_BY
		order_type = params[:order_type] || Software::AppInstallationConstants::DEFAULT_ORDER_TYPE
		{ "#{order_by_table}.#{order_by_col}" => order_type }
	end

	def view_name
      private_api? ? :"private_api_#{action_name.to_sym}" : :"public_api_#{action_name.to_sym}"
	end

	def feature_name
		( action_name.to_sym == :licenses ) ? FeatureConstants::LICENSES : FeatureConstants::CMDB
	end 

  def construct_options(root_name)
    options = {view: view_name, root: root_name}
    if private_api?
      options[:meta] = construct_meta
      options[:app_license_count] = load_license_count if show?
    end
    options
  end

  def construct_meta
    meta_hash = {}
    meta_hash[:count] = response.headers['X-Total-Count'] if Software::ApplicationConstants::PAGINATED_ACTIONS.include?(action_name.to_sym)
    # other info can be merged with 'meta_hash' with respect to the action
    metric_cards(meta_hash, params[:discovered_view]) if index?
    meta_hash[:discovered_with_publisher] = discovered_with_publisher if params[:discovered_view]
		meta_hash[:source_list] = source_hash if index?
		meta_hash
  end

  def source_hash
  	Cmdb::ApplicationSource.limit(1000).pluck(:choice_id, :name).to_h
  end

	def set_field_mapping
		@api_field_mapping = Software::ApplicationConstants::API_FIELD_MAPPING.dup
		@api_field_mapping[:source_list] = :source if params[cname]&.dig(:source).present?
	end

	def set_custom_errors(item = @item)
		ErrorHelper.rename_error_fields(@api_field_mapping, item)
	end

	def error_options_mappings
		@api_field_mapping
	end

	def validate_invalid_ids
		@invalid_ids.concat(@input_ids - @items.map(&:id)) if @items.size < @input_ids.size
		@invalid_id_errors = @invalid_ids ? @invalid_ids.map{|id| { id: id, http_code: ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], error: render_404_error(:ids, id)} }  : []
	end

	def check_contract_associations
		failed_app_ids = @items.joins(:licenses).uniq.pluck(:id) if @items.present?
		@items = @items.where("id not in (?)", failed_app_ids) if failed_app_ids.present?
		@failed_objects = failed_app_ids ? failed_app_ids.map{|id| { id: id, http_code: ErrorConstants::DEFAULT_HTTP_CODE, error: render_contract_associated_error} }  : []
	end

  def check_for_licenses
    render_custom_errors if @item.check_for_associations(true) == false
  end

	def render_404_error(field, item_id)
		render_bulk_api_errors(:invalid_id, field, nil, ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], BaseError.new(:invalid_id, id: item_id).message)
	end

	def render_contract_associated_error
		render_bulk_api_errors(:invalid_value, :base, nil, ErrorConstants::DEFAULT_HTTP_CODE, BaseError.new(:contract_associated_with_app).message)
	end

	def render_bulk_api_errors(code, field, nested_field, http_code, message)
		{ code: code, field: field, nested_field: nested_field, http_code: http_code, message: message}
	end

  def load_license_count
    @item.licenses.exclude_archived_ws.active.sum('license_count')
  end

  def validate_usage_fields
    return unless params[cname]['additional_data']
    validate_overview unless @app_filter.errors[:overview].present?
    validate_graph_data unless @app_filter.errors[:graph_data].present?
  end

  def validate_overview
    return unless (overview = params[cname]['additional_data']['overview'])
    overview.each_with_index do |line_item, indx|
      usage_validation = Software::ApplicationUsageValidation.new(line_item, :overview)
      if usage_validation.errors.present? || !usage_validation.valid?
        frame_errors(usage_validation, :overview, line_item)
      else
        c_line_item = line_item.to_h.with_indifferent_access
        overview[indx] = c_line_item
      end
    end
    params[cname]['additional_data']['overview'] = overview
  end

  def validate_graph_data
    return unless (graph_data = params[cname]['additional_data']['graph_data'])
    graph_data.each_with_index do |line_item, indx|
      usage_validation = Software::ApplicationUsageValidation.new(line_item, :graph_data)
      usage_validation.usage = 'graph'
      if usage_validation.errors.present? || !usage_validation.valid?
        frame_errors(usage_validation, :graph_data, line_item)
      else
        c_line_item = line_item.to_h.with_indifferent_access
        graph_data[indx] = c_line_item
      end
    end
    params[cname]['additional_data']['graph_data'] = graph_data
  end

  def frame_errors(item, type, data)
    build_errors("#{type}": { message: get_error_message_list(item).join('; ') + " (#{data.to_s.gsub('"', '\'')})" })
  end

  def get_error_message_list(item)
    err_list = ErrorHelper.format_error(item.errors, build_options(item, true))
    err_message = []
    err_list.each do |err|
      err_message << "#{err.field}: #{err.message}"
    end
    err_message
  end

  def build_custom_errors(item = @item, merge_item_error_options = false)
    build_errors(item.errors, build_options(item, merge_item_error_options) || {})
  end

  def build_errors(errors, meta = {})
    @errors = ((@errors || []) << ErrorHelper.format_error(errors, meta)).flatten
  end

  def soft_delete_relationships(app_ids)
    ActiveRecord::Base.execute("update cmdb_ci_relationships set deleted = 1, updated_at = (?)
      where ( (primary_type = 'Cmdb::Application' and primary_id in (?)) or (secondary_type = 'Cmdb::Application' and secondary_id in (?)) ) and account_id = ?", Time.now.utc.to_fs(:db),  app_ids, app_ids, current_account.id)
  end

  def sanitize_move_ws_params
    sanitize_ws_move_parameters(:manage_ci)
  end
end
