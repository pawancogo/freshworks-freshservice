module SupportOnboardingControllerMethods
  include EmpOnboardingCatalogItemMethods
  include SupportOnboardingFormservMethods
  include FormService::ControllerMethods
  include LookupFields::HandlerMethods
  include Support::EmployeeOnboarding::RequestBuilderHelper
  private

  def load_user_requests
    onboarding_requests = (case @current_filter
                                when :in_progress
                                 scoper.ticket_inprogress(current_user, requests_created_by)
                                when :closed
                                  scoper.ticket_closed(current_user, requests_created_by)
                                else
                                  scoper.awaiting_information(current_user, requests_created_by)
                            end).order(display_id: :desc).paginate(page: params[:page], per_page: 10)
    @onboarding_requests = onboarding_requests.includes(:actor_data, :ticket)
    @parent_template_title = EmployeeOnboardingTemplate.parent_template.name
  end

  def requests_created_by
    session[:eob_created_by] = params[:eob_created_by].presence || session[:eob_created_by].presence || CREATED_BY_ME
  end

  def parse_params
    # EOB GA - remove request data setter
    @actor_data_attributes = sanitize_actor_data
    if @actor_data_attributes.present? && validate_params(@actor_data_attributes)
      field_data_values, default_field_values = decode_and_symbolize(@actor_data_attributes)
      @onboarding_request.request_data = default_field_values if @actor_id == INITIATOR
      @onboarding_request.actor_data_attributes = field_data_values.merge(actor_id: @actor_id)
    else
      flash[:notice] = t('support.employee_onboarding.flash_msg.req_failure')
      redirect_to new_support_employee_onboarding_path
    end
  end

  def build_onboarding_request
    @onboarding_request = scoper.build
    @onboarding_request.requester = current_user
    set_default_actor
  end
  
  # Note: Post actor CRUD, following need to be changed - Priya
  def set_default_actor 
    @actor_id = INITIATOR
  end

  def load_form
    form = onboarding_form.actor_form(@actor_id)
    @fields = form.active_fields.to_json
    @multiselect_fields = JSON.parse(form.multi_select_fields.to_json)
    load_form_items unless @actor_id.eql?(INITIATOR)
  end

  def decode_and_symbolize(field_data_values)
    default_field_values = []
    field_data_values.deep_symbolize_keys!
    actor_fields_array = []
    # EOB GA - remove request data setter here
    if field_data_values[:field_data].present?
      field_data_values[:field_data].each do |field_hash| #field data
       default_field_values << field_hash if REQUEST_DATA_FIELDS.include?(field_hash[:name].to_sym)
       actor_fields_array << field_hash if field_hash[:name].gsub('actor_', '').to_i != 0
      end
    default_field_values << populate_actors_info(actor_fields_array) if @actor_id.eql?(INITIATOR)
    end
    return field_data_values, default_field_values
  end

  def construct_initiator_hash
    initiator_data = @onboarding_request.initiator_data
    available_fields = get_flattend_fields(initiator_data.field_data({ transform_entity_attachments: true }))
    visible_fields_data = available_fields.select { |field| visible_fields.include?(field['id']) }
    @initiator_hash = { field_data: initiator_onb_field_data(visible_fields_data), item_data: (current_actor.items_visible ? initiator_data.items : []),
                        name: onboarding_actors.detect { |i| (i[:id] == INITIATOR) }[:name] }
  end

  def visible_fields
    current_actor.visible_initiator_fields unless current_actor.id.eql?(INITIATOR)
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

  def onboarding_actors
     @onb_actors ||= onboarding_form.actors_from_cache
  end

  def scoper
    current_account.employee_onboardings
  end

  def current_actor
    @curr_actor ||= ServiceObjects::EmployeeOnboarding::Actor.call(form: onboarding_form, params: {actor_id: @actor_id})
  end

  def require_feature 
    access_denied unless logged_in? && current_user.onboarding_user?
  end

  def load_request
    @onboarding_request ||= @ob_id ? scoper.find(@ob_id) : scoper.find_by_param(params[:id],current_account)
    @request_title = @onboarding_request.request_title
  end

  def reminder_status # false - 'completed'; true - 'send reminder'/'disabled'; nil - hide the skipped actor (since actor form fields/items not available)
    @reminder_status = {}
    (onboarding_form.active_actor_ids - [INITIATOR]).each do |actor_id|
      status = @onboarding_request.form_filled?(actor_id)
      status = !status unless status.nil?
      delegatee_id = @onboarding_request.request_data[:actors][actor_id.to_s].try(:[], "delegatee_id")
      @reminder_status[actor_id] = { status: status, delegatee: (delegatee_id.present? ? current_account.users.find_by(id: delegatee_id) : nil) }
    end
  end

  def construct_field_data
    @fields = []
    @field_data = {}
    datasource_value_hash, bo_value_hash = {}, {}
    time_zone_offset = Time.zone.now.utc_offset
    @multiselect_field_values = {}
    @multiselect_fields.each { |field| @multiselect_field_values[field["name"]] = field["choices"] }
    @hr_data.field_data({ transform_entity_attachments: true }).each do |row| # field data
      row.deep_symbolize_keys!
      @fields << get_field_meta(row)
      datasource_value_hash, bo_value_hash = get_field_value_from_field_data(row, datasource_value_hash, bo_value_hash)
    end
    lookup_datasources_values(datasource_value_hash, bo_value_hash)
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

  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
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
        @field_data[key] = field_data[:value].present? ? field_data[:datasource].to_i : ""
        field_data[:value] = ((field_data[:value]&.is_a?(String) && field_data[:value]&.include?(',')) ? field_data[:value]&.split(',') : field_data[:value])
        value = (field_data[:value]&.is_a?(Array)) ? field_data[:value]&.map(&:to_i) : field_data[:value].to_i
        return unless value.present?
        if bo_lookup_datasource?(field_data[:datasource])
          datasource = bo_id_from_datasource(field_data[:datasource])
          @field_data[key] = field_data[:datasource]
          bo_value_hash[datasource] ||= {}
          bo_value_hash[datasource][key] = value
        else
          datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field_data[:datasource].to_i]
          @field_data[key] = field_data[:datasource].to_i
          datasource_value_hash[datasource] ||= {}
          datasource_value_hash[datasource][key] = value
        end
      else
        @field_data[key] = field_data[:value]
    end
    [datasource_value_hash, bo_value_hash]
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity


  # eg: datasource_value_hash: {:locations=>{"cf_lookup_location_1"=>11, "cf_lookup2_location_1"=>12}, :requesters=>{"cf_lookup3_requester_1"=>18}}
  def lookup_datasources_values(datasource_value_hash, bo_value_hash)
    return unless datasource_value_hash.any? || bo_value_hash.any?
    field_name_source_mapping = {}
    field_name_source_mapping = get_source_values(datasource_value_hash, {lookup_usr_resp_with_email: true}) if datasource_value_hash.present?
    field_name_source_mapping.merge!(bo_values(bo_value_hash)) if bo_value_hash.present?
    load_lookup_values(field_name_source_mapping, @fields)
  end

  def load_lookup_values(field_name_source_mapping, fields)
    fields&.each do |field|
      load_lookup_values(field_name_source_mapping, field[:fields]) if field[:field_options][:isSection]&.to_bool
      next unless field[:type].eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint]) || field[:type].eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup])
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

  def construct_item_data
    @items = []
    @item_data = {}
    item_data_fields = {}
    item_additional_data = {}
    @total_cost = 0
    time_zone_offset = Time.zone.now.utc_offset
    @hr_data.item_data.select { |key, value| key.eql?("additional_data") ? item_additional_data[key] = value : item_data_fields[key] = value }
    item_details = catalog_item_scoper.includes(:icon).where(id: item_data_fields.keys).index_by(&:id) # Pointing time data
    item_data_fields.each do |key, value|
      item_id = key.to_i
      @item_data[item_id] = {}
      business_rules_item_data[:requested_item_values][key.to_s] = {
        item_id: key.to_s,
        selected: 'true',
        requested_item_value_attributes: {}
      }

      @transient_item_values = business_rules_item_data.dig(
        :requested_item_values,
        key.to_s,
        :requested_item_value_attributes
      )

      next unless item_details[item_id]
      catalog_item = item_details[item_id]
      @multiselect_field_values = {}
      catalog_item.multi_select_dropdown_fields.each { |field| @multiselect_field_values[field.name] = field.admin_choices }
      fields = []
      unless value.empty?
        value.each {|row|
          row.deep_symbolize_keys!
          field_type = row[:type].to_i
          #dynamic section field construction for rendering items
          if row[:options] == "dynamic"
            fields << construct_dynamic_meta(row)
          elsif Catalog::ItemFormField.lookup_field_check(field_type)
            fields << row
          else
            fields << field_meta(row)
          end
          if field_type.eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]) && row[:value].present?
            name_date_part = row[:name] + '_date'
            name_time_part = row[:name] + '_time'

            @item_data[item_id][name_date_part], @item_data[item_id][name_time_part] = CustomDateTimeHandler.without_translation(option: row[:options], value: row[:value])

            @transient_item_values[name_date_part] = @item_data[item_id][name_date_part]
            @transient_item_values[name_time_part] = @item_data[item_id][name_time_part]
          elsif field_type.eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown])
            @item_data[item_id][row[:name]] = row[:value]

            @transient_item_values[row[:name]] = row[:value]

            row[:options_meta].each { |sub_item|
              if sub_item[:type].to_i.eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]) && sub_item[:value].present?
                name_date_part = sub_item[:name] + '_date'
                name_time_part = sub_item[:name] + '_time'
                @item_data[item_id][name_date_part], @item_data[item_id][name_time_part] = CustomDateTimeHandler.without_translation(option: sub_item[:options], value: sub_item[:value])

                @transient_item_values[name_date_part] = @item_data[item_id][name_date_part]
                @transient_item_values[name_time_part] = @item_data[item_id][name_time_part]

              elsif Catalog::ItemFormField.lookup_field_check(sub_item[:type].to_i)
                construct_lookup_field_data(sub_item, item_id)
              else
                @item_data[item_id][sub_item[:name]] = sub_item[:value]

                @transient_item_values[sub_item[:name]] = sub_item[:value]
              end
              sub_item[:options_meta].each {|item|
                @item_data[item_id][item[:name]] = item[:value]

                @transient_item_values[item[:name]] = item[:value]
             } if sub_item[:options_meta].present? 
            } if row[:options_meta].present?
          elsif Catalog::ItemFormField.lookup_field_check(field_type)
            construct_lookup_field_data(row, item_id)
          else
            @item_data[item_id][row[:name]] = row[:value]
            @transient_item_values[row[:name]] = row[:value]
          end
        }
      end
      is_quantity_visible = item_details[item_id].is_quantity_visible?
      item_add_meta = item_additional_data.dig('additional_data', item_id.to_s) || {'quantity' => CATALOG_ITEM_DEFAULT_QUANTITY}
      additional_data = is_quantity_visible ? item_add_meta : nil
      cost = item_details[item_id].is_cost_visible? ? item_details[item_id].cost : nil
      item_hash = {id: item_id, name: item_details[item_id].name, cost: cost, icon_url: item_details[item_id].icon_url, fields: fields}
      item_hash.merge!(additional_data: additional_data) if Account.current.support_v2?
      @items << item_hash
      cost = (cost.present? && item_add_meta.present?) ? item_details[item_id].cost * item_add_meta['quantity'].to_i : cost
      @total_cost += cost unless cost.nil?
    end
  end
  
  def load_request_details(actor_id = INITIATOR)
    @rep_manager = current_account.users.find_by(id: @onboarding_request.reporting_manager)
    @hr_data = (actor_id == INITIATOR) ? @onboarding_request.initiator_data : @onboarding_request.filled_actor_data(actor_id)
    construct_field_data
    construct_item_data
  end
  
  def get_status
    params[:category] = nil if params[:category] and !params[:category].to_sym.in?(FILTER)
    @current_filter ||= set_cookie "category", :awaiting
  end

  # Validation for Employee Onboarding
  # ToDo need to Validate Catalog Item Data
  def validate_params(data_attributes)
    return validate_field_data(data_attributes['field_data'])
  end

  def validate_input_lookup_fields(obj:)
      obj.each do |field|
        return false unless validate_dynamic_section_fields(obj: field['options_meta']) if check_dynamic_section_fields?(field)
        return false unless validate_lookup_fields(field['value']) && validate_value(field['field_options'], false, field['value'], true) if check_field_type?(field)
      end if obj
    true
  end

  def check_field_type?(field)
    Catalog::ItemFormField.lookup_field_check(field['type']) && !(field['value'].blank?)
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

  def validate_field_data(field_data)
    return validate_input_lookup_fields(obj: field_data)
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
    actor_data = JSON.parse(params[:actor_data_attributes].presence || 'null')
    return if actor_data.nil?
    params[:actor_data_attributes] = actor_data
    actor_data["field_data"] = sanitize_field_data(actor_data["field_data"])
    actor_data["item_data"].each do |key, item_field_data|
      next if key.eql?('additional_data')
      sanitize_field_data(item_field_data)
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

  def business_rules_params
    @_business_rules_params ||= @actor_data_attributes[:item_data].each_with_object({requested_item_values: {}}) do |(key, value), output|
      next if key.eql?(:additional_data)
      output[:requested_item_values][key.to_s] = {
        item_id: key.to_s,
        selected: 'true',
        requested_item_value_attributes: requested_item_hash(value)
      }
    end.with_indifferent_access
  end

  # construct a variable with item values in structure suitable for service request creation.
  # for use in business rules for service requests.
  def business_rules_item_data
    @_business_rules_item_data ||= HashWithIndifferentAccess.new({requested_item_values: {}})
  end

  def requested_item_hash(form_item_data)
    form_item_data.each_with_object({}) do |item_field, output|
      next unless item_field[:name].present?
      output[item_field[:name]] = item_field[:value]

      item_field[:options_meta].each do |nested_field|
        output[nested_field[:name]] = nested_field[:value]

        nested_field[:options_meta].each do |dependent_field|
          output[dependent_field[:name]] = dependent_field[:value]
        end
      end
    end
  end

  def get_item_lookup_field_resolved_value(datasource, field_value)
    return LookupFields::ViewHandler.get_datasource_value(datasource.to_i, field_value) unless bo_lookup_datasource?(datasource)
    bo_id = bo_id_from_datasource(datasource)
    field_value.is_a?(Array) ? bo_source_values(bo_id, field_value) : bo_value(bo_id, field_value)
  end

  def sanitize_input(value)
    value.is_a?(String) ? RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(value).try(:gsub, '&amp;', '&')) : value
  end
end
