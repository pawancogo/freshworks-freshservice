# frozen_string_literal: true
module SupportOffboardingControllerMethods
  include SupportOnboardingFormservMethods
  include FormService::ControllerMethods
  include LookupFields::HandlerMethods
  include Support::OffboardingRequestBuilderHelper

  private

  def load_user_requests
    offboarding_requests = (case @current_filter
                                when :in_progress
                                  scoper.ticket_inprogress(current_user, requests_created_by)
                                when :closed
                                  scoper.ticket_closed(current_user, requests_created_by)
                                else
                                  scoper.awaiting_information(current_user, requests_created_by)
                             end).order(display_id: :desc).paginate(page: params[:page], per_page: REQUESTS_PER_PAGE)
    @offboarding_requests = offboarding_requests.includes(:actor_data, :ticket)
    @parent_template_title = Offboarding::Template.parent_template&.name
  end

  def requests_created_by
    session[:eof_created_by] = params[:eof_created_by].presence || session[:eof_created_by].presence || CREATED_BY_ME
  end

  def parse_params
    # EOB GA - remove request data setter
    @actor_data_attributes = sanitize_actor_data
    if validate_params(@actor_data_attributes)
      field_data_values, default_field_values = decode_and_symbolize(@actor_data_attributes)
      @offboarding_request.request_data = default_field_values if @actor_id == INITIATOR && !field_data_values[:field_data].nil?
      @offboarding_request.actor_data_attributes = field_data_values.merge(actor_id: @actor_id)
    else
      flash[:notice] = t('support.employee_offboarding.flash_msg.req_failure')
      redirect_to new_support_offboarding_path
    end
  end

  def build_offboarding_request
    @offboarding_request = scoper.build
    @offboarding_request.requester = current_user
    set_default_actor
  end

  # Note: Post actor CRUD, following need to be changed - Priya
  def set_default_actor
    @actor_id = params[:actor_id]&.to_i || INITIATOR
    @asset_form_actor = INITIATOR
    @software_form_actor = INITIATOR
  end

  def load_form
    form = offboarding_form.actor_form(@actor_id)
    @asset_form = offboarding_asset_form.actor_form(@asset_form_actor)
    @sw_form = offboarding_software_form.actor_form(@software_form_actor)
    @fields = form.active_fields.to_json
    @asset_fields = @asset_form.active_fields.to_json if @asset_form.present?
    @software_fields = @sw_form.active_fields.to_json if @sw_form.present?
    @multiselect_fields = JSON.parse(form.multi_select_fields.to_json)
  end

  def decode_and_symbolize(field_data_values)
    default_field_values = []
    field_data_values.deep_symbolize_keys!
    actor_fields_array = []
    # EOB GA - remove request data setter here
    if field_data_values[:field_data].present?
      field_data_values[:field_data].each do |field_hash| # field data
        default_field_values << field_hash if REQUEST_DATA_FIELDS.include?(field_hash[:name].to_sym)
        actor_fields_array << field_hash if field_hash[:name].gsub('actor_', '').to_i != 0
      end
      default_field_values << populate_actors_info(actor_fields_array) if @actor_id.eql?(INITIATOR)
    end
    return field_data_values, default_field_values
  end

  def construct_initiator_hash
    initiator_data = @offboarding_request.initiator_data
    available_fields = get_flattend_fields(initiator_data.field_data(transform_entity_attachments: true))
    visible_fields_data = available_fields.select { |field| visible_fields.include?(field['id']) } if visible_fields
    field_data = visible_fields_data.present? ? initiator_ofb_field_data(visible_fields_data) : initiator_ofb_field_data(available_fields)
    @initiator_hash = { field_data: field_data,
                        name: offboarding_actors.detect { |i| (i[:id] == INITIATOR) }[:name] }
  end

  def visible_fields
    current_actor.visible_initiator_fields
  end

  def get_flattend_fields(fields)
    all_fields = []
    fields.each do |field|
      if(field['options'] == 'dynamic')
        all_fields << field.except('options_meta')
        all_fields.concat(field['options_meta'])
      else
        all_fields << field
      end
    end
    all_fields
  end

  def offboarding_actors
    @ofb_actors ||= offboarding_asset_form.actors_from_cache
  end

  def offboarding_software_form
    @ofb_sw_form ||= current_account.offboarding_software_form
  end

  def scoper
    current_account.offboarding_requests
  end

  def current_actor
    @curr_actor ||= Offboarding::ServiceObjects::Actor.call(form: offboarding_asset_form, params: {actor_id: @asset_form_actor})
  end

  def require_feature
    access_denied unless logged_in? && current_account.support_v2_enabled? && current_user.offboarding_user?
  end

  def load_request
    @offboarding_request ||= @ob_id ? scoper.find(@ob_id) : scoper.find_by(display_id: params[:id])
    # @request_title = @offboarding_request.request_title
  end

  def load_visible_initiator_fields
    @visible_initiator_fields = Offboarding::ServiceObjects::Actor.call(form: offboarding_asset_form, params: {actor_id: @actor_id}).visible_initiator_fields
  end

  def reminder_status # false - 'completed'; true - 'send reminder'/'disabled'; nil - hide the skipped actor (since actor form fields/items not available)
    @reminder_status = {}
    actor_id = @offboarding_request.request_data[:actors].keys.detect { |actor_id| actor_id != Offboarding::Constants::INITIATOR.to_s } if @offboarding_request.request_data[:actors].present?
    if actor_id.blank?
      status = @offboarding_request.submission_completed?
      status = !status unless status.nil?
      @reminder_status[INITIATOR] = { status: status, delegatee: nil }
    else
      status = @offboarding_request.form_filled?(actor_id)
      status = !status unless status.nil?
      delegatee_id = @offboarding_request.request_data[:actors][actor_id].try(:[], "delegatee_id")
      @reminder_status[actor_id.to_i] = { status: status, delegatee: (delegatee_id.present? ? current_account.users.find_by(id: delegatee_id) : nil) }
    end
  end

  def load_stakeholder_actors
    is_initiator = params[:actor_id]&.to_i.eql?(INITIATOR)
    @actor_id = INITIATOR
    @asset_form_actor = is_initiator ? INITIATOR : active_actor(offboarding_asset_form)&.try(:[], :id)
    @software_form_actor = is_initiator ? INITIATOR : active_actor(offboarding_software_form)&.try(:[], :id)
  end

  def active_actor(form)
    form.active_users.find { |actor| actor[:id] != INITIATOR }
  end

  def construct_field_data
    @fields = []
    @field_data = {}
    datasource_value_hash, bo_value_hash = {}, {}
    @multiselect_field_values = {}
    @multiselect_fields.each { |field| @multiselect_field_values[field["name"]] = field["choices"] }
    @hr_data.field_data({ transform_entity_attachments: true }).each do |row| # field data
      row.deep_symbolize_keys!
      @fields << get_field_meta(row)
      datasource_value_hash, bo_value_hash = get_field_value_from_field_data(row, datasource_value_hash, bo_value_hash)
    end
    lookup_datasources_values(datasource_value_hash, bo_value_hash, @fields)
  end

  def construct_software_data
    @software_fields_data = @offboarding_request.filled_actor_data(@software_form_actor)&.software_data
    construct_cmdb_data(@sw_form, @software_fields_data)
  end

  def construct_asset_data
    @asset_fields_data = @offboarding_request.filled_actor_data(@asset_form_actor)&.asset_data
    construct_cmdb_data(@asset_form, @asset_fields_data)
  end

  def construct_cmdb_data(form, fields_data)
    multiselect_fields = JSON.parse(form.multi_select_fields.to_json)
    @multiselect_field_values = {}
    multiselect_fields.each { |field| @multiselect_field_values[field["name"]] = field["choices"] }
    fields_data.each do |id, cmdb_fields|
      fields = []
      @field_data = {}
      datasource_value_hash, bo_value_hash = {}, {}
      cmdb_fields.each do |row| # field data
        row.deep_symbolize_keys!
        fields << get_field_meta(row)
        datasource_value_hash, bo_value_hash = get_field_value_from_field_data(row, datasource_value_hash, bo_value_hash)
      end
      lookup_datasources_values(datasource_value_hash, bo_value_hash, fields)
      fields_data[id] = @field_data
    end
  end

  def get_field_meta(row)
    if ServiceFormField.lookup_field_check(row[:type])
      row
    elsif row[:options] == 'dynamic'
      construct_dynamic_meta(row)
    else
      field_meta(row)
    end
  end

  def get_field_value_from_field_data(field_data, datasource_value_hash, bo_value_hash)
    key = field_data[:id]
    case field_data[:type]
      when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_auto_complete] # added for existing requests
        @field_data[key] = CustomAutoCompleteHandler.method("get_#{field_data[:name]}_by_id").call(id: field_data[:value].to_i)
      when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]
        @field_data[key], @field_data[key + '_time'] = CustomDateTimeHandler.without_translation(option: field_data[:options], value: field_data[:value]) if field_data[:value].present?
      when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
        @field_data[key] = field_data[:value]
        if %w(dependent dynamic).include?(field_data[:options])
          field_data[:options_meta].each do |sub_item|
            datasource_value_hash, bo_value_hash = get_field_value_from_field_data(sub_item, datasource_value_hash, bo_value_hash)
          end
        end
      when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
        handle_field_data_custom_lookup(key, field_data, datasource_value_hash, bo_value_hash)
      else
        @field_data[key] = field_data[:value]
    end
    [datasource_value_hash, bo_value_hash]
  end

  def handle_field_data_custom_lookup(key, field_data, datasource_value_hash, bo_value_hash)
    @field_data[key] = field_data[:value].present? ? field_data[:datasource].to_i : ""
    field_data[:value] = parse_field_value(field_data[:value])
    value = field_data[:value].is_a?(Array) ? field_data[:value].map(&:to_i) : field_data[:value].to_i
    return if value.blank?
    if bo_lookup_datasource?(field_data[:datasource])
      handle_bo_lookup(key, field_data, bo_value_hash, value)
    else
      handle_datasource_lookup(key, field_data, value, datasource_value_hash)
    end
  end

  def parse_field_value(value)
    (value.is_a?(String) && value.include?(',')) ? value.split(',') : value
  end

  def handle_bo_lookup(key, field_data, bo_value_hash, value)
    datasource = bo_id_from_datasource(field_data[:datasource])
    @field_data[key] = field_data[:datasource]
    bo_value_hash[datasource] ||= {}
    bo_value_hash[datasource][key] = value
  end

  def handle_datasource_lookup(key, field_data, value, datasource_value_hash)
    datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field_data[:datasource].to_i]
    @field_data[key] = field_data[:datasource].to_i
    datasource_value_hash[datasource] ||= {}
    datasource_value_hash[datasource][key] = value
  end

  # eg: datasource_value_hash: {:locations=>{"cf_lookup_location_1"=>11, "cf_lookup2_location_1"=>12}, :requesters=>{"cf_lookup3_requester_1"=>18}}
  def lookup_datasources_values(datasource_value_hash, bo_value_hash, fields)
    return unless datasource_value_hash.any? || bo_value_hash.any?
    field_name_source_mapping = {}
    field_name_source_mapping = get_source_values(datasource_value_hash, {lookup_usr_resp_with_email: true}) if datasource_value_hash.present?
    field_name_source_mapping.merge!(bo_values(bo_value_hash)) if bo_value_hash.present?
    load_lookup_values(field_name_source_mapping, fields)
  end

  def load_lookup_values(field_name_source_mapping, fields)
    fields&.each do |field|
      load_lookup_values(field_name_source_mapping, field[:fields]) if field[:field_options][:isSection]&.to_bool
      next unless ServiceFormField.lookup_field_check(field[:type])
      source_value = field_name_source_mapping.dig(field[:id]) || {}
      if source_value.is_a?(Array)
        values = []
        source_value.each { |value| values << get_value(field, value) }
        @field_data[field[:id]] = values
      else
        @field_data[field[:id]] = get_value(field, source_value)
      end
    end
  end

  def get_value(field, source_value)
    if field[:datasource].to_i.eql?(LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations]) || field[:type].eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup])
      source_value.any? ? {id: source_value.dig(:id)&.to_s, name: source_value.dig(:value)} : nil
    else
      source_value.dig(:value)
    end
  end

  def load_request_details
    @hr_data = @offboarding_request.initiator_data
    construct_field_data
  end

  def get_status
    params[:category] = nil if params[:category] and !params[:category].to_sym.in?(FILTER)
    @current_filter ||= set_cookie "category", :awaiting
  end

  # Validation for Employee Offboarding Form Lookup Fields
  def validate_params(data_attributes)
    return validate_input_lookup_fields(obj: data_attributes['field_data'])
  end

  def validate_input_lookup_fields(obj:)
    obj.each do |field|
      return false unless validate_dynamic_section_fields(obj: field['options_meta']) if check_dynamic_section_fields?(field)
      return false unless validate_lookup_fields(field['value']) && validate_value(field['field_options'], false, field['value'], true) if check_field_type?(field)
    end if obj
    true
  end

  def check_field_type?(field)
    [ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]].include?(field['type']) && !(field['value'].blank?)
  end

  def check_dynamic_section_fields?(field)
    (field['options'] == 'dynamic') && !(field['options_meta'].blank?)
  end

  def validate_dynamic_section_fields(obj:)
    obj.each do |field|
      return false unless validate_lookup_fields(field['value']) && validate_value(field['field_options'], false, field['value'], true) if check_field_type?(field)
    end if obj
    true
  end

  def validate_lookup_fields(field_value)
    case field_value
    when Array
      return field_value.all? { |item| item.to_i.to_s == item }
    when String
      return field_value.to_i.to_s == field_value
    else return false
    end
  end

  def construct_lookup_field_data(item, item_id)
    if item[:type] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
      item[:value] = item[:value].split(",") if item[:value].is_a?(String)
      value = item[:value]&.map(&:to_i)
      value_name = get_item_lookup_field_resolved_value(item[:datasource], value)
      values_list = []
      value_name.each { |k, v| values_list << { id: k, name: v } }
      @item_data[item_id][item[:name]] = values_list

      @transient_item_values[item[:name]] = values_list.map { |v| v[:id] }.join(',')
    else
      value_name = get_item_lookup_field_resolved_value(item[:datasource], item[:value])
      @item_data[item_id][item[:name]] = (value_name ? {id: item[:value], name: value_name} : {id: ''})
      @transient_item_values[item[:name]] = @item_data[item_id][item[:name]][:id]
    end
  end

  # Sanitizing only params not params[cname]
  def sanitize_actor_data
    actor_data = JSON.parse(params[:actor_data_attributes])
    actor_data["field_data"] = sanitize_field_data(actor_data["field_data"])
    %w[software_data asset_data].each do |attr|
      actor_data[attr].each do |_, item_field_data|
        sanitize_field_data(item_field_data)
      end
    end
    actor_data
  end

  def sanitize_field_data(field_data)
    field_data.each do |field|
      sanitize_field(field)
      field['options_meta']&.each do |section_field|
        sanitize_field(section_field)
      end
    end
  end

  def sanitize_field(field)
    value = field["value"]
    field["value"] = sanitize_input(value)
    # ToDo: Should Validate field and label with Form Field.
    # We're using CGI since the same method used in frontend.
    field["name"] = CGI.escapeHTML(field["name"]) if field["name"]
    field["label"] = field["label"] if field["label"]
  end

  def get_item_lookup_field_resolved_value(datasource, field_value)
    return LookupFields::ViewHandler.get_datasource_value(datasource.to_i, field_value) unless bo_lookup_datasource?(datasource)
    bo_id = bo_id_from_datasource(datasource)
    field_value.is_a?(Array) ? bo_source_values(bo_id, field_value) : bo_value(bo_id, field_value)
  end
end
