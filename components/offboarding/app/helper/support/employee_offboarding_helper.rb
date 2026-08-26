# frozen_string_literal: true
module Support
  module EmployeeOffboardingHelper
    include SupportOnboardingFormservMethods
    include ActionView::Helpers::TagHelper
    include LookupFields::HandlerMethods
    include SupportSortFilterUtil

    def eoff_filter_list
      filter = Offboarding::Constants::FILTER
      f_list = filter.map  do |f|
                  [ I18n.t("support.employee_offboarding.index.filter.#{f}"),
                    fetch_requests_support_offboarding_index_path(category: f),
                    (@current_filter == f)] end
      dropdown_menu f_list, get_toolbar_link_options('#offboarding-tickets'.freeze).except('data-ignore-portal')
    end

    def requests_raised_by
      (requests_created_by == Offboarding::Constants::CREATED_BY_ALL) ? I18n.t('all') : I18n.t('ticket.myself')
    end

    def eofb_user_list
      f_list = [ [I18n.t('ticket.myself'), fetch_requests_support_offboarding_index_path(eof_created_by: Offboarding::Constants::CREATED_BY_ME), (requests_created_by == Offboarding::Constants::CREATED_BY_ME)],   [:divider],
      [I18n.t('all'), fetch_requests_support_offboarding_index_path(eof_created_by: Offboarding::Constants::CREATED_BY_ALL), (requests_created_by == Offboarding::Constants::CREATED_BY_ALL)]]
      dropdown_menu f_list, get_toolbar_link_options('#offboarding-tickets'.freeze).except('data-ignore-portal')
    end

    def ticket_path_for(request, current_filter)
      return support_offboarding_path(request) if current_filter.to_s == 'awaiting'
      ticket_id = request.ofb_tkt_display_id || archived_tkt_id(request)
      ticket_id.present? ? support_ticket_path(ticket_id) : support_offboarding_path(request)
    end

    private

    def archived_tkt_id(req)
      account.archived_tickets.find_by(ticket_id: req.ticket_id)&.display_id
    end

    def offboarding_field_data(offb_data, options = {})
      offb_field_data_with_lookup(offb_data, options)
    end

    def initiator_ofb_field_data(offb_data, options = {})
      initiator_offb_field_data_with_lookup(offb_data, options)
    end

    def api_fields_with_lookup_meta(offb_data, lookup_meta = false)
      construct_offb_field_data(offb_data)
      Hash.new.tap do |response|
        response[:fields] = @res_data
        response[:lookup_values] = eofb_api_lookup_meta if lookup_meta
      end
    end

    def offb_field_data_with_lookup(offb_data, options)
      construct_offb_field_data(offb_data)
      populate_lookup_values(options)
    end

    def initiator_offb_field_data_with_lookup(offb_data, options)
      construct_offb_field_data(offb_data)
      populate_initiator_lookup_values(options)
    end

    def construct_offb_field_data(offb_data)
      @datasource_value_hash = {}
      @bo_value_hash = {}
      @res_data = []
      return @res_data unless offb_data
      offb_data.each do |field|
        construct_offb_individual_field(field)
      end
    end

    def construct_offb_individual_field(field)
      field.deep_symbolize_keys!
      label = retrieve_offb_label(field[:label], field[:name])
      value = retrieve_offb_value(field)
      construct_offb_lookup_field_source_hash(field) if ServiceFormField.lookup_field_check(field[:type])
      field_data = { name: field[:name], label: label, value: value, type: field[:type]}
      field_data[:date_only] = field.dig(:options).eql?('date_only') if field[:type].eql?(CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type])
      @res_data << field_data
      return if field[:options_meta].blank?
      field[:options_meta].each { |section_field| construct_offb_individual_field(section_field) }
    end

    def retrieve_offb_label(label, name)
      Offboarding::Constants.default_field_names.include?(name) ? I18n.t("js_translations.employee_offboarding.default_fields.#{name}") : label
    end

    def time_zone_offset
      @utc_offset ||= Time.zone.now.utc_offset
    end

    def retrieve_offb_value(field)
      return field[:value] if field[:value].blank?
      case field[:type]
            when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_auto_complete] # added for existing requests
              retrieve_custom_auto_complete_value field
             when ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]
               retrieve_custom_date_time_value field
             when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_url]
               retrieve_custom_url_value field
             when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
               retrieve_custom_lookup_value field
             when ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
               retrieve_custom_multi_select_dropdown_value field
             else
               field[:value]
      end
    end

    def retrieve_custom_auto_complete_value(field)
      CustomAutoCompleteHandler.method("get_#{field[:name]}_by_id").call(id: field[:value].to_i)
    end

    def retrieve_custom_date_time_value(field)
      CustomDateTimeHandler.with_translation(option: field[:options], value: field[:value])
    end

    def retrieve_custom_url_value(field)
      content_tag(:a, h(field[:value]), href: field[:value], target: '_blank', rel: 'noreferrer')
    end

    def retrieve_custom_lookup_value(field)
      field[:value].present? ? (field[:value].is_a?(Array) ? field[:value]&.map(&:to_i) : field[:value].to_i) : field[:value]
    end

    def retrieve_custom_multi_select_dropdown_value(field)
      offboarding_form_multiselect_fields = JSON.parse(account.employee_offboarding_form.actor_form(Offboarding::Constants::INITIATOR).multi_select_fields.to_json)
      asset_form_multiselect_fields = JSON.parse(account.offboarding_asset_form.actor_form(Offboarding::Constants::INITIATOR).multi_select_fields.to_json)
      software_form_multiselect_fields = JSON.parse(account.offboarding_software_form.actor_form(Offboarding::Constants::INITIATOR).multi_select_fields.to_json)
      if asset_form_multiselect_fields.any? { |f| f["id"] == field[:id] }
        return fetch_multiselect_values(asset_form_multiselect_fields, field)
      elsif software_form_multiselect_fields.any? { |f| f["id"] == field[:id] }
        return fetch_multiselect_values(software_form_multiselect_fields, field)
      else
        return fetch_multiselect_values(offboarding_form_multiselect_fields, field)
      end
    end

    def fetch_multiselect_values(multiselect_fields, field)
      @multiselect_field_values = {}
      multiselect_fields.each { |multi_field| @multiselect_field_values[multi_field['name']] = multi_field['choices'] }
      get_multiselect_choices(field)&.map { |choice| sanitize_input(CGI.unescapeHTML(choice[:value])) }
    end

    def construct_offb_lookup_field_source_hash(field)
      return unless field[:value]
      value = fetch_lookup_field_value(field)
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

    def build_attachment_field_data(entity_type = nil, options = {})
      {
        label: options.fetch(:label, Faker::Lorem.sentence(word_count: 2)),
        custom: options.fetch(:custom, true),
        placeholder: options.fetch(:placeholder, Faker::Lorem.sentence(word_count: 2)),
        required: options.fetch(:required, true),
        field_options: {
          visible_in_portal: options.fetch(:visible_in_portal, true),
          formserv_accepted_file_types: options[:file_types] || FORMSERV_ACCEPTED_FILE_TYPES_DEFAULT,
          formserv_maximum_number_of_files: options[:max_files] || FORMSERV_MAXIMUM_NUMBER_OF_FILES_DEFAULT,
          bot_question: ''
        },
        visible: true,
        type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
        fields: options[:fields] || [],
        position: options[:position],
        hint: Faker::Lorem.sentence(word_count: 2)
      }
    end

    def form_default_fields_v2_with_attachment
      {
        initiator: [
          {label: 'Employee Name', column_name: 'employee_name', name: 'employee_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: 'custom_text', field_class: 'actor_1', default: false, required: false},
          {label: 'Employee Email Address', column_name: 'actor_3', name: 'actor_3', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: 'custom_email', field_class: 'actor_1', default: true, required: true},
          {label: 'Department', column_name: 'department_name', name: 'department_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: false, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: '', link: '/lookup_choices', conditions: '[]'}},
          {label: 'Reporting Manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: '', link:'/lookup_choices', conditions: '[]'}},
          build_attachment_field_data
        ],
        reporting_manager: [
            {label: 'Select Block', column_name: 'block', name: 'cf_block', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
            {label: 'Select Wing', column_name: 'wing', name: 'cf_wing', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
            {label: 'Select Workstation', column_name: 'cf_workstation_no', name: 'workstation_no', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false}
          ],
        employee: []
      }
    end

    def create_v2_fields_and_actors_with_attachment
      load_employee_offboarding_form.reload.bulk_update_fields({fields: v2_fields_attachment})
      sync_eob_data
      create_actors
    end

    def create_actors(actors = actor_json)
      load_employee_offboarding_form.form_data[:actors] = actors
      load_employee_offboarding_form.update_columns(form_data: load_employee_offboarding_form.form_data)
    end

    def actor_json
      [ {'id': 1, 'name': I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:initiator]), 'active': true, 'internal': true},
        {'id': 2, 'name': I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:reporting_manager]), 'active': true, 'internal': true, 'visible_initiator_fields': [], 'email_type': 901},
        {'id': 3, 'name': I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:employee]), 'active': true, 'internal': false, "visible_initiator_fields": [], "email_type": 902}
      ]
    end

    def load_employee_offboarding_form
      @ofb_form ||= @account.employee_offboarding_form
    end

    def sync_eof_data
      account.employee_offboarding_form.sync_to_db(actor_id: 2)
      account.employee_offboarding_form.update_columns(form_data: account.employee_offboarding_form.form_data)
    end

    def v2_fields_attachment
      actor_fields = form_default_fields_v2_with_attachment
      field_params = [
        {label: 'HR Form', name: "actor_#{INITIATOR}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:initiator]},
        {label: 'Reporting Manager Form', name: "actor_#{ACTORS_BY_TOKEN[:reporting_manager]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:reporting_manager]},
        {label: 'Employee Form', name: "actor_#{ACTORS_BY_TOKEN[:employee]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:employee]},
      ]
      field_params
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
        update_lookup_field_value(field, field_name_source_mapping) if lookup_field?(field)
      end
    end

    def eofb_api_lookup_meta
      lookup_mapping = get_api_source_values(@datasource_value_hash, true)
      lookup_mapping.merge!(bo_lookup_values(@bo_value_hash)) if @bo_value_hash.present?
      lookup_mapping
    end

    def account
      @current_account ||= Account.current
    end

    def lookup_field?(field)
      field[:type].eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint]) || field[:type] == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
    end

    def update_lookup_field_value(field, field_name_source_mapping)
      value = field_name_source_mapping.dig(field[:name])
      if value.is_a?(Array)
        value = value&.map { |choice| choice[:value] }
        field[:value] =  value&.join(', ')
      else
        field[:value] = value&.dig(:value)
      end
    end

    def fetch_lookup_field_value(field)
      return (field[:value]&.join(', ').blank? ? '' : field[:value]&.map(&:to_i)) if field[:value].is_a?(Array)
      (field[:value].is_a?(String) && field[:value].include?(',')) ? field[:value].split(',')&.map(&:to_i) : field[:value].to_i
    end
  end
end
