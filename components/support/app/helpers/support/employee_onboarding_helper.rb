# frozen_string_literal: true
module Support::EmployeeOnboardingHelper
  include SupportOnboardingFormservMethods
  include ActionView::Helpers::TagHelper
  # [{label: "Employee Name", value: "Rachel", type: 1001}, {label:, value: , type:}...]
  include LookupFields::HandlerMethods
  include SupportSortFilterUtil

  def onboarding_field_data(onb_data, options = {})
    onb_field_data_with_lookup(onb_data, options)
  end

  def initiator_onb_field_data(onb_data, options = {})
    initiator_onb_field_data_with_lookup(onb_data, options)
  end

  def api_fields_with_lookup_meta(onb_data, lookup_meta = false)
    construct_onb_field_data(onb_data)
    Hash.new.tap do |response|
      response[:fields] = @res_data
      response[:lookup_values] = eob_api_lookup_meta if lookup_meta
    end
  end

  def eob_filter_list
    filter = FormService::EmpOnboardingConstants::FILTER
    f_list = filter.map  do |f|
                [ I18n.t("support.employee_onboarding.index.filter.#{f}"),
                  fetch_requests_support_employee_onboarding_index_path(category: f),
                  (@current_filter == f)] end
    dropdown_menu f_list, get_toolbar_link_options('#onboarding-tickets'.freeze).except('data-ignore-portal')
  end

  def requests_raised_by
    (requests_created_by == FormService::EmpOnboardingConstants::CREATED_BY_ALL) ? I18n.t('all') : I18n.t('ticket.myself')
  end

  def eob_user_list
    f_list = [ [I18n.t('ticket.myself'), fetch_requests_support_employee_onboarding_index_path(eob_created_by: FormService::EmpOnboardingConstants::CREATED_BY_ME), (requests_created_by == FormService::EmpOnboardingConstants::CREATED_BY_ME)],   [:divider],
    [I18n.t('all'), fetch_requests_support_employee_onboarding_index_path(eob_created_by: FormService::EmpOnboardingConstants::CREATED_BY_ALL), (requests_created_by == FormService::EmpOnboardingConstants::CREATED_BY_ALL)]]
    dropdown_menu f_list, get_toolbar_link_options('#onboarding-tickets'.freeze).except('data-ignore-portal')
  end

  def ticket_path_for(request, current_filter)
    return support_employee_onboarding_path(request) if current_filter.to_s == 'awaiting'
    ticket_id = request.onb_tkt_display_id || archived_tkt_id(request)
    ticket_id.present? ? support_ticket_path(ticket_id) : support_employee_onboarding_path(request)
  end

  private

  def archived_tkt_id(req)
    account.archived_tickets.find_by(ticket_id: req.ticket_id)&.display_id
  end

  def onb_field_data_with_lookup(onb_data, options)
    construct_onb_field_data(onb_data)
    populate_lookup_values(options)
  end

  def initiator_onb_field_data_with_lookup(onb_data, options)
    construct_onb_field_data(onb_data)
    populate_initiator_lookup_values(options)
  end

  def construct_onb_field_data(onb_data)
    @datasource_value_hash = {}
    @bo_value_hash = {}
    @res_data = []
    return @res_data unless onb_data
    onb_data.each do |field|
      construct_individual_field(field)
    end
  end

  def construct_individual_field(field)
    field.deep_symbolize_keys!
    label = retrieve_label(field[:label], field[:name])
    value = retrieve_value(field)
    construct_lookup_field_source_hash(field) if field[:type] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint] || field[:type] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
    field_data = { name: field[:name], label: label, value: value, type: field[:type]}
    field_data[:date_only] = field.dig(:options).eql?('date_only') if field[:type].eql?(CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type])
    @res_data << field_data
    return if field[:options_meta].blank?
    field[:options_meta].each { |section_field| construct_individual_field(section_field) }
  end

  def retrieve_label(label, name)
    FormService::EmpOnboardingConstants.default_field_names.include?(name) ? I18n.t("js_translations.employee_onboarding.default_fields.#{name}") : label
  end

  def time_zone_offset
    @utc_offset ||= Time.zone.now.utc_offset
  end

  def retrieve_value(field)
    return field[:value] unless field[:value].present?
    val = case field[:type]
          when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_auto_complete] # added for existing requests
            CustomAutoCompleteHandler.method("get_#{field[:name]}_by_id").call(id: field[:value].to_i)
           when ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]
             CustomDateTimeHandler.with_translation(option: field[:options], value: field[:value])
           when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_url]
             content_tag(:a, h(field[:value]), href: field[:value], target: '_blank', rel: 'noreferrer')
           when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
             field[:value].present? ? (field[:value].is_a?(Array) ? field[:value]&.map(&:to_i) : field[:value].to_i) : field[:value]
           when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
             @multiselect_field_values ||= {}
             @multiselect_fields ||= JSON.parse(account.employee_onboarding_form.actor_form(FormService::EmpOnboardingConstants::INITIATOR).multi_select_fields.to_json)
             @multiselect_fields.each { |multi_field| @multiselect_field_values[multi_field['name']] = multi_field['choices'] } if @multiselect_field_values.blank?
             get_multiselect_choices(field)&.map { |choice| choice[:value] }
           else
             field[:value]
          end
    val
  end

  def construct_lookup_field_source_hash(field)
    return unless field[:value]
    if field[:value].is_a?(Array)
      value = (field[:value]&.join(', ').blank? ? '' : field[:value]&.map(&:to_i))
    else
      value = ((field[:value].is_a?(String) && field[:value].include?(',')) ? field[:value].split(',')&.map(&:to_i) : field[:value].to_i)
    end
    if bo_lookup_datasource?(field[:datasource])
      datasource = bo_id_from_datasource(field[:datasource])
      @bo_value_hash[datasource] ||= {}
      @bo_value_hash[datasource][field[:name]] = value
    else
      datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field[:datasource].to_i]
      @datasource_value_hash[datasource] ||= {}
      @datasource_value_hash[datasource][field[:name]] = value
    end
  end

  def populate_lookup_values(options = {})
    return @res_data unless @datasource_value_hash.any? || @bo_value_hash.any?
    field_name_source_mapping = {}
    field_name_source_mapping = get_lookup_source_values(@datasource_value_hash, options) if @datasource_value_hash.present?
    field_name_source_mapping.merge!(bo_lookup_values(@bo_value_hash)) if @bo_value_hash.present?
    final_lookup_data(field_name_source_mapping)
  end

  def populate_initiator_lookup_values(options = {})
    return @res_data unless @datasource_value_hash.any? || @bo_value_hash.any?
    field_name_source_mapping = {}
    field_name_source_mapping = get_source_values(@datasource_value_hash, options) if @datasource_value_hash.present?
    field_name_source_mapping.merge!(bo_values(@bo_value_hash)) if @bo_value_hash.present?
    final_lookup_data(field_name_source_mapping)
  end

  def final_lookup_data(field_name_source_mapping)
    @res_data.each do |field|
      update_lookup_field_value(field, field_name_source_mapping) if lookup_bigint_or_multi_type?(field)
    end
  end

  def update_lookup_field_value(field, field_name_source_mapping)
    value = field_name_source_mapping.dig(field[:name])
    field[:value] = format_lookup_value(value)
  end

  def lookup_bigint_or_multi_type?(field)
    field[:type].eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint]) || field[:type] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
  end

  def format_lookup_value(value)
    if value.is_a?(Array)
      value.map { |choice| choice[:value] }.join(', ')
    else
      value&.dig(:value)
    end
  end

  # rubocop:disable Rails/HelperInstanceVariable, Cop/CopDisableFinder
  def eob_api_lookup_meta
    lookup_mapping = get_api_source_values(@datasource_value_hash, true)
    lookup_mapping.merge!(bo_lookup_values(@bo_value_hash)) if @bo_value_hash.present?
    lookup_mapping
  end
  # rubocop:enable Rails/HelperInstanceVariable, Cop/CopDisableFinder

  def account
    @current_account ||= Account.current
  end
end
