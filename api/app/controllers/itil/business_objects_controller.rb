# frozen_string_literal: true
class Itil::BusinessObjectsController < ApiApplicationController
  include Itil::BusinessObject::Fields
  include Itil::BusinessObject::Lookup
  include Itil::BusinessObject::Helpers
  include Itil::BusinessObject::LegoUtil
  include SubscriptionAdmin::SubscriptionHelper
  include PublicBusinessObjectsControllerHelper

  skip_before_action :load_object, only: [:list_fields, :lookup_choices, :service_catalog_fields, :asset_fields, :inventory_asset_fields, :inventory_device_fields, :inventory_resource_fields, :meta, :active]
  before_action { |c| c.requires_temp_feature(:itam_powered_from_device42) if [:inventory_asset_fields, :inventory_device_fields, :inventory_resource_fields].include?(params[:action].to_sym) }
  before_action :log_and_store_cname_params, only: [:update]
  before_action :bo_access?, only: [:create, :update, :destroy, :add_record, :update_record, :delete_records]
  before_action :handle_public_requests, only: [:show, :add_record, :update_record, :delete_records]
  before_action :set_request_locale, only: [:show]
  before_action :delegator_validation, only: [:create, :update]
  before_action :validate_field_label, only: [:update]
  before_action :validate_query_params, :sanitize_filter_params, only: [:filter_records]
  before_action :bo_meta_access?, only: [:meta]

  def index
    super
    options = Current.private_api? ? { view: :index, root: :business_objects, meta: { count: scoper.count, page: page, per_page: per_page, downgrade_banner: non_admin_downgrade_banner? } }
              : { view: :public_index, root: :custom_objects, meta: {  count: scoper.count, page: page, per_page: per_page } }
    match = response.headers['Link'].to_s.match(URI.regexp)
    if match
      uri = Addressable::URI.parse(match[0])
      uri.path = request.path
      response.headers['Link'].gsub!(URI.regexp, uri.to_s)
    end
    render_view(BusinessObjectBlueprint, @items, 200, options)
  end

  def create
    lego_entity = create_lego_entity(params[cname], true, bo_api_name: set_and_fetch_api_name(@item))
    if lego_entity
      @item.lego_entity_id = lego_entity.id
      @item.last_updated_user_id = current_user.id
      if @item.save
        render_view(BusinessObjectBlueprint, @item, 201, {view: :index, root: :business_objects}) and return
      else
        render_custom_errors(@item) and return
      end
    else
      render_custom_errors(@item)
    end
  end

  def show
    @response_data = { business_object: choices_for_entity(load_entity(@item.lego_entity_id)).merge!( { meta: { total_records_count: fetch_lego_records_count(@item.lego_entity_id) }}) }
    # @response_data[:business_object]['form_options']['fs_identity_fields'] ||= 'bo_display_id'
    @response_data[:business_object][:id] = @item.id
    render '/response'
  end

  def update
    @updated_lego_entity = load_entity(@item.lego_entity_id)
    if !(params[cname][:form_options] || existing_id_field_deleted?)
      params[cname][:form_options] = @updated_lego_entity.form_options
    end
    @item.last_updated_user_id = current_user.id
    @item.id_field = params[cname].dig(:form_options, :fs_identity_fields).present?
    update_result = @item.update(params[cname].except(:fields, :records, :form_options))
    render_custom_errors(@item) and return unless update_result
    assign_enum_dropdown_choices(@updated_lego_entity, params[cname]) if Account.current.co_lookup_field_type?
    updated_entity = update_lego_entity(@item.lego_entity_id, params[cname], updated_lego_entity: @updated_lego_entity)
    if updated_entity
      @response_data = { business_object: choices_for_entity(updated_entity) }
      @response_data[:business_object][:id] = @item.id
      render '/response'
    else
      render_custom_errors(@item)
    end
  end

  def destroy
    if @item.destroy
      head 204
    else
      render_custom_errors
    end
  end

  def list_fields
    @response_data = list_all_fields
    render '/response'
  end

  def add_record
    convert_enum_params(@item, params[cname][:data])
    lego_record = add_lego_record(@item.lego_entity_id, params[cname][:data])
    render_custom_errors(@item) and return unless lego_record
    @item.update(last_updated_user_id: current_user.id)
    convert_enum_values(@item, lego_record)
    render_view(BusinessObjectBlueprint, lego_record, 200, {view: :record_view, root: :business_object})
  end

  def update_record
    convert_enum_params(@item, params[cname][:data])
    lego_record = update_lego_record(@item.lego_entity_id, params[cname][:id], params[cname][:data])
    render_custom_errors(@item) and return unless lego_record
    @item.update(last_updated_user_id: current_user.id)
    convert_enum_values(@item, lego_record)
    render_view(BusinessObjectBlueprint, lego_record, 200, {view: :record_view, root: :business_object})
  end

  def show_records
    @response_data = fetch_lego_records(@item.lego_entity_id, params[:next_page_link])
    convert_record_values(@item, @response_data[:records]) if @response_data.present?
    render '/response'
  end

  # rubocop:disable Metrics/AbcSize
  def filter_records
    @response_data = fetch_lego_records(@item.lego_entity_id, params[:next_page_link].presence, get_lego_entity, @filter_params, true)

    render_service_errors and return if !@response_data
    render_public_error(@response_data, 400) and return if @response_data[:error].present?

    @response_data[:records] = @response_data[:records].map do |record|
      record[:data] = process_record_response(record[:data])
      record.tap { |r| r.delete(:id) }
    end

    @response_data[:meta] = { total_records: @response_data.delete(:total_records) }

    set_next_page_link_header

    render '/response'
  end
  # rubocop:enable Metrics/AbcSize

  def delete_records
    SidekiqWorker.enqueue(Workers::LegoWorker, { account_id: current_account.id, record_ids: params[:record_ids], entity_id: @item.lego_entity_id })
    render '/response'
  end

  def service_catalog_fields
    @response_data = {fields: list_service_catalog_fields(params[:item_id])}
    render '/response'
  end

  def asset_fields
    @response_data = {fields: list_asset_fields}
    render '/response'
  end

  def inventory_asset_fields
    @response_data = {fields: Va::Reader::ItamReaderFieldsProvider.call('asset')}
    render '/response'
  end

  def inventory_device_fields
    @response_data = {fields: Va::Reader::ItamReaderFieldsProvider.call('device')}
    render '/response'
  end

  def inventory_resource_fields
    @response_data = {fields: Va::Reader::ItamReaderFieldsProvider.call('resource')}
    render '/response'
  end

  def meta
    @response_data = {
      global_bo_count: fetch_ws_bo(Account.current.global_workspace_from_cache).count,
      local_bo_count: fetch_ws_bo(Workspace.current).count
    }
    render '/response'
  end

  def export_object_records
    export_params = { exporter_type: :business_object_record, lego_entity_id: @item.lego_entity_id, lookup_fields: params[cname]['look_up_fields'],
                      export_type: 'business_object_record', start_date: Time.zone.now.to_s, end_date: Time.zone.now.to_s, workspace_id: Workspace.current.display_id }
    SidekiqWorker.enqueue(Export::Base, export_params.symbolize_keys!)
    @response_data = {status: 'Success'}
    render '/response'
  end

  def public_show
    data = choices_for_entity(get_lego_entity).merge!({meta: {total_records_count: fetch_lego_records_count(@item.lego_entity_id)}})
    data.deep_symbolize_keys!
    data[:id] = @item.id
    data[:workspace_id] = @item.workspace_id
    render_view(BusinessObjectBlueprint, data, 200, {view: :public_bo, root: :custom_object})
  end

  def public_add_record
    record_params = resolve_dropdown_values(params[cname][:data])
    render_public_error(@error, 400) and return unless record_params

    render_public_error(@error, 400) and return unless valid_lookup_values?(record_params) && valid_dep_dd_values?(record_params)

    lego_record = add_lego_record(@item.lego_entity_id, record_params.merge({ bo_public_api: true }))

    render_service_errors and return unless lego_record
    render_public_error(format_record_error(lego_record), 400) and return unless lego_record.is_a?(Lego::LegoRecord)

    @response_data = BusinessObjectBlueprint.render_as_hash(lego_record, {view: :public_record_view, root: :custom_object})
    @response_data[:custom_object][:data] = process_record_response(@response_data[:custom_object][:data])
    render '/response'
  end

  def public_update_record
    lego_record = load_record_by_display_id(@item.lego_entity_id, params[:record_id])
    log_and_render_404 and return unless lego_record

    update_params = get_public_update_params(lego_record)
    render_public_error(@error, 400) and return unless update_params

    lego_record = update_lego_record(@item.lego_entity_id, nil, update_params.merge({ bo_public_api: true }))

    render_service_errors and return unless lego_record
    render_public_error(format_record_error(lego_record), 400) and return unless lego_record.is_a?(Lego::LegoRecord)

    @response_data = BusinessObjectBlueprint.render_as_hash(lego_record, {view: :public_record_view, root: :custom_object})
    @response_data[:custom_object][:data] = process_record_response(@response_data[:custom_object][:data])
    render '/response'
  end

  def public_delete_records
    record = load_record_by_display_id(@item.lego_entity_id, params[:record_id])
    log_and_render_404 and return unless record

    SidekiqWorker.enqueue(Workers::LegoWorker, { account_id: current_account.id, record_ids: [record.id], entity_id: @item.lego_entity_id })
    render '/response', status: 202
  end

  def active
    business_objects = Account.current.old_sandbox? ? Workspace.bound_identifier.business_objects : Workspace.current.business_objects
    render_view(BusinessObjectBlueprint, business_objects.where(id_field: true), 200, { view: :summary, root: :business_objects })
  end

  private

  def build_object
    @item = scoper.new(params_hash(params[cname].except(:fields, :records, :form_options)))
  end

  def delegator_validation
    clean_empty_array_from_params
    params[:scoper] = (!Account.current.old_sandbox? && Workspace.current.global?) ? Account.current.business_objects : Workspace.current.business_objects
    bo_delegator = BusinessObjectDelegator.new(@item, params)
    render_errors(bo_delegator.errors, bo_delegator.error_options) unless bo_delegator.valid?
  end

  def validate_filter_params(additional_fields = [])
    super([:workspace_id])
  end

  def clean_empty_array_from_params
    if params[cname][:fields].present?
      params[cname][:fields].each do |field|
        field.delete(:fields) if field[:fields].blank?
        field[:choices] = nil if field[:choices].blank?
      end
    end
  end

  def scoper
    (!Account.current.old_sandbox? && Current.private_api?) ? Workspace.current.ws_business_objects : Workspace.current.business_objects.includes(:last_updated_user)
  end

  def sanitize_params
    params[cname][:title] = RailsFullSanitizer.sanitize(params[cname][:title]) if params[cname][:title]
    params[cname][:description] = RailsFullSanitizer.sanitize(params[cname][:description]) if params[cname][:description]
    params[cname][:fields].each do |field|
      field[:label] = RailsFullSanitizer.sanitize(field[:label])
      field.delete_if { |key, value| value.nil? || key.eql?(:meta) }
      field[:field_options].delete_if { |key, value| value.nil? || !FIELD_OPTION_KEYS.include?(key) }
      field.delete(:choices)
      populate_field_additional_info(field, params[cname].dig(:form_options, :fs_identity_fields)) if Account.current.co_lookup_field_type? && field[:name].nil?
      if field[:type].eql?(FIELD_TYPES[:section])
        if field[:name].nil?
          dep_sub_fields = DEPENDENT_SUB_FIELDS.clone
          dep_sub_fields.first[:required] = field[:required]
          field[:fields] = dep_sub_fields
        else
          field[:fields].each { |sub_field| sub_field[:required] = field[:required] if sub_field[:name].eql?("#{field[:name]}_dd1") }
        end
        field[:required] = false
        field[:filterable] = false
      end
    end
  end

  def validate_params
    params[cname].permit(OBJECT_PERMITTED_VALUES)
  end

  def accessible_permit_keys
    # Required by Concerns::StrongParameters for permit_params before_action
    # Must include all parameters that the API accepts, including :fields
    OBJECT_PERMITTED_VALUES
  end

  def bo_access?
    access_denied if current_account.in_bo_grace_period?
  end

  def handle_public_requests
    safe_send("public_#{action_name}") and return unless Current.private_api? || channel_api?
  end

  def render_public_error(data, code)
    @response_data = data
    render('/response', status: code)
  end

  def existing_id_field_deleted?
    existing_id_field = @updated_lego_entity.form_options['fs_identity_fields']
    return false if existing_id_field.blank?
    params_hash(params[cname])[:fields].map { |field| field[:name] }.exclude?(existing_id_field)
  end

  def set_next_page_link_header
    return if @response_data[:next_page_link].blank?

    next_page_url = Addressable::URI.parse(request.base_url + request.path)
    next_page_url.query_values = {next_page_link: @response_data[:next_page_link]}

    response.headers['Link'] = "<#{next_page_url.to_s}>; rel=\"next\""
  end

  def set_request_locale
    return unless Current.private_api?
    I18n.locale = User.current&.language || Account.current&.language || I18n.default_locale
  end

  def validate_field_label
    fields_name = params['fields'].map { |f| f[:label].downcase }
    return unless fields_name.include?('id')
    @item.errors.add(:bo_field_name, I18n.t('admin.business_object.invalid_field'))
    render_custom_errors(@item)
  end

  def sanitize_filter_params
    @filter_params[:page_size] = (params[:page_size] && params[:page_size].to_i) || (params[:per_page] && params[:per_page].to_i)
    @filter_params[:sort_field] = params[:sort_field]
    @filter_params[:sort_order] = params[:sort_order]
    transform_filter_params(get_lego_entity, @filter_params) if Account.current.co_lookup_field_type?
  end

  def validate_query_params
    parser = Itil::BusinessObject::QueryParser.new(params[:query])

    @filter_params = parser.lego_query
    render_public_error(parser.errors, 400) and return unless @filter_params

    @filter_params = resolve_dropdown_values(@filter_params)
    render_public_error(@error, 400) and return unless @filter_params
  end

  def admin_module
    true
  end

  def account_scoper
    Account.current.business_objects
  end

  def bo_meta_access?
    render_request_error(:access_denied, 403) and return unless !Account.current.old_sandbox? && Current.private_api? && !Workspace.current.global?
  end

  def check_privilege
    local_bo_access = current_user.user_workspaces(:manage_dispatch_rules).map(&:display_id).reject { |element| element == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }.present?
    return true if Current.private_api? && Workspace.current.global? && local_bo_access && [:index, :show, :export_object_records, :list_fields, :show_records].include?(action)
    super
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:filter_records].include?(action)
    (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
  end

  def log_and_store_cname_params
    Rails.logger.info("All params from business_objects_controller #{action_name}: #{params[cname]}")
    key = Redis::RedisKeys.key(:business_objects_controller_params, action_name)
    BaseRedis.sadd(key, params[cname].keys)
  end
end
