# frozen_string_literal: true
# rubocop:disable Metrics/ClassLength
class Contract::ContractsController < Contract::ApplicationController
  include CloudFilesHelper
  include StrongParams::Contract
  include Workspace::MoveWsHelper
  include Workspace::ApiHelper

  attr_accessor :name_mapping, :custom_fields

  skip_before_action :build_object, only: [:create]

  around_replica_for(actions: %i[show index associated_assets attachments])

  before_action :sanitize_params, :handle_form_data, :process_to_emails, only: [:create, :update], unless: -> { status_change_action? }
  before_action :check_params, only: [:update, :move_workspace]
  before_action :validate_filter_params, only: [:index, :associated_assets, :attachments]
  before_action :validate_search_params, only: [:search]
  before_action :check_workspace_privilege, only: [:update]
  before_action :validate_move_ws_params, :sanitize_move_ws_params, only: [:move_workspace]

  def show
    render_view(Contract::ContractBlueprint, @item, 200, construct_options(:contract))
  end

  def index
    load_objects
    render_view(Contract::ContractBlueprint, @items, 200, construct_options(:contracts))
  end

  def associated_assets
    render_view(Asset::ConfigItemBlueprint, load_config_items, 200, {view: :public_api_associated_assets, root: :associated_assets})
  end

  def create
    response = Contract::ContractCreateService.call(params[cname], string_request_params?, false)
    if response.success
      render_view(Contract::ContractBlueprint, response.item, 201, { view: :public_api_show, root: :contract })
    else
      render_custom_errors(response.item, response.error_options_present)
    end
  end

  def update
    if status_change_action?
      update_status
    else
      response = Contract::ContractUpdateService.call(params[cname], @item, string_request_params?)
      if response.success
        render_view(Contract::ContractBlueprint, response.item, 200, { view: :public_api_show, root: :contract })
      else
        render_custom_errors(response.item, response.error_options_present)
      end
    end
  end

  def update_status
    render_request_error :access_denied, 403 and return if (params[:operation] == 'approve' || params[:operation] == 'reject') && !@item.current_data.approval_privilege?
    response = Contract::ContractService.safe_send(params[:operation].parameterize.underscore, @item, params)
    if response.success
      head :ok, status: 204
    else
      render_custom_errors(response.item)
    end
  end

  def search
    search_term = params[:q].try(:strip)
    @items = Contract::ContractSearchService.call(search_term, request.try(:uuid))
    render_view(Contract::ContractBlueprint, @items, 200, {view: :private_api_search, root: :contracts})
  end

  def attachments
    render_view(Helpdesk::AttachmentBlueprint, paginate_items(@item.attachments), 200, {view: :public_api, root: :attachments})
  end

  def move_workspace
    response = Contract::ContractUpdateService.call(params[cname], @item, string_request_params?, action: action.to_sym)
    if response.success
      render_view(Contract::ContractBlueprint, response.item, 200, { view: :public_api_show, root: :contract })
    else
      render_custom_errors(response.item, response.error_options_present)
    end
  end

  private

  def sanitize_move_ws_params
    sanitize_ws_move_parameters(:manage_contracts, nil, true)
  end

  def validate_move_ws
    params[cname].permit(Contract::ContractConstants::MOVE_WS_PARAMS)
    ParamsHelper.assign_and_clean_params(field_mapping.invert, params[cname])
    params[cname]
  end

  def feature_name
    if Account.current.itam_powered_from_device42?
      FeatureConstants::ITAM_LICENSES
    else
      FeatureConstants::LICENSES
    end
  end

  def scoper
    current_account.cmdb_contracts
  end

  def load_object
    @item = scoper.joins(:renewals).permissible(current_user).find_by(display_id: params[:id])
    log_and_render_404 unless @item
  end

  def load_objects
    cond = 'cmdb_contract_renewals.history_type = 1'
    cond = cond + ActiveRecord::Base.sanitize_sql_array([' and workspace_id = ?', params[:workspace_id]]) if validatable_workspace_id.present?
    joins = %i[renewals]
    inventory_ids = filterable_inventory_ids
    if inventory_ids.present?
      item_types = filterable_item_types
      cond = cond + ActiveRecord::Base.sanitize_sql_array([' and cmdb_contract_items.item_id in (?) and cmdb_contract_items.item_type in (?)', inventory_ids, item_types])
      joins << :contract_items
    end
    items = scoper.joins(joins).permissible(current_user).includes(:current_renewal, :attachments, :workspace, :type, current_data: [{flexifield: :custom_form}, :renewal_items]).order(order_clause).where(cond)
    super(items)
  end

  def filterable_inventory_ids
    Account.current.itam_powered_from_device42? ? Contract::ContractConstants::INVENTORY_IDS_ALLOWED_PARAMS.filter_map { |param| params[param] }.uniq : []
  end

  def filterable_item_types
    # Dynamically map query params to item types: device_id -> :device -> 3, etc.
    Contract::ContractConstants::INVENTORY_IDS_ALLOWED_PARAMS.filter_map do |param|
      next if params[param].blank?

      # Extract type key from param name (e.g., 'device_id' -> :device)
      type_key = param.gsub('_id', '').to_sym
      Cmdb::ContractItem::D42_ITEM_TYPES[type_key]
    end.compact
  end

  def load_config_items
    paginate_items(@item.config_items.exclude_archived_ws)
  end

  def view_name
    :"public_api_#{action_name}"
  end

  def construct_options(root_name)
    {view: view_name, root: root_name}
  end

  def order_clause
    { Contract::ContractConstants::DEFAULT_ORDER_BY => Contract::ContractConstants::DEFAULT_ORDER_TYPE }
  end

  def field_mapping
    @api_field_mapping ||= Contract::ContractConstants::API_FIELD_MAPPING
  end

  def permittable_params
    default_fields = Contract::ContractConstants::CNTR_DEFAULT_FIELDS
    sw_type_fields = Contract::ContractConstants::SW_TYPE_FIELDS
    non_sw_type_fields = Contract::ContractConstants::NON_SW_TYPE_FIELDS
    if software_type?
      default_fields + sw_type_fields
    else
      default_fields + non_sw_type_fields
    end
  end

  # rubocop:disable Metrics/AbcSize
  def handle_form_data
    params[cname][:nullify_assets] = true if (params[cname].key? :associated_asset_ids) && params[cname][:associated_asset_ids].blank? && @item.present?
    return unless request.content_mime_type.ref.eql?(:multipart_form)
    return unless params[cname][:associated_asset_ids].is_a?(Array)
    params[cname][:associated_asset_ids] = params[cname][:associated_asset_ids].first.split(',').collect do |x|
      x.strip.to_i if x.is_a?(String)
    end
  end

  def custom_fields
    @custom_fields ||= @current_account.contract_type_by_id(params[cname][:contract_type_id].to_i)&.custom_fields || @item&.type&.custom_fields
  end

  def sanitize_params
    ParamsHelper.assign_and_clean_params(field_mapping.invert, params[cname])
  end

  def accessible_permit_keys
    fields = permittable_params
    fields |= [ custom_fields: custom_field_names ] if ParamsHelper.hash_like?(params[cname]['custom_fields'])
    if update?
      fields |= [:operation]
      fields |= [:reason_to_reject] if params[:operation].eql?('reject')
    end
    if params[cname][:item_cost_details].is_a? Array
      permittable_line_items = Contract::ContractConstants::RENEWAL_ITEM_FIELDS
      permittable_line_items += Contract::ContractConstants::ID_FIELD if update?
      fields |= [ item_cost_details: permittable_line_items ]
    end
    fields
  end

  def valid_content_type?
    return true if super
    allowed_content_types = ::Ticket::ApiTicketConstants::ALLOWED_CONTENT_TYPE_FOR_ACTION[action_name.to_sym] || [:json]
    allowed_content_types.include?(request.content_mime_type.ref)
  end

  def set_custom_errors(item = @item)
    ErrorHelper.rename_error_fields(field_mapping, item)
  end

  def error_options_mappings
    custom_field_name_mapping.merge(field_mapping)
  end

  def self.wrap_params
    Contract::ContractConstants::WRAP_PARAMS
  end

  def process_to_emails
    return unless request.content_mime_type.ref.eql?(:multipart_form)
    return unless params[cname][:to_emails]
    params[cname][:to_emails] = params[cname][:to_emails].first.split(',').collect do |x|
      x.strip
    end
  end

  def software_type?
    if create?
      params[cname][:contract_type_id].to_i == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]
    else
      @item.software_contract?
    end
  end

  def check_params
    unless status_change_action?
      super
      return
    end
    render_request_error :missing_params, 400 and return if params[cname].blank? && (params[:operation] == 'reject')
    operation_param_values = Contract::ContractConstants::OPERATION_PARAMS
    render_request_error :invalid_contract_operation , 400 and return if !operation_param_values.include?(params[:operation])
  end

  def status_change_action?
    @status_change_action ||= update? && (params.key? :operation)
  end

  def validate_filter_params
    permitted_fields = Contract::ContractConstants::ASSOCIATED_ASSETS_ALLOWED_PARAMS
    permitted_fields |= ApiConstants::WORKSPACE_FIELD
    permitted_fields |= Contract::ContractConstants::INVENTORY_IDS_ALLOWED_PARAMS if Account.current.itam_powered_from_device42?
    params.permit(permitted_fields, [{cname => {}}])
    @filter = Contract::ContractFilterValidation.new(params, nil, true)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def validate_search_params
    @search = Contract::ContractValidation::Search.new(params)
    render_errors(@search.errors, @search.error_options) unless @search.valid?
  end

  def check_workspace_privilege
    access_denied unless current_user.privilege?(:manage_contracts, @item)
  end

  wrap_parameters(*wrap_params)
end
# rubocop:enable Metrics/ClassLength
