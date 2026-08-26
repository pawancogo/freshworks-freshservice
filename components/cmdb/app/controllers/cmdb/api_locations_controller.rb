class Cmdb::ApiLocationsController < Cmdb::ApplicationController
	include Cmdb::LocationConstants
	include Cmdb::LocationsHelper
  include Search::V2::AbstractController
	include ExportCsvUtil
	include ExportHelper
	include DefaultLocaleConcern

	before_action :validate_filter_params, only: [:index, :search_autocomplete, :hierarchy_list, :es_search]
	skip_before_action :load_object, only: [:hierarchy_list, :es_search, :search_autocomplete]
	before_action_for_account :set_primary, mode: :msp, only: [:create, :update]
	before_action :check_export_privilege, only: [:configure_export, :export]
	before_action :set_locale, only: [:configure_export]


	def show
		render_view(Cmdb::LocationBlueprint, @item, 200, { view: :public_api_show, root: :location })
	end

  def index
      render_options = {
        view: :public_api_index,
        root: :locations,
      }
			if private_api?
				@items = index_scoper.includes(:address).reorder(order_clause).paginate(page: page, per_page: per_page)
				render_options[:ancestors_by_location_id] = parent_locations_hash(@items)
				render_options[:meta] = ListMetaBuilder.new(@items)
			else
				load_objects(index_scoper.includes(:address).reorder(order_clause))
			end
      render_view(Cmdb::LocationBlueprint, @items, 200, render_options)
  end

	def create
		if @item.save
			render_view(Cmdb::LocationBlueprint, @item, 201, { view: :public_api_show, root: :location })
		else
			render_custom_errors
		end
	end

	def search_autocomplete
		search_term = params[:q].try(:strip)
		locations = search_term.present? ? paginate_items(scoper.where(["name LIKE (?) ", "#{search_term}%"])) : []
		@response_data = {
				locations: locations.map do |location|
					{
							id: location.id,
							name: location.name
					}
				end
		}
		render "/response"
	end

 # to get results from search API, and this is a private API
	def es_search
		begin
      search(esv2_locations_models)
		rescue => e
			Rails.logger.error "es_search exception - acc_id #{Account.current.id} - #{e.message} - #{e.backtrace.first}"
			# db fallback
			@result_set = index_scoper.includes(:address).reorder(order_clause).paginate(page: page, per_page: per_page)
		end
		ancestors_by_location_id = parent_locations_hash(@result_set)
		render_options = {
			view: :public_api_index,
			root: :locations,
			ancestors_by_location_id: ancestors_by_location_id
		}
		render_options[:meta] = ListMetaBuilder.new(@result_set)
		render_view(Cmdb::LocationBlueprint, @result_set, 200, render_options)
	end

	def update
		if @item.update(params[cname])
			render_view(Cmdb::LocationBlueprint, @item, 200, { view: :public_api_show, root: :location })
		else
			render_custom_errors
		end
	end

	# get api used by POM ember module to list locations on PO create page
	def hierarchy_list
		search_term = params[:q].try(:strip)
		locations = fetch_hierarchy_list(search_term)
		options = {view: :location_hierarchy_api, root: :locations}
		render_view(Cmdb::LocationBlueprint, locations, 200, options)
	end

	# it's used to get the user location name along with parent name. it's being used in the ember ticket table view for the requester hover card
	def meta
		render_view(Cmdb::LocationBlueprint, @item, 200, { view: :parent_location_details, root: :location })
	end

	def configure_export
 		@json_response = { export_fields: export_location_fields }.to_json
		render '/json_response', status: :ok
	end

	def export
		allowed_fields = export_location_fields.map { |elf| elf[:value] }
		permit_export_params(params[cname], allowed_fields)
		additional_options = { user: current_user.id, client_ip: Thread.current[:client_ip] }
		@json_response = export_common(params, ExportLocation, additional_options)
		render '/json_response', status: :accepted
	end

	private

	def location_tree_parser(locations_arr, locations)
		locations.each do |location, children|
			locations_arr << location
			location_tree_parser(locations_arr, children)
		end
	end

	def fetch_hierarchy_list(search_term = nil)
		locations_arr = []
		if search_term.nil?
			locations =  scoper.includes(:address)
		else
			locations =  scoper.includes(:address).where(["name LIKE (?) ", "%#{search_term}%"])
		end
		location_limit = Account.current.enhanced_location_api_limit? ? Cmdb::LocationConstants::ENHANCED_API_LOCATIONS_LIMIT : Cmdb::LocationConstants::API_LOCATIONS_LIMIT
		location_tree_parser(locations_arr, locations.limit(location_limit).arrange(order: :name))
		return locations_arr
	end

	def check_privilege
		return true if private_api? && ( current_action?('hierarchy_list') || current_action?('es_search') || current_action?('search_autocomplete') || from_location_dropdown_component? )
		return super
	end

	def scoper
		WorkspaceStrategies::Scoper::Base.new(mod: :cmdb_locations, workspace: Workspace.current).call
	end

	def account_scoper
		WorkspaceStrategies::Scoper::Base.new(mod: :cmdb_locations, workspace: Workspace.current, runtime_scope: :account).call
	end

	def admin_module
		WorkspaceStrategies::Helpers::Location.fetch('admin_module?')
	end

  def from_location_dropdown_component?
    current_action?('index') && params[Cmdb::LocationConstants::SKIP_PRIVILEGE_QUERY_PARAM.to_sym].present?
  end

	def index_scoper
		if params[:ids].present?
			ids = params[:ids].split(',').map(&:strip).reject(&:blank?).map(&:to_i)
			ids.present? ? scoper.where(id: ids) : scoper.none
		elsif params[:query].present?
			name_value = params[:query].split(':', 2)[1]
			escaped_name = RailsFullSanitizer.sanitize(name_value[1..-2])
			scoper.where(name: escaped_name)
		elsif params[:q].present?
			search_term = RailsFullSanitizer.sanitize(params[:q].strip)
			scoper.where(['name LIKE (?) ', "%#{search_term}%"])
		else
			return scoper.references(:address) if params.key?(:order_by)
			scoper
		end
	end

	def validate_filter_params
    if params.key?(:query)
      params[:query] = params[:query].strip
      params[:query] = params[:query][1..- 2].strip if params[:query].match?(/\"(.*)\"/)
    end
    params.permit(permissible_params)
		location_filter = Cmdb::LocationFilterValidation.new(params, nil, true)
		render_custom_errors(location_filter, true) unless location_filter.valid?
	end

  def permissible_params
    permitted_params = Cmdb::LocationConstants::INDEX_FIELDS + ApiConstants::DEFAULT_PARAMS + ApiConstants::PAGINATE_FIELDS + ApiConstants::DEFAULT_INDEX_FIELDS
    permitted_params.push(*Cmdb::LocationConstants::SEARCH_FIELDS) if %w[search_autocomplete hierarchy_list es_search].include?(params[:action])
    permitted_params.push(*[Cmdb::LocationConstants::SEARCH_QUERY_PARAM, Cmdb::LocationConstants::SKIP_PRIVILEGE_QUERY_PARAM]) if private_api? && index?
		permitted_params.push(:ids) if index?
    permitted_params
  end

	def accessible_permit_keys
		fields = WorkspaceStrategies::Helpers::Location.fetch('permit_fields') | ['address_attributes' => Cmdb::LocationConstants::ADDRESS_FIELDS ]
		fields |= ['created_at'] if create? && partner_migration?
		fields
	end

	def permit_params
		assign_and_clean_permit_params
		super
	end

	def assign_and_clean_permit_params
		ParamsHelper.assign_and_clean_params(ADDRESS_FIELD_MAPPINGS.invert, params[cname][:address]) if params[cname][:address].present?
		ParamsHelper.assign_and_clean_params(FIELD_MAPPINGS.invert, params[cname])
	end

	def validate_params
     clean_empty_params(params[cname])
		location_filter = Cmdb::LocationFilterValidation.new(params)
		render_custom_errors(location_filter, true) unless location_filter.valid?
	end

	def sanitize_params
		params[cname].delete(:primary_contact_id)
		location_delegator = Cmdb::LocationDelegator.new(params[cname])
		render_custom_errors(location_delegator, true) unless location_delegator.valid?
	end

	def set_custom_errors(item = @item)
		ErrorHelper.rename_error_fields(FIELD_MAPPINGS.merge(ADDRESS_FIELD_MAPPINGS), item)
	end

	def error_options_mappings
		FIELD_MAPPINGS.merge(ADDRESS_FIELD_MAPPINGS)
	end

	def order_clause
    order_by = (params[:order_by].to_s.strip.presence || WorkspaceStrategies::Helpers::Location.fetch('default_order_by')).to_s
    order_type = (params[:order_type].to_s.strip.presence || WorkspaceStrategies::Helpers::Location.fetch('default_order_type')).to_s
    { order_by => order_type }
	end

  def initialize_search_parameters
    super
    @klasses = ['Cmdb::Location']
    @search_context = :fullTextSearch
    @fallback	= true
		@no_render = true
  end

  def construct_es_params
    super.tap do |es_params|
      es_params[:sort_by]             = (params[:order_by].to_s.strip.presence || Cmdb::LocationConstants::DEFAULT_ORDER_BY).to_s
      es_params[:sort_direction]      = (params[:order_type].to_s.strip.presence || Cmdb::LocationConstants::DEFAULT_ORDER_TYPE).to_s
      es_params[:size]                = @size
      es_params[:from]                = @offset
      es_params[:freshquery] 					= SearchUtil.construct_freshquery_with_workspace_id(params[:q], Workspace.current.display_id)
    end
  end

  def esv2_locations_models
    { 'location' => { model: 'Cmdb::Location', associations: [:address] } }
	end

	def set_primary
		@item.instance_variable_set(:@primary, params[cname].delete(:primary))
	end

	def check_export_privilege
		render_request_error(:access_denied, 403) unless current_user.privilege?(:view_locations,  options: {check_for_any_workspace: true})
	end
end
