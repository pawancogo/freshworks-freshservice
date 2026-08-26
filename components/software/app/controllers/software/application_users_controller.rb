#frozen_string_literal: true

class Software::ApplicationUsersController < Software::ApplicationController
	include Helpdesk::ToggleEmailNotification
	include Cmdb::ApiCmdbHelper
	include Cmdb::SoftwareHelperMethods

	skip_before_action :load_object, only: [:destroy]
	skip_before_action :build_object, only: [:create]
	before_action :load_application, only: [:index, :show, :create, :update, :destroy]
	before_action :validate_workspace_permission, only: [:show, :create, :update, :destroy]
	before_action :load_object, only: [:show]
	before_action :check_permitted_params, :set_app_users, only: [:create, :update]
	before_action :validate_params, only: [:create, :update, :destroy]
	before_action :sanitize_params, :set_user, :set_contract, :delegator_validation, only: [:create, :update]
	before_action :set_email_user, only: [:create]
	before_action :map_contract_id, only: [:create, :update]
	before_action :load_objects, only: [:create, :update, :destroy]
	before_action :validate_filter_params, only: [:index]
	before_action :add_additional_credits, only: [:create, :update, :destroy]
	before_action :validate_invalid_ids, :set_http_status, only: [:destroy]
	before_action :set_app_user_by_user_id, only: [:create, :update]
	before_action :handle_existing_items, only: [:create]
	before_action :validate_application_params, :load_user, only: [:applications]

	def index
		super
		render_view(Software::ApplicationUserBlueprint, @items, 200, construct_options(:public_api_show, :application_users, private_api?))
	end

	def show
		render_view(Software::ApplicationUserBlueprint, @item, 200, { view: :public_api_show, root: :application_user, private_api: private_api? })
	end

  def create
    @response_data = {}
    @app_users.each do |app_user|
      next unless app_user[:valid]
      item = @app_user_by_user_id[app_user[:data][:user_id]]
      id_hash = {item_name: 'app_user_id', item_id: app_user[:data][:user_id], account_id: @current_account.id} if app_user[:data][:usage_data].present?
      app_user[:data][:usage_data] = get_usage_data(app_user[:data][:usage_data], item ? item.usage_data : 0, id_hash) if app_user[:data][:usage_data].present?
      if(item.present?)
        item.allocated_date = Time.zone.now if app_user[:data][:allocated_date].nil? && app_user[:data][:contract_id].present?
        handle_item_update(item, app_user)
      else
        item = scoper.new(app_user[:data])
				item.bulk_operation = true
        if item.save
          @http_statuses[HTTP::Status::CREATED] ||= true
          app_user[:response] = app_users_success_pattern(@application.id, item.id)
        else
          @http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
          build_errors(item.errors)
          app_user[:response] = { errors: @errors }
        end
      end
	end
		@application&.update_users_count(false) if @http_statuses[HTTP::Status::CREATED]
		@response_data[:application_users] = @app_users.map { |app_user| app_user[:response] }
    status = ((@http_statuses.size > 1) ? :multi_status : @http_statuses.first[0])
    render '/response', status: status
  end

	def update
		@response_data = {}
		@app_users.each do |app_user|
			next unless app_user[:valid]
			item = @app_user_by_user_id[app_user[:data][:user_id]]
			item.allocated_date = Time.zone.now if app_user[:data][:allocated_date].nil? && app_user[:data][:contract_id].present?
			id_hash = {item_name: 'app_user_id', item_id: app_user[:data][:user_id], account_id: @current_account.id} if app_user[:data][:usage_data].present?
      app_user[:data][:usage_data] = get_usage_data(app_user[:data][:usage_data], item ? item.usage_data : 0, id_hash) if app_user[:data][:usage_data].present?
			handle_item_update(item, app_user)
		end
		@response_data[:application_users] = @app_users.map { |app_user| app_user[:response] }
		status = ((@http_statuses.size > 1) ? :multi_status : @http_statuses.first[0])
		render '/response', status: status
	end

	def destroy
		@response_data, deleted_objs, failed_objects = [], [], []
		@items.each do |item|
			item.bulk_operation = true
			if item.destroy
				@http_statuses[HTTP::Status::NO_CONTENT] ||= true
				deleted_objs << { id: item.user_id, http_code: HTTP::Status::NO_CONTENT }
			else
				build_errors(item.errors) 
				@http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
				failed_objects << { id: item.user_id, http_code: ErrorConstants::DEFAULT_HTTP_CODE, error: @errors}
			end
		end
		@response_data.concat(deleted_objs).concat(@invalid_id_errors).concat(failed_objects)
		@application&.update_users_count(false) if @http_statuses[HTTP::Status::NO_CONTENT]
		status = ((@http_statuses.size > 1) ? :multi_status : @http_statuses.first[0])
		render '/response', status: status
	end

	def applications
		scp = @user.application_users
		scp = scp.joins(:application).where('cmdb_applications.workspace_id IN (?)', current_user.user_workspace_ids(:view_ci))
		app_users = paginate_items(scp)
		@response_data = { 
			application_users: app_users.map { |app_user|
				{
					id: app_user.id,
					app_id: app_user.application.id,
					app_name: app_user.application.name,
					app_manager_id: app_user.application.user_id,
					app_manager_name: app_user.application.manager_name
				}
			}
		}
		@response_data.merge!({meta: construct_meta}) if private_api?
		render "/response"
	end

	private

	def scoper
		@application.application_users
	end

  def user_scoper
    @current_account.all_users
  end

	def load_application
		@application = Cmdb::Application.find_by(id: params[:application_id])
		log_and_render_404(params[:application_id]) unless @application
	end

	def validate_workspace_permission(permission = :manage_ci)
		access_denied unless current_user.privilege?(permission, @application, options: { workspace_id: @application.workspace_id })
	end

	def load_object
		@item = scoper.includes(:sources, :license).find_by(id: params[:id])
		log_and_render_404 unless @item
	end

	def load_objects
		if @action.eql?(:destroy)
			@input_ids = params[:user_ids].split(',').map{|id| id.to_i}
			render_request_error(:max_app_user, 400) and return if (@input_ids.size > Software::ApplicationUserConstants::MAX_ALLOWED_USER)
			@items = scoper.where(user_id: @input_ids)
    elsif(update? || create?)
      load_items
    elsif use_search_service?
      begin
        @items = Software::SearchApplicationUser.new(params, @application.lookup_name).es_search
        add_total_count(@items[:meta][:total_count])
        @items = @items[:application_users]
      rescue => e
        Rails.logger.error "Error while ApplicationUser search so fetching from fs db - #{e.message} - #{e.backtrace.first}"
        remove_sort_and_filter_params
        @items = paginate_items(scoper)
      end
		else
      filter = {
        view_name:    params[:view_name],
        filter: params[:filter],
        application:  @application,
        includes: associations_required
      }
    @items = paginate_items(scoper.filter_records(params: filter, filter: 'Cmdb::Filters::ApplicationUserFilter'))
		end
	end

  def associations_required
    associations = [ :sources, :license, :additional_data ]
    associations += [ :user, :application] if private_api?
    associations
  end

  def load_items
  	@items = scoper.where(user_id: set_user)
  end

	def validate_invalid_ids
		invalid_ids = @input_ids - @items.map(&:user_id) if @items.size < @input_ids.size
		@invalid_id_errors = invalid_ids ? invalid_ids.map{|id| { id: id, http_code: ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], error: render_404_error(:user_ids, id)} }  : []
	end

  def bulk_request_size
    (destroy? ? @input_ids.size : @app_users.size)
  end

	def paginate_items(items)
		unless @action == :applications
			add_total_count(items.count) if (index? && private_api?)
			super(items.order(order_clause))
		else
			status_id = params[:app_status_id] || Cmdb::Application::STATUS_CODES.key(:managed)
			condition = (status_id == Cmdb::Application::STATUS_CODES.key(:discovered).to_s) ? ['cmdb_applications.status_id is NULL or cmdb_applications.status_id = (?)', status_id] : ['cmdb_applications.status_id = (?)', status_id]
			items = items.joins(:application)
					.order("cmdb_applications.name asc")
					.where(condition)
					.preload({:application => [:manager]})
			is_array = items.is_a?(Array) # checking if it is array or AR
			add_total_count(items.count)
			pagy, paginated_items = is_array ? pagy_array(items, items: per_page, page: page) : 
			pagy_countless(items, items: per_page, page: page)
			add_link_header(page: (page + 1)) if pagy.next
			paginated_items # get paginated_collection of length 'per_page'
		end
	end

  def handle_item_update(item, app_user)
    if item.update(app_user[:data].except(:user_id))
      @http_statuses[HTTP::Status::OK] ||= true
      app_user[:response] = app_users_success_pattern(@application.id, item.id)
    else
      @http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
      build_errors(item.errors)
      app_user[:response] = { errors: @errors }
    end
  end

  def order_by_clause
    (params[:order_by] == 'usage_data') ? Arel.sql("(BIT_COUNT(usage_data & #{Software::ApplicationConstants::USAGE_MASK_CONSTANT}) / (case when (DATEDIFF(CURDATE(), first_used)+1 > 60) then 60 else DATEDIFF(CURDATE(), first_used)+1 end))") : (params[:order_by] || Software::ApplicationUserConstants::DEFAULT_ORDER_BY)
  end

	def order_clause
		order_by = order_by_clause
		order_type = params[:order_type] || Software::ApplicationUserConstants::DEFAULT_ORDER_TYPE
		{ order_by => order_type, 'cmdb_application_users.id' => order_type } # also sorting by ID, since the 'order_by' can have same timestamp/value while creating the app users in bulk through Discovery
	end

	def check_permitted_params
		# added a check not to allow :application_user
		render_errors({ application_users: :missing_field}) and return unless (ParamsHelper.hash_like?(params[cname]) && params.key?(:application_users))
		params[cname] = params[cname].permit(application_users: allowed_params)
	end

  def allowed_params
    fields = (create? ? Software::ApplicationUserConstants::DEFAULT_CREATE_FIELDS.dup : Software::ApplicationUserConstants::DEFAULT_FIELDS.dup)
    fields += Software::ApplicationUserConstants::DEFAULT_PRIVATE_SPECIFIC_FIELDS if private_api?
    fields + [ additional_data: Software::ApplicationUserConstants::ADDITIONAL_DATA_FIELDS ]
  end

	def set_app_users
		@app_users = []
		if params[cname][:application_users].is_a?(Array)
			render_request_error(:max_app_user, 400) and return if (params[cname][:application_users].size > Software::ApplicationUserConstants::MAX_ALLOWED_USER)
			params[cname][:application_users].each do |app_user_data|
				@app_users << { valid: true, data: app_user_data }
			end
		else
			render_request_error(:array_invalid_format, 400, accepted: :Array)
		end
	end

	def set_user
		@user_ids = @app_users.map { |app_user| app_user[:data][:user_id].presence if app_user[:valid] }.compact
	end

  def set_email_user
    user_emails = @app_users.map { |app_user| app_user[:data][:user_email].presence if app_user[:valid] }.compact
    return unless(user_emails.present?)
    email_vs_user_id = Hash[UserEmail.where(email: user_emails).pluck(:email, :user_id)]
    disable_user_activation(@current_account)
    @app_users.each do |app_user|
      next unless(app_user[:valid] && app_user[:data][:user_email].present?)
      user_email = app_user[:data].delete(:user_email)
      if(email_vs_user_id[user_email].present?)
        app_user[:data][:user_id] = email_vs_user_id[user_email]
      else
        user_sobj = UserCreateService.new({user_params: {email: user_email}})
        user = user_sobj.call
        if user
          app_user[:data][:user_id] = user.id
          app_user[:from_email] = true # setting this value to differentiate between user_id is taken from user_email or user_id
        else
          @http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
          app_user[:valid] = false
          app_user[:response] = { errors: user_sobj.user.errors }
        end
      end
    end
  ensure
    enable_user_activation(@current_account)
  end

	def set_contract
		@contract_ids = @app_users.map { |app_user| app_user[:data][:contract_id].presence if app_user[:valid] }.compact
	end

	def set_app_user_by_user_id
    @app_user_by_user_id = @items.each_with_object({}) { |obj, hash| hash[obj.user_id] = obj } || {}
	end

  # This can be written in the set_app_user_by_user_id method,
  # the user_id from the private api(freshservice app) should not allowed to add the existing app_user entry. Since it is a create form.
  # so to retain this behaviour in private-create action alone we written this method.
  # This method need to be overridden/skipped in the channel/application_users_controller so that is why is method is separated.
  def handle_existing_items
  	return unless(private_api?)
    @app_users.each do |app_user|
      user_id = app_user[:data][:user_id]
      next unless(user_id.present? && !app_user[:from_email])
      @app_user_by_user_id.delete(user_id)
    end
  end

	def validate_filter_params
    index_private_fields = Software::ApplicationUserConstants::INDEX_API_FILTER_FIELDS if private_api?
    params.permit(Software::ApplicationUserConstants::PARENT_RESOURCE, ApiConstants::DEFAULT_INDEX_FIELDS, index_private_fields)
    params[:application] = @application
		@filter = Software::ApplicationUserFilterValidation.new(params, nil, true)
		render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
	end

	def validate_params
		if @action.eql?(:destroy)
			params.permit(Software::ApplicationUserConstants::PARENT_RESOURCE, Software::ApplicationUserConstants::BULK_ACTION_FIELDS, ApiConstants::DEFAULT_PARAMS)
			render_errors({:user_ids => :missing_field}) if params[:user_ids].blank?
		else
			@http_statuses = {}
			load_validation_filters
			@app_users.each do |app_user|
				ParamsHelper.assign_and_clean_params(Software::ApplicationUserConstants::API_FIELD_MAPPING, app_user[:data])
        validate_params_helper(app_user, @user_filter, app_user[:data])
        next if @user_filter.errors[:usage].any? || @user_filter.errors[:additional_data].any? || app_user[:data][:additional_data].blank?
        app_user[:data][:additional_data][:usage].each do |usage_data|
          validate_params_helper(app_user, @usage_filter, usage_data)
        end
			end
		end
	end

  def load_validation_filters
    @user_filter = Software::ApplicationUserFilterValidation.new(params)
    @usage_filter = Software::ApplicationUserUsageValidation.new(params)
  end

  def validate_params_helper(app_user, filter, data)
    filter.set_instance_variables(data)
    valid = filter.valid?
    filter.remove_validated_attributes(data.keys)
    return if valid
    @http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
    app_user[:valid] = false
    build_custom_errors(filter, true)
    if app_user[:response].present?
      app_user[:response][:errors] += @errors
    else
      app_user[:response] = { errors: @errors }
    end
  end

	def sanitize_params
		@app_users.each do |app_user|
			next unless app_user[:valid]
			if app_user[:data][:source].present?
				app_user[:data][:source_list] = RailsFullSanitizer.sanitize(app_user[:data].delete(:source))
			else
				Cmdb::ApplicationUser.sanitize_array(:sources, app_user[:data])
				app_user[:data][:source_list] = app_user[:data].delete(:sources)
			end
      app_user[:data].permit!
      app_user[:data][:user_email].downcase! if app_user[:data][:user_email].present?
      sanitize_additional_data(app_user)
		end
	end

  def sanitize_additional_data(app_user)
    additional_data = app_user[:data].delete(:additional_data)
    return if additional_data.blank?
    additional_data[:last_sync_date] = Time.parse(additional_data[:last_sync_date]).utc if additional_data[:last_sync_date].present?
    app_user[:data][:additional_data_attributes] = additional_data
  end

	def delegator_validation
    delegator = Software::ApplicationUserDelegator.new(params[cname][:application_users], user_scoper, delegator_params)
		@app_users.each do |app_user|
			next unless app_user[:valid]
			delegator.user_id=app_user[:data][:user_id]
			delegator.contract_id=app_user[:data][:contract_id]
			if delegator.invalid?
				@http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
				app_user[:valid] = false
				build_custom_errors(delegator, true) 
				app_user[:response] = { errors: @errors }
			end
		end
	end

	def map_contract_id
		validate_workspace_permission(:view_contracts)
		contract_mapping = {}
		contract_mapping = @application.licenses.where(display_id: @contract_ids).map {|ctr| [ctr.display_id,ctr.id]}.to_h if set_contract.present?
		@app_users.each do |app_user|
			app_user[:data][:contract_id] = contract_mapping[app_user[:data][:contract_id]] if app_user[:data][:contract_id].present?
		end
	end


	def app_users_success_pattern(app_id, id)
		{ 
			"location_url": "api/#{ private_api? ? '_' : 'v2' }/applications/#{app_id}/users/#{id}"
		}
	end

	def delegator_params
		{
			application_id: @application.id,
			user_ids: @user_ids, 
			contract_ids: @contract_ids, 
			update: update?
		}
	end

	def set_custom_errors(item = @item)
		ErrorHelper.rename_error_fields(Software::ApplicationUserConstants::API_FIELD_MAPPING.invert, item)
	end

	def error_options_mappings
		Software::ApplicationUserConstants::API_FIELD_MAPPING.invert
	end

	def feature_name
		FeatureConstants::CMDB
	end

	def build_custom_errors(item = @item, merge_item_error_options = false)
		build_errors(item.errors, build_options(item, merge_item_error_options) || {})
	end

	def build_errors(errors, meta = {})
		if errors.present?
			@errors = ErrorHelper.format_error(errors, meta)
		else
			@errors = []
			Rails.logger.error("API Error Hash empty :: Params: #{params.inspect}")
			notify_new_relic_agent(StandardError, description: 'API Error Hash empty', params: params)
		end
	end

	def render_404_error(field, item_id)
		{ code: :invalid_id, field: field, nested_field: nil, http_code: ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], message: BaseError.new(:invalid_id, id: item_id).message}
	end

	def construct_options(view_name, root_name, private_api)
		options = { view: view_name, root: root_name, private_api: private_api }
		options.merge!({meta: construct_meta}) if private_api
		options
	end

	def validate_application_params
		params.permit(Software::ApplicationUserConstants::USER_APP_PARAMS, ApiConstants::DEFAULT_PARAMS, ApiConstants::PAGINATE_FIELDS)
		filter = Software::ApplicationUserFilterValidation.new(params, nil, true)
		render_errors(filter.errors, filter.error_options) unless filter.valid?
	end

	def load_user
		@user = User.find_by(id: params[:user_id])
		log_and_render_404 unless @user
	end

	def paginate_options
		options = super(true)
		options.delete(:total_entries)
		options
	end

	def add_total_count(total_items)
		response.headers['X-Total-Count'] = total_items.to_s
	end

	def construct_meta
		meta_hash = {}
		meta_hash[:count] = response.headers['X-Total-Count']
    return meta_hash unless index?
		# TO-DO: Move filter key meta construction into service object when adding meta fields for the next application
		meta_hash[:source_list] = Cmdb::ApplicationUserSource.all.pluck(:choice_id, :name).to_h
		meta_hash[:state_list] = Software::ApplicationUserConstants::USER_STATE
		construct_usage_meta(meta_hash)
    meta_hash
	end

  def construct_usage_meta(meta_hash)
    return unless @application.user_usage_columns_fixed?
    meta_hash[:usage_columns] = Software::ApplicationUserFilterHelper.new.get_additional_usage_columns_filter(@application)
		meta_hash
  end

  def set_http_status
    @http_statuses = {}
    @http_statuses[ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found]] ||= true if @invalid_id_errors.present?
	end

  def remove_sort_and_filter_params
    params.delete(:order_by)
    params.delete(:order_type)
    params[:filter] = 'all'
  end

  def use_search_service?
    (params[:search_term].present? || ((params[:filter].present? && params[:filter] != 'all') || params[:order_by].present?))
  end
end
