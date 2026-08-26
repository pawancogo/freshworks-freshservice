# frozen_string_literal: true

class Software::ApplicationInstallationsController < Software::ApplicationController
  include Cmdb::ApiCmdbHelper
	skip_before_action :load_object, only: [:destroy]
	before_action :validate_app_installations_params, :load_asset, only: [:applications]
	before_action :load_application, only: [:create, :destroy]
	before_action :permit_params, only: [:create]
	before_action :validate_params, only: [:create, :destroy]
	before_action :delegator_validation, :sanitize_params, :build_object, only: [:create]
	before_action :load_objects, only: [:destroy, :applications]
	before_action :add_additional_credits, :validate_invalid_ids, only: [:destroy]

	def create
		if @item.save
			render_view(Software::ApplicationInstallationBlueprint, @item, 201, { view: :public_api_installations, root: :installation })
		else
			render_custom_errors
		end
	end

	def destroy
		@response_data, deleted_objects, failed_objects = [], [], []
		http_statuses = {}
		http_statuses[ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found]] ||= true if @invalid_device_id_errors.present?
		@items.each do |item|
			item.bulk_operation = true
			if item.destroy
				http_statuses[HTTP::Status::NO_CONTENT] ||= true
				deleted_objects << { id: item.config_item.display_id, http_code: HTTP::Status::NO_CONTENT }
			else
				build_errors(item.errors)
				http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
				failed_objects << { id: item.config_item.display_id, http_code: ErrorConstants::DEFAULT_HTTP_CODE, error: @errors}
			end
		end
		@response_data.concat(deleted_objects, @invalid_device_id_errors, failed_objects)
		@application&.update_installations_count(false) if http_statuses[HTTP::Status::NO_CONTENT]
		status = ((http_statuses.size > 1) ? :multi_status : http_statuses.first[0])
		render '/response', status: status
	end

	def applications
		render_view(Software::ApplicationInstallationBlueprint, @items, :ok, view: :applications, root: :applications, sideload_options: sideload_options.to_a)
	end

	private

		def scoper
			@application.application_installations
		end

		def load_application
			@application = Cmdb::Application.find_by(id: params[:application_id])
			log_and_render_404(params[:application_id]) unless @application
		end

		def load_asset
			@asset = Cmdb::ConfigItem.find_by_param(params[:asset_id], current_account)
			(log_and_render_404 and return false) unless @asset.present?
		end

		def load_objects
			if action_name.to_sym.eql?(:destroy)
				@input_device_ids = params[:device_ids].split(',').map { |id| id.to_i }
				render_request_error(:max_installation, 400) and return if @input_device_ids.size > ApiConstants::MAX_BULK_ITEMS
				@items = scoper.includes(:config_item).where(ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.display_id in (?)", @input_device_ids])).references(:cmdb_config_items)
			else
				super(load_app_installations)
			end
		end

		# Validation methods - START
		def validate_app_installations_params
			params.permit(:include, :asset_id, :search_term, ApiConstants::DEFAULT_INDEX_FIELDS)
			@app_inst_filter = Software::AppInstallationFilterValidation.new(params)
			render_errors(@app_inst_filter.errors, @app_inst_filter.error_options) unless @app_inst_filter.valid?
		end

		def accessible_permit_keys
			[:application_id] | Software::AppInstallationConstants::DEFAULT_FIELDS
		end

		def permit_params
			params_hash = action_name.to_sym.eql?(:update) ? Software::AppInstallationConstants::API_FIELD_MAPPING.invert.except(:installation_machine_id) : Software::AppInstallationConstants::API_FIELD_MAPPING.invert
			ParamsHelper.assign_and_clean_params(params_hash, params[cname])
			super
		end

		def validate_params
			if action_name.to_sym.eql?(:destroy)
				params.permit(Software::AppInstallationConstants::PARENT_RESOURCE, Software::AppInstallationConstants::BULK_ACTION_FIELD, ApiConstants::DEFAULT_PARAMS)
				render_errors(device_ids: :missing_field) if params[:device_ids].blank?
			else
				installation_filter = Software::AppInstallationFilterValidation.new(params, @item)
				render_custom_errors(installation_filter, true) unless installation_filter.valid?
			end
		end

		def validate_invalid_ids
			valid_device_ids = []
			@items.each do |installation|
				valid_device_ids << installation.config_item.display_id
			end
			invalid_device_ids = @input_device_ids - valid_device_ids if @items.size < @input_device_ids.size
			@invalid_device_id_errors = invalid_device_ids ? invalid_device_ids.map { |id| { id: id, http_code: ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], error: render_404_error(:device_ids, id) } } : []
		end
		# Validation methods - END

		def delegator_validation
			@app_installation_delegator = Software::ApplicationInstallationDelegator.new(params[cname], @application.application_type)
			render_custom_errors(@app_installation_delegator, true) unless @app_installation_delegator.valid?
		end

		def sanitize_params
			params[cname][:config_item_id] = @app_installation_delegator.asset.id
		end

		def build_object
			super
			@item.source = Cmdb::ApplicationInstallation::SOURCE[:user]
		end

		def load_app_installations
			app_ins_scoper = @asset.application_installations.joins(:application).preload(application_preload)
			app_ins_scoper = app_ins_scoper.where("cmdb_applications.workspace_id IN (?)", current_user.user_workspace_ids(:view_ci))
			app_ins_scoper = app_ins_scoper.where("cmdb_applications.name LIKE ?", "#{params[:search_term]}%") if params[:search_term].present?
			app_ins_scoper
		end

  def bulk_request_size
  	@input_device_ids.size
  end

		def application_preload
			# no credits added for sideload, since we are just fetching the applications info.
			return (@app_inst_filter.include_array.blank? ? [] : ["application"])
		end

		def paginate_items(items)
			is_array = !items.respond_to?(:scoped) # check if it is array or AR
			items = items.order(order_clause)
			paginated_items = items.paginate(paginate_options(is_array))
			# next page exists if scoper is array & next_page is not nil or
			# next page exists if scoper is AR & collection length > per_page
			next_page_exists = paginated_items.length > @per_page || paginated_items.next_page && is_array
			add_link_header(page: (page + 1)) if next_page_exists
			add_total_entries(paginated_items.total_entries)
			paginated_items[0..(@per_page - 1)] # get paginated_collection of length 'per_page'
		end

		def paginate_options(is_array = false)
			options = super(is_array)
			options.delete(:total_entries)
			options
		end

		def add_total_entries(total_items)
			response.headers['X-Total-Count'] = total_items.to_s
		end

		def order_clause
			order_by = params[:order_by]
			order_by_table = (Software::AppInstallationConstants::APP_INSTALLATIONS_ORDER_BY.include?(order_by) ? "cmdb_application_installations" : "cmdb_applications")
			order_by_col = Software::AppInstallationConstants::ORDER_BY_MAPPING.fetch(order_by.try(:to_sym), order_by) || Software::AppInstallationConstants::DEFAULT_ORDER_BY
			order_type = params[:order_type] || Software::AppInstallationConstants::DEFAULT_ORDER_TYPE
			{ "#{order_by_table}.#{order_by_col}" => order_type }
		end

		def sideload_options
			@app_inst_filter.include_array
		end

		def feature_name
			FeatureConstants::CMDB
		end

		def set_custom_errors(item = @item)
			ErrorHelper.rename_error_fields(Software::AppInstallationConstants::API_FIELD_MAPPING, item)
		end

		def error_options_mappings
			Software::AppInstallationConstants::API_FIELD_MAPPING
		end

		# TODO: dry code. these helpers should be moved to common helper file.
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
end
