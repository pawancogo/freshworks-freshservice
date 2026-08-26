# frozen_string_literal: true

module EmployeeOnboardingHelper
  include SupportOnboardingControllerMethods
  include FormService::EmpOnboardingConstants
  include LookupFields::Constants

  TRANSLATED_ACTORS_BY_TOKEN = ACTORS.map { |i| [i[0], i[1]] }.to_h
  FORMSERV_ACCEPTED_FILE_TYPES_DEFAULT = "pdf,txt,jpeg,png"
  FORMSERV_MAXIMUM_NUMBER_OF_FILES_DEFAULT = "5"

  # v2 methods
  def build_form
    onboarding_form = @account.build_employee_onboarding_form(name: "Employee Onboarding Form".freeze, fields: [])
    onboarding_form.save
  end

  def build_mail
    remove_mail
    stake_holder_2_mail = account.email_notifications.build(notification_type: Itil::EmailNotificationConstants::NEO_MAIL_NOTIFICATION_ACTOR_X, requester_template: "Hi {{reporting_manager}},<br><br>This is to inform you that <b>{{employee_name}}</b> will be joining the <b>{{department_name}}</b> team on the <b>{{date_of_joining}}</b>. Please select the items required for the employee from the below URL.</p><br>{{stakeholder_form_url}}", requester_subject_template: "Employee Onboarding for {{employee_name}}", options: { 'reminder': 1 }, workspace_id: Workspace.primary_workspace_display_id, requester_notification: true, agent_notification: false, version: 2)
    stake_holder_2_mail.save!
    stake_holder_3_mail = account.email_notifications.build(notification_type: Itil::EmailNotificationConstants::NEO_MAIL_NOTIFICATION_ACTOR_Y, requester_template: "Hello {{employee_name}},<br> We're delighted to have you onboard. We care about giving our employees everything they need to hit the ground running. To ensure you get started with things, we would like you to fill the form from the below URL. <br> {{stakeholder_form_url}}", requester_subject_template: "Welcome aboard {{employee_name}}!", options: { 'reminder': 1 }, workspace_id: Workspace.primary_workspace_display_id, requester_notification: true, agent_notification: false, version: 2)
    stake_holder_3_mail.save!
  end

  def remove_mail
    @account.email_notifications.where(notification_type: [Itil::EmailNotificationConstants::NEO_MAIL_NOTIFICATION_ACTOR_X, Itil::EmailNotificationConstants::NEO_MAIL_NOTIFICATION_ACTOR_Y]).destroy_all
  end

  def create_actors(actors = actor_json)
    load_employee_onboarding_form.form_data[:actors] = actors
    load_employee_onboarding_form.save(validate: false)
  end

  def remove_actors
    load_employee_onboarding_form.reload.form_data.delete(:actors)
    load_employee_onboarding_form.save(validate: false)
  end

  def delete_all_actors_with_forms
    remove_actors
    load_employee_onboarding_form.reload.bulk_update_fields({fields:[]}, true)
  end

  def create_100_actors
    actors = []
    bool = [true, false]
    100.times.each  do |id|
      actors << {"id": id, "name": Faker::Lorem.characters(number: 120), "active": bool[rand(bool.size)] , "internal": bool[rand(bool.size)], }
    end
    create_actors(actors)
  end

  def form_default_fields_v2
    {
      initiator: [
          {label: 'Employee Name', column_name: "employee_name", name: "employee_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: "custom_text", field_class: "actor_1", default: false, required: false},
          {label: 'Employee Email Address', column_name: "actor_3", name: "actor_3", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: "custom_email", field_class: "actor_1", default: true, required: true},
          {label: 'Department', column_name: "department_name", name: "department_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: "custom_lookup_bigint", field_class: "actor_1", default: false, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments].to_s, bot_question: "", link: "/lookup_choices", conditions: "[]"}},
          {label: 'Reporting Manager', column_name: "actor_2", name: "actor_2", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: "custom_lookup_bigint", field_class: "actor_1", default: true, required: true, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s, bot_question: "", link:"/lookup_choices", conditions: "[]"}},
          {label: 'Date of joining', column_name: "doj", name: "doj", field_type: "custom_date_time", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time], field_class: "actor_1", default: false, required: false},
          {label: 'Reporting Managers', column_name: "msf_rm", name: "msf_reporting_managers", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup],
           field_type: "custom_lookup_bigint", field_class: "actor_1", default: true, required: true, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s, bot_question: "", link:"/lookup_choices", conditions: "[]"}},
          {label: 'Multiselect field test', column_name: "msf_multifield_test", name: "msf_multiselect_field_test", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown], field_type: 'custom_multi_select_dropdown', field_class: "actor_1", default: true, required: true, choices: field_choices(3)}
         ],
      reporting_manager: [
          {label: 'Select Block', column_name: "block", name: "cf_block", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false},
          {label: 'Select Wing', column_name: "wing", name: "cf_wing", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false},
          {label: 'Select Workstation', column_name: "cf_workstation_no", name: "workstation_no", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false}
        ],
      employee: []
    }
  end

  def form_default_fields_v2_with_amp_value_choices
    {
      initiator: [
          {label: 'Employee Name', column_name: 'employee_name', name: 'employee_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: 'custom_text', field_class: 'actor_1', default: false, required: false},
          {label: 'Employee Email Address', column_name: 'actor_3', name: 'actor_3', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: 'custom_email', field_class: 'actor_1', default: true, required: true},
          {label: 'Department', column_name: 'department_name', name: 'department_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: false, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments].to_s, bot_question: '', link: '/lookup_choices', conditions: '[]'}},
          {label: 'Reporting Manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s, bot_question: '', link:'/lookup_choices', conditions: '[]'}},
          {label: 'Date of joining', column_name: 'doj', name: 'doj', field_type: 'custom_date_time', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time], field_class: 'actor_1', default: false, required: false},
          {label: 'Reporting Managers', column_name: 'msf_rm', name: 'msf_reporting_managers', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup],
           field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s, bot_question: '', link:'/lookup_choices', conditions: '[]'}},
          {label: 'Multiselect field test', column_name: 'msf_multifield_test', name: 'msf_multiselect_field_test', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown], field_type: 'custom_multi_select_dropdown', field_class: 'actor_1', default: true, required: true, choices: field_choices_with_amp_value(3)},
          {label: 'dropdown field test', column_name: 'dropdown_field_test', name: 'cf_dropdown_field_test', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_1', default: false, required: false, choices: field_choices_with_amp_value(3)},
         ],
      reporting_manager: [
          {label: 'Select Block', column_name: 'block', name: 'cf_block', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Wing', column_name: 'wing', name: 'cf_wing', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Workstation', column_name: 'cf_workstation_no', name: 'workstation_no', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false}
        ],
      employee: []
    }
  end

  def field_choices_with_amp_value(value)
    value.times.collect do |indx|
      {
        value: Faker::Lorem.sentence + '&',
        position: indx + 1
      }
    end
  end

  def form_default_fields_v2_with_bo
    {
      initiator: [
          {label: 'Employee Name', column_name: "employee_name", name: "employee_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_type: "custom_text", field_class: "actor_1", default: false, required: false},
          {label: 'Employee Email Address', column_name: "actor_3", name: "actor_3", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: "custom_email", field_class: "actor_1", default: true, required: true},
          {label: 'Department', column_name: "department_name", name: "department_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: "custom_lookup_bigint", field_class: "actor_1", default: false, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: "", link: "/lookup_choices", conditions: "[]"}},
          {label: 'Reporting Manager', column_name: "actor_2", name: "actor_2", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: "custom_lookup_bigint", field_class: "actor_1", default: true, required: true, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: "", link:"/lookup_choices", conditions: "[]"}},
          {label: 'Date of joining', column_name: "doj", name: "doj", field_type: "custom_date_time", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time], field_class: "actor_1", default: false, required: false},
          {label: 'Bo lookup field', column_name: "bo_lookup_field", name: "bo_lookup_field", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
            field_type: "custom_lookup_bigint", field_class: "actor_1", default: true, required: true, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: 'bo_1', bot_question: "", link:"/lookup_choices", conditions: "{\"agent\":[],\"requesters\":[]}"}},
          {label: 'Multiselect field test', column_name: "msf_multifield_test", name: "msf_multiselect_field_test", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown], field_type: 'custom_multi_select_dropdown', field_class: "actor_1", default: true, required: true, choices: field_choices(3)}
         ],
      reporting_manager: [
          {label: 'Select Block', column_name: "block", name: "cf_block", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false},
          {label: 'Select Wing', column_name: "wing", name: "cf_wing", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false},
          {label: 'Select Workstation', column_name: "cf_workstation_no", name: "workstation_no", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false}
        ],
      employee: []
    }
  end

  def dynamic_section_with_all_fields(options = {})
    dynamic_dd = get_field({type: :custom_dropdown, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
    dynamic_dd[:field_options][:isSection] = true
    dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
    section_field_types = options[:section_types] || Catalog::ItemHelper::FIELD_TYPES - [:custom_big_number, :nested_field]
    dynamic_dd[:choices].each do |ch|
      field_ids = []
      section_field_types.each do |field_type|
        f = get_field({ type: field_type, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal], date_only: field_type == :custom_date_time})
        next unless f
        dynamic_dd[:fields] << f
        field_ids << f[:id]
      end
      f = create_valid_lookup_field_with_conditions(department_condition: '5')
      dynamic_dd[:fields] << f
      field_ids << f[:id]
      ch[:dependent_ids] = { field: field_ids }
      dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
    end
    dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
    dynamic_dd
  end

  def deserialize_lookup_condition(fields)
    fields.each do |field|
      deserialize_lookup_condition(field.fields) if field.field_options['isSection'] == 'true'
      if Catalog::ItemFormField.lookup_field_check(field.type)
        conditions = field.field_options['conditions']
        next unless conditions
        field.field_options['conditions'] = JSON.parse(conditions)
      end
    end
  end

  def build_attachment_field_data_eob(options = {})
    {
      label: options.fetch(:label, Faker::Lorem.sentence(word_count: 2)),
      custom: options.fetch(:custom, true),
      placeholder: options.fetch(:placeholder, Faker::Lorem.sentence(word_count: 2)),
      required: options.fetch(:required, true),
      field_options: {
        visible_in_portal: options.fetch(:visible_in_portal, true),
        formserv_accepted_file_types: options[:file_types] || FORMSERV_ACCEPTED_FILE_TYPES_DEFAULT,
        formserv_maximum_number_of_files: options[:max_files] || FORMSERV_MAXIMUM_NUMBER_OF_FILES_DEFAULT,
        bot_question: ""
      },
      visible: true,
      type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
      fields: options[:fields] || [],
      position: options[:position],
      hint: Faker::Lorem.sentence(word_count: 2)
    }
  end

  def form_default_fields_v2_with_dynamic_sections(all_fields = false)
    {
      initiator: [
        {label: 'Employee Name', column_name: "employee_name", name: "employee_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: "custom_text", field_class: "actor_1", default: false, required: false},
        {label: 'Employee Email Address', column_name: "actor_3", name: "actor_3", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: "custom_email", field_class: "actor_1", default: true, required: true},
        {label: 'Department', column_name: "department_name", name: "department_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: "custom_lookup_bigint", field_class: "actor_1", default: false, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: "", link: "/lookup_choices", conditions: "[]"}},
        {label: 'Reporting Manager', column_name: "actor_2", name: "actor_2", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: "custom_lookup_bigint", field_class: "actor_1", default: true, required: true, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: "", link:"/lookup_choices", conditions: "[]"}},
         ] << (all_fields ? dynamic_section_with_all_fields : build_dynamic_section_data),
      reporting_manager: [
          {label: 'Select Block', column_name: "block", name: "cf_block", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false},
          {label: 'Select Wing', column_name: "wing", name: "cf_wing", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false},
          {label: 'Select Workstation', column_name: "cf_workstation_no", name: "workstation_no", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false}
        ],
      employee: []
    }
  end

  def form_default_fields_v2_with_lookup_dynamic_sections(section_type = :locations)
    {
      initiator: [
        {label: 'Employee Name', column_name: "employee_name", name: "employee_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: "custom_text", field_class: "actor_1", default: false, required: false},
        {label: 'Employee Email Address', column_name: "actor_3", name: "actor_3", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: "custom_email", field_class: "actor_1", default: true, required: true},
        {label: 'Department', column_name: "department_name", name: "department_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: "custom_lookup_bigint", field_class: "actor_1", default: false, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: "", link: "/lookup_choices", conditions: "[]"}},
        {label: 'Reporting Manager', column_name: "actor_2", name: "actor_2", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: "custom_lookup_bigint", field_class: "actor_1", default: true, required: true, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: "", link:"/lookup_choices", conditions: "[]"}},
        build_lookup_dynamic_section_data
      ],
      reporting_manager: [
        {label: 'Select Block', column_name: "block", name: "cf_block", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false},
        {label: 'Select Wing', column_name: "wing", name: "cf_wing", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false},
        {label: 'Select Workstation', column_name: "cf_workstation_no", name: "workstation_no", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false}
      ],
      employee: []
    }
  end

  def form_default_fields_v2_with_attachment
    {
      initiator: [
        {label: 'Employee Name', column_name: "employee_name", name: "employee_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: "custom_text", field_class: "actor_1", default: false, required: false},
        {label: 'Employee Email Address', column_name: "actor_3", name: "actor_3", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: "custom_email", field_class: "actor_1", default: true, required: true},
        {label: 'Department', column_name: "department_name", name: "department_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: "custom_lookup_bigint", field_class: "actor_1", default: false, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: "", link: "/lookup_choices", conditions: "[]"}},
        {label: 'Reporting Manager', column_name: "actor_2", name: "actor_2", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: "custom_lookup_bigint", field_class: "actor_1", default: true, required: true, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: "", link:"/lookup_choices", conditions: "[]"}},
        build_attachment_field_data_eob
      ],
      reporting_manager: [
          {label: 'Select Block', column_name: "block", name: "cf_block", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false},
          {label: 'Select Wing', column_name: "wing", name: "cf_wing", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false},
          {label: 'Select Workstation', column_name: "cf_workstation_no", name: "workstation_no", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: false, required: false}
        ],
      employee: []
    }
  end

  def build_onboarding_form_v2
    onboarding_form = @account.build_employee_onboarding_form(name: "Employee Onboarding Form".freeze, fields: v2_fields)
    onboarding_form.save
  end

  def create_v2_fields_and_actors(fields = v2_fields)
    load_employee_onboarding_form.reload.bulk_update_fields({fields: fields})
    sync_eob_data
    create_actors
  end

  def create_v2_fields_and_actors_with_amp_value_choices(fields = v2_fields_amp_value_choice)
    load_employee_onboarding_form.reload.bulk_update_fields({fields: fields})
    sync_eob_data
    create_actors
  end

  def create_v2_fields_and_actors_with_bo_lookup
    load_employee_onboarding_form.reload.bulk_update_fields({fields: v2_fields_bo})
    sync_eob_data
    create_actors
  end

  def create_v2_fields_and_actors_with_attachment
    load_employee_onboarding_form.reload.bulk_update_fields({fields: v2_fields_attachment})
    sync_eob_data
    create_actors
  end

  def sync_eob_data
    account.employee_onboarding_form.sync_to_db
    account.employee_onboarding_form.sync_to_db(actor_id: 2)
    account.employee_onboarding_form.save(validate: false)
  end

  def v2_fields(form_fields = form_default_fields_v2)
    actor_fields = form_fields
    field_params = [
      {label: 'HR Form', name: "actor_#{INITIATOR}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:initiator]},
      {label: 'Reporting Manager Form', name: "actor_#{ACTORS_BY_TOKEN[:reporting_manager]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:reporting_manager]},
      {label: 'Employee Form', name: "actor_#{ACTORS_BY_TOKEN[:employee]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:employee]},
    ]
  end

  def v2_fields_amp_value_choice(form_fields = form_default_fields_v2_with_amp_value_choices)
    actor_fields = form_fields
    field_params = [
      {label: 'HR Form', name: "actor_#{INITIATOR}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:initiator]},
      {label: 'Reporting Manager Form', name: "actor_#{ACTORS_BY_TOKEN[:reporting_manager]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:reporting_manager]},
      {label: 'Employee Form', name: "actor_#{ACTORS_BY_TOKEN[:employee]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:employee]},
    ]
    field_params
  end

  def v2_fields_bo
    actor_fields = form_default_fields_v2_with_bo
    field_params = [
      {label: 'HR Form', name: "actor_#{INITIATOR}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:initiator]},
      {label: 'Reporting Manager Form', name: "actor_#{ACTORS_BY_TOKEN[:reporting_manager]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:reporting_manager]},
      {label: 'Employee Form', name: "actor_#{ACTORS_BY_TOKEN[:employee]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:employee]},
    ]
    field_params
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

  def create_v1_fields_and_actors
    load_employee_onboarding_form.reload.bulk_update_fields({fields: v1_fields})
    load_employee_onboarding_form.sync_to_db
    load_employee_onboarding_form.sync_to_db(actor_id: 2)
    create_actors
  end

	def form_default_fields
    {
    initiator: [
          {label: 'Employee Name', column_name: "employee_name", name: "employee_name", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: "custom_text", field_class: "actor_1", default: false, required: false},
          {label: 'Employee Email Address', column_name: "employee_email_address", name: "employee_email_address", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: "custom_email", field_class: "actor_1", default: false, required: false},
          {label: 'Department', column_name: "department_name", name: "department_name", field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: "", link: "/lookup_choices", conditions: "[]"}, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
                 field_type: "custom_lookup_bigint", field_class: "actor_1", default: true, required: true},
          {label: 'Reporting Manager', column_name: "reporting_manager", name: "reporting_manager", field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: "", link: "/lookup_choices", conditions: "[]"}, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
                field_type: "custom_lookup_bigint", field_class: "actor_1", default: true, required: true},
          {label: 'Date of joining', column_name: "doj", name: "doj", field_type: "custom_date_time", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time], field_class: "actor_1", default: false, required: false}
         ],
      reporting_manager: [
          {label: 'Select Block', column_name: "block", name: "cf_block", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: true, required: false},
          {label: 'Select Wing', column_name: "wing", name: "cf_wing", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: true, required: false},
          {label: 'Select Workstation', column_name: "cf_workstation_no", name: "workstation_no", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: "custom_dropdown", field_class: "actor_2", default: true, required: false}
        ],
      employee: []
    }
  end

  def create_kit_fields(hr_form)
     [{
                   label: 'Job Title',
                   column_name: "job_title",
                   name: "cf_job_title",
                   placeholder: "",
                   type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
                   default: false,
                   required: false,
                   field_options: {visible_in_portal: "true"},
                   field_class: "hr_form",
                   fields: [],
                   choices: [
                    { "value": "Developer", "position": 1, "dependent_ids": {}},
                    { "value": "Senior Manager", "position":2, "dependent_ids": {}},
                    { "value": "Director", "position": 3, "dependent_ids": {}},
                    { "value": "Marketing Head", "position":4, "dependent_ids": {}}
                    ],
                   action: "create",
                   parent_id: hr_form.id
                 },
                 {
                   label: 'Dept',
                   column_name: "dept",
                   name: "cf_dept",
                   placeholder: "",
                   type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
                   default: false,
                   required: false,
                   field_options: {visible_in_portal: "true"},
                   field_class: "hr_form",
                   fields: [],
                   choices: [
                    { "value" => "Dev", "position":1, "dependent_ids": {}},
                    { "value": "QA", "position":2, "dependent_ids": {}},
                    { "value": "Workplace", "position": 3, "dependent_ids": {}},
                    ],
                   action: "create",
                   parent_id: hr_form.id
                 },
                 {
                   label: 'Location',
                   column_name: "location",
                   name: "cf_location",
                   placeholder: "",
                   type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
                   default: false,
                   required: false,
                   field_options: {visible_in_portal: "true"},
                   field_class: "hr_form",
                   fields: [],
                   choices: [
                    { "value": "Bangalore", "position": 1, "dependent_ids": {}},
                    { "value": "Chennai", "position": 2, "dependent_ids": {}},
                    ],
                   action: "create",
                   parent_id: hr_form.id
                 }
      ]
    end

    def create_req_data(fields)
      req_data = {}
      fields.each do |field|
        req_data[field.name] = get_field_value(field)[:value]
        if field.has_section?
          field.section_for(req_data[field.name]).each do |section_field|
            req_data[section_field.name] = get_field_value(section_field)[:value]
          end
        end
      end
     req_data
    end

    def get_lookup_value(data_source)
      return '1' if data_source.eql?(0)
      association = ACCOUNT_ASSOCIATIONS[DATA_SOURCES_TOKEN_BY_KEY[data_source]]
      alternate_attribute = LOOKUP_SOURCE_ATTRIBUTE_MAPPING[DATA_SOURCES_TOKEN_BY_KEY[data_source]]
      return alternate_lookup_value(association, alternate_attribute) if @eob_api and alternate_attribute.present?
      data_source.eql?(3) ? @account.send(association).where('helpdesk_agent = 1').sample.id.to_s : @account.send(association).sample.id.to_s
    end

    def alternate_lookup_value(association, alternate_attribute)
      @account.send(association).sample.try { send(alternate_attribute) }
    end

    def add_sample_department
      @account.departments.create({name: "Sample", description: "Sample"})
    end

    def create_onboarding_lookup_field(options: {})
       load_actor_form(id: options[:actor_id])
       options.merge!({field_class: load_actor_form.name, parent_form_id: load_actor_form.id})
       new_field_data = build_lookup_field_data_eob(options)
       formserv_create_field(existing_field_names, new_field_data)
    end

    def create_multilookup_field(options = {})
      load_actor_form(id: options[:actor_id])
      options.merge!({field_class: load_actor_form.name, parent_form_id: load_actor_form.id})
      options[:type] = :custom_multi_lookup
      new_field_data = build_lookup_field_data_eob(options)
      formserv_create_field(existing_field_names, new_field_data)
    end

     def create_actor_form_with_requester_lookup_fields(actor_form, options = {})
      new_field_data = build_lookup_field_eob(:requesters, options.merge({field_class: actor_form.name, parent_form_id: actor_form.id}))
      formserv_create_field(existing_field_names, new_field_data)
    end

    def create_actor_form_with_agent_lookup_fields(actor_form, options = {})
      new_field_data = build_lookup_field_eob(:agents, options.merge({field_class: actor_form.name, parent_form_id: actor_form.id}))
      formserv_create_field(existing_field_names, new_field_data)
    end

    def create_actor_form_with_assets_lookup_fields(actor_form, options = {})
      new_field_data = build_lookup_field_eob(:assets, options.merge({field_class: actor_form.name, parent_form_id: actor_form.id}))
      formserv_create_field(existing_field_names, new_field_data)
    end

    def create_actor_form_with_all_users_lookup_fields(actor_form, options = {})
      new_field_data = build_lookup_field_eob(:all_users, options.merge({field_class: actor_form.name, parent_form_id: actor_form.id}))
      formserv_create_field(existing_field_names, new_field_data)
    end

    def create_actor_form_with_departments_lookup_fields(actor_form, options = {})
      new_field_data = build_lookup_field_eob(:departments, options.merge({field_class: actor_form.name, parent_form_id: actor_form.id}))
      formserv_create_field(existing_field_names, new_field_data)
    end

    def formserv_create_field(existing_field_names, new_field_data)
      new_field_data.each do |field|
        next if existing_field_names.include?(field[:name])
        load_employee_onboarding_form.create_field field
      end
    end

    def load_employee_onboarding_form
      @onb_form ||= @account.employee_onboarding_form
    end

    def load_actor_form(id: INITIATOR)
        @actor_form ||= load_actor_form_without_memoize(id: id)
    end

    def load_actor_form_without_memoize(id: INITIATOR)
       load_employee_onboarding_form.find_field_by(:name, "actor_#{id}")
    end

    def existing_field_names
      load_actor_form.fields.collect { |f| f.name }
    end

    def lookup_field_check_in_form?(actor_id: INITIATOR)
      load_actor_form(id: actor_id).fields.detect { |f| f.lookup_field? }
    end

    def build_content_field(options = {})
      field = get_field_template_eob({type: :custom_static_rich_text})
      field[:label] = options[:label] || CGI.escapeHTML("<div> hello world. </div>")
      field[:field_options] = field[:field_options].merge({content_name: Faker::Lorem.words(number: 3).join(' ')})
      field
    end

    def build_lookup_field_data_eob(options = {})
      lookup_fields = []
      options[:type] = options[:type] || :custom_lookup_bigint
      DATA_SOURCES.each do |datasource|
        # datasource example: [id, datasource, filters_supported, datasource_class, account_association]
        next if datasource[0].in?(ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES)
        lookup_field = get_field_eob(options)
        lookup_field[:field_options]['data_source'] = datasource[0].to_s
        lookup_field[:field_options]['link'] = '/lookup_choices'
        lookup_field_conditions = []
        if datasource[2].present? && options[:with_conditions]
          datasource[2].each do |filter|
            # filters_supported example: [:department_id, :location_id, :ci_type_id]
            value = options[filter] || @account.send(FILTER_TABLES[filter]).sample.id
            lookup_field_conditions << { name: filter, operator: 'is', value: value }
          end
        end
        lookup_field[:field_options]['conditions'] = lookup_field_conditions.to_json
        lookup_fields << lookup_field
      end
      lookup_fields
    end

    def build_lookup_field_eob(datasource, options = {})
      actor_fields = []
      options[:type] = :custom_lookup_bigint
      lookup_field = get_field_eob(options)
      datasource_filter = DATA_SOURCE_FILTERS[datasource]
      lookup_field[:field_options]['data_source'] = DATA_SOURCES_BY_TOKEN[datasource].to_s
      lookup_field[:field_options]['link'] = '/lookup'
      lookup_field_conditions = []
      if options[:filters].any?
        datasource_filter.each do |filter|
          # filters_supported example: [:department_id, :location_id, :ci_type_id]
          next unless options[:filters][filter]
          value = options[:filters][filter]
          lookup_field_conditions << { name: filter, operator: 'is', value: value }
        end
      end
      lookup_field[:field_options]['conditions'] = lookup_field_conditions.to_json
      actor_fields << lookup_field
      actor_fields
    end

   def get_field_template_eob(options)
     hsh = {
      label: options.fetch(:label, Faker::Lorem.sentence(word_count: 2)),
      name: options.fetch(:name, nil),
      custom: options[:custom] || true,
      placeholder: Faker::Lorem.sentence(word_count: 2),
      required: options.fetch(:required, false),
      visible: true,
      choices: options[:choices] || [],
      action: options[:action] || "create",
      type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[options[:type] || :custom_text],
      fields: options[:fields] || [],
      position: options[:position]
      }
    hsh[:field_class] = options[:field_class] if options[:field_class]
    hsh[:parent_id] = options[:parent_form_id] if options[:parent_form_id]
    hsh[:field_options] = {"visible_in_portal" => options[:visible_in_portal] || "true"}
    hsh[:field_options]["date_only"] = options[:date_only] if options[:date_only]
    hsh[:field_options][:dependent] = "true" if options[:dependent_dropdown]
    hsh
  end

def get_field_eob(options = {})
  case options[:type]
  when :nested_field
    # options[:dependent_dropdown] = true
    # options[:type] = :custom_dropdown
    # get_field_template(options)
    nested_field_three_level_eob
  when :custom_dropdown, :custom_multi_select_dropdown
    options[:choices] = options[:choices] || field_choices(3)
    get_field_template_eob(options)
  when :custom_date_only
  else
    get_field_template_eob(options)
  end

end

  def nested_field_three_level_eob
    {"label" => Faker::Lorem.sentence(word_count: 2),
   "custom" => true,
  "parent_id" => load_actor_form.id,
  "field_class" => load_actor_form.name,
   "placeholder" => "",
   "required" => false,
   "field_options" => {"visible_in_portal" => "true", "dependent" => "true"},
   "visible" => true,
   "required_for_closure" => false,
   "id" => nil,
   "choices" =>
    [{"value" => "category 1", "id" => "category 1_0", "position" => 1, "level" => 0, "dependent_ids" => {"choice" => ["subcategory 1_1", "subcategory 2_4", "subcategory 3_7"]}},
     {"value" => "category 2", "id" => "category 2_8", "position" => 9, "level" => 0, "dependent_ids" => {"choice" => ["subcategory 1_9"]}}],
   "action" => "create",
   "type" => 1003,
   "fields" =>
    [{"label" => "City",
      "custom" => true,
      "placeholder" => "",
      "required" => false,
      "field_options" => {"visible_in_portal" => "true", "dependent" => "true"},
      "visible" => true,
      "required_for_closure" => false,
      "id" => nil,
      "choices" =>
       [{"value" => "subcategory 1", "id" => "subcategory 1_1", "position" => 2, "level" => 1, "dependent_ids" => {"choice" => ["item 1_2", "item 2_3"]}},
        {"value" => "subcategory 2", "id" => "subcategory 2_4", "position" => 5, "level" => 1, "dependent_ids" => {"choice" => ["item 1_5", "item 2_6"]}},
        {"value" => "subcategory 3", "id" => "subcategory 3_7", "position" => 8, "level" => 1, "dependent_ids" => {"choice" => []}},
        {"value" => "subcategory 1", "id" => "subcategory 1_9", "position" => 10, "level" => 1, "dependent_ids" => {"choice" => ["item 1_10", "item 2_11"]}}],
      "levels" => [],
      "action" => "create",
      "type" => 1003,
      "fields" =>
       [{"label" => "Town",
         "custom" => true,
         "placeholder" => "",
         "required" => false,
         "field_options" => {"visible_in_portal" => "true", "dependent" => "true"},
         "visible" => true,
         "required_for_closure" => false,
         "id" => nil,
         "choices" =>
          [{"value" => "item 1", "id" => "item 1_2", "position" => 3, "level" => 2, "dependent_ids" => {"choice" => []}},
           {"value" => "item 2", "id" => "item 2_3", "position" => 4, "level" => 2, "dependent_ids" => {"choice" => []}},
           {"value" => "item 1", "id" => "item 1_5", "position" => 6, "level" => 2, "dependent_ids" => {"choice" => []}},
           {"value" => "item 2", "id" => "item 2_6", "position" => 7, "level" => 2, "dependent_ids" => {"choice" => []}},
           {"value" => "item 1", "id" => "item 1_10", "position" => 11, "level" => 2, "dependent_ids" => {"choice" => []}},
           {"value" => "item 2", "id" => "item 2_11", "position" => 12, "level" => 2, "dependent_ids" => {"choice" => []}}],
         "levels" => [],
         "action" => "create",
         "type" => 1003,
         "fields" => []}]}]
     }
end

  def kits_index_json(kits)
    kits_index_hash = {"onboarding_kits": []}
      kits.each do |kit|
      kits_index_hash[:onboarding_kits].push({"id": kit.id, "name": kit.name, "created_at": %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}, "updated_at": %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}, "actor_id": kit.actor_id})
      end
    kits_index_hash
  end

  def kits_json(kit)
   {
        "onboarding_kit": {
        "id": kit.id,
        "created_at": created_updated_at_regex,
        "updated_at": created_updated_at_regex,
        "name": kit.name,
        "actor_id": kit.actor_id,
        "conditions": kit.conditions,
        "items": kit.items.as_json }
    }
  end

  def request_create_json(request, lookup_meta = false)
    {
        "id": request.display_id,
        "created_at": created_updated_at_regex,
        "updated_at": created_updated_at_regex,
        "status": request.status,
        "subject": request.request_title,
        "requester_id": request.requester_id
    }.merge(request.decorated_initator_data(lookup_meta))
  end

  def created_updated_at_regex
    %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\d((Z|z)|[+]\d\d:\d\d)$}
  end

  def summary_json(request, lookup_meta = false)
    request_create_json(request, lookup_meta).merge({"actors": request.actors_response_info, "ticket_id": request.onb_tkt_display_id})
  end

  def actor_json
     [ {"id": 1, "name": I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:initiator]), "active": true, "internal": true},
       {"id": 2, "name": I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:reporting_manager]), "active": true, "internal": true, "visible_initiator_fields": [], "email_type": 901},
       {"id": 3, "name": I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:employee]), "active": true, "internal": false, "visible_initiator_fields": [], "email_type": 902}
     ]
  end

  def update_form_group(account, grp_ids, isagent = false)
    onb_form = account.employee_onboarding_form
    form_meta = onb_form.form_data
    form_meta[:groups] = isagent ? {"requester" => [], "agent" => grp_ids} : {"requester" => grp_ids, "agent" => []}
    onb_form.include_fields.update_attribute(:form_data, form_meta)
  end

  def update_form_group_v2(options = {})
    form_meta = load_employee_onboarding_form.form_data
    form_meta[:groups] = {"requester" => options[:requester] || [], "agent" => options[:agent] || []}
    load_employee_onboarding_form.reload.update_attribute(:form_data, form_meta)
    @account.clear_onboarding_groups_from_cache
  end

  def update_service_item(item_id, options = {})
    item = Catalog::Item.find(item_id)
    item.agent_group_visibility = options[:agent_group_visibility] if options[:agent_group_visibility]
    item.agent_group_visibilities = options[:agent_group_visibilities] if options[:agent_group_visibilities]
    item.group_visibility = options[:group_visibility] if options[:group_visibility]
    item.requester_group_visibilities = options[:requester_group_visibilities] if options[:requester_group_visibilities]
    item.save!
    item
  end

  def create_onboarding_form
    onboarding_form = @account.build_employee_onboarding_form(name: "Employee Onboarding Form".freeze, fields: v1_fields)
    onboarding_form.save
  end

  def v1_fields
    actor_fields = form_default_fields
    field_params = [
      {label: 'HR Form', name: "actor_#{INITIATOR}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:initiator]},
      {label: 'Reporting Manager Form', name: "actor_#{ACTORS_BY_TOKEN[:reporting_manager]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:reporting_manager]},
      {label: 'Employee Form', name: "actor_#{ACTORS_BY_TOKEN[:employee]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:employee]},
    ]
  end

  def create_onboarding_kit_fields(account)
    onb_form = account.employee_onboarding_form
    create_actor(onb_form)
    hr_form = onb_form.actor_form
    kit_fields = create_kit_fields(hr_form)
    hr_fields = hr_form.fields.collect { |f| f.name }
    kit_fields.each do |field|
      next if hr_fields.include?(field[:name])
      onb_form.create_field field
    end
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

  def create_onboarding_kits(account)
    items = ["Apple MacBook", "New CRM Account", "ID Card", "Email Access"]
    item_info = account.catalog_items.select(:id, :name).where(name: items).each_with_object({}) { |item, result| result[item.name] = item.id;  }

    field_info = {}
    onb_form = account.employee_onboarding_form
    hr_form = onb_form.find_field_by(:name, 'actor_1')
    hr_form.fields.select { |f| field_info[f.name] = f.id if %w[cf_job_title cf_location cf_dept].include?(f.name) }

    sample_kits = [
            { name: "Chennai Dev kit",
              items: [{"id" => item_info["Apple MacBook"], "required" => true},
                      {"id" => item_info["New CRM Account"], "required" => true}
                    ],
              conditions: {
                            "data": [
                                    {"field": field_info["cf_dept"], "operator": "includes", "value": %w(Dev)},
                                    {"field": field_info["cf_location"], "operator": "includes", "value": %w(Chennai)}
                                    ]
                          },
              actor_id: 1
           },
          { name: "Non Bangalore Kits",
              items: [{"id" => item_info["ID Card"], "required" => false},
                      {"id" => item_info["New CRM Account"], "required" => false}
                    ],
              conditions: {
                            "data": [
                                    {"field": field_info["cf_location"], "operator": "does_not_include", "value": %w(Bangalore)}
                                    ]
                          },
              actor_id: 1
           },
           { name: "HR Default Kit",
              items: [{"id" => item_info["ID Card"], "required" => false},
                      {"id" => item_info["Email Access"], "required" => false}
                    ],
              conditions: { "data": [] },
              actor_id: 1
           }
         ]

    sample_kits.each do |kit_details|
      kit = account.onboarding_kits.build
      kit.field_data = kit_details
      kit.item_data = kit_details[:items]
      kit.actor_id = kit_details[:actor_id]
      kit.save!
    end

  end

  def create_kit(options = {})
    kit, condition_hash = account.onboarding_kits.build, {}
    options[:kit_conditions].each_with_object(condition_hash) do |kit_condition, condition_hash|
      field = kit_condition[:field]
      value = kit_condition[:value] || [field.choices_list.sample]
      operator = kit_condition[:includes] || 'includes'
      condition_hash.merge!({field: field.id, value: value, operator: operator})
    end
    kit.actor_id = options[:actor_id] || INITIATOR
    kit.field_data = { name: options[:name] || Faker::Lorem.word, conditions: { data: [condition_hash]} }
    kit.item_data = options[:items] || [{id: create_service_item(create_service_category.id).id, required: false}]
    kit.save
    kit.reload
  end

  def retrieve_json_fields(fields)
    fields.map do |field|
      self_json = field.as_json
      self_json
    end
  end

  def create_actor(onb_form)
    onb_form.form_data[:actors] = actor_json
    onb_form.save(validate: false)
  end

  def actor_hash
    [
     {"id": 1, "name": I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:hr]), "active": true, "internal": true },
     {"id": 2, "name": I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:reporting_manager]),  "active": true, "internal": true},
     {"id": 3, "name": I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:employee]),  "active": true, "internal": false}
    ]
  end
  # Onboarding Request Helper Code

  def construct_form_data(fields, item_ids = [])
     form_field_data = []
     item_data = {}
     fields.map do |field|
       form_field_data << construct_onb_field_data(field)
     end
      items = @account.catalog_items.where(id: item_ids)
      items.each do |item|
        item_fields = item.fs_visible_fields
        item_data[item.id] = []
        item_data['additional_data'] = {item.id.to_s => { 'quantity' => rand(1..10) } } if item.quantity_visibility && @account.support_v2?
        if item_fields.present?
          item_fields.each do |field|
            item_data[item.id] << construct_onb_field_data(field)
          end
        end
      end
     { "field_data" => form_field_data, "item_data" => item_data }
  end

  def construct_onb_field_data(field)
    field_data = field_data_format(field)
    field_data[:datasource] = field.data_source if field.data_source != 0
    field_data[:field_options] = field.field_options if field.field_options
    if field.field_options.key?("date_only")
      field_data[:options] = "date_only".freeze
    elsif field.dependent?
      field_data[:options] = "dependent".freeze
      level_2 = field.fields.first
      if level_2.present?
        field_data[:options_meta] = [field_data_format(level_2)]
        level_3 = level_2.fields.first
        field_data[:options_meta] << field_data_format(level_3) if level_3.present?
      end
    elsif field.field_options[:isSection].present?
      field_data.merge!({options: 'dynamic', options_meta: []})
      section_fields = field.section_for(field_data[:value])
      section_fields.each do |section_field|
        field_data[:options_meta] << construct_onb_field_data(section_field)
      end
    end
    return field_data
  end

  def field_data_format(field)
    {
      id: field.id,
      name: field.name,
      type: field.type,
      label: field.label,
    }.merge(get_field_value(field))
  end

  def get_field_value(field)
    value = nil
    case field.field_type.to_sym
      when :custom_text
        value = Faker::Lorem.sentence
      when :custom_paragraph
        value = Faker::Lorem.paragraph
      when :custom_email
        value = Faker::Internet.email
      when :custom_date_time, :custom_date
        date_val = Time.zone.now
        value = { value_date: date_val.strftime('%F') , value_time: date_val.strftime('%T'), value: date_val.strftime('%F')}
      when :custom_dropdown, :nested_field
        value = field.choices.sample.value
      when :custom_number
        value = rand(100..500)
      when :custom_big_number
        value = rand(100..500)
      when :custom_decimal
        value = rand(100..500) * 9.8
      when :custom_checkbox
        value = [false, true].sample
      when :custom_lookup_bigint
        value = get_lookup_value(field.data_source.to_i)
      when :custom_multi_select_dropdown
        value = [field.choices.sample.value, field.choices.sample.value].uniq
      when :custom_multi_lookup
        value = [get_lookup_value(field.data_source.to_i), get_lookup_value(field.data_source.to_i), get_lookup_value(field.data_source.to_i)].uniq
      when :custom_attachment
        value = [@onb_attachment.id] unless @onb_attachment.nil?
    end
    value.is_a?(Hash) ? value : { value: value }
  end

  def create_onboarding_request(onboarding_data, args = {})
    @onboarding_request = Account.current.employee_onboardings.new
    @onboarding_request.requester_id = current_user.id
    field_data_values, default_field_values = decode_and_symbolize(JSON.parse(onboarding_data))
    @onboarding_request.request_data = default_field_values
    if args[:create_ticket]
      @onboarding_request.status = STATUS[:in_progress]
      @onboarding_request.ticket_id = create_onboarding_ticket.id
    end
    @onboarding_request.actor_data_attributes = field_data_values.merge(actor_id: INITIATOR)
    @onboarding_request.save
    @onboarding_request.reload
  end

  def create_onboarding_requests(args)
    onboarding_requests = []
    args[:count].times do
      onboarding_requests << create_onboarding_request(args[:data], args)
    end
    onboarding_requests
  end

  def create_onboarding_ticket(params = {})
    test_ticket = FactoryBot.build(:ticket, status: Ticket::TicketField::TicketStatus::OPEN,
                                         requester_id:  current_user.id,
                                         subject: Faker::Lorem.words(number: 10).join(' '),
                                         source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding],
                                         cc_email: Helpdesk::Ticket.default_cc_hash,
                                         account_id: @account.id,
                                         ticket_type: TicketConstants::SERVICE_REQUEST,
                                         priority: TicketConstants::PRIORITY_KEYS_BY_NAME['low'],
                                         spam: false,
                                         deleted: false,
                                         workspace_id: Workspace.primary_workspace_display_id)
    test_ticket.build_ticket_body(description: Faker::Lorem.paragraph)
    test_ticket.save_ticket
    test_ticket
  end
  # Onboarding Templates Helper Code

  def create_onboarding_template(options = {}, is_parent = false)
    ob_template_params = onboarding_template_params({name: options[:name]}, is_parent)
    ob_template = FactoryBot.build(:employee_onboarding_templates, ob_template_params[:employee_onboarding_template].merge({account_id: @account.id}))
    ob_template.save
    ob_template
  end

  def onboarding_template_params(options = {}, is_parent = false)
    tmp_name = options[:name] || Faker::Name.name
    group_id = options[:group_id] || group_ids.sample
    f_ids = options[:field_ids] || [form_field_ids.sample.dup, form_field_ids.sample.dup]# string keys(field_ids) are frozen, so using dup
    i_ids = options[:item_ids] || [form_item_ids.sample, form_item_ids.sample]
    workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id

    templ_params = {
        employee_onboarding_template: {
          name: tmp_name,
          template_data: {
            custom_data: {
              subject: tmp_name,
              group_id: group_id,
              items: i_ids,
              workspace_id: workspace_id
              },
            field_data: f_ids,
            status: 2
          },
          parent_template_id: is_parent ? 1 : 0
        }
      }
    templ_params[:employee_onboarding_template][:template_data]['status'] = 2
    templ_params
  end

  def current_user
    @user.make_current
  end

  def current_account
      @account
  end
  def group_ids
    @groups ||= @account.groups.select(:id).map(&:id)
  end

  def ob_parent_template
    @parent_template ||= @account.onboarding_templates.parent_template
  end

  def form_field_data
    @form_data ||= @account.employee_onboarding_form.form_data
  end

  def form_field_ids
    form_field_data[:fields].keys
  end
  def form_item_ids
      current_account.onboarding_kits.each_with_object([]) { |kit, res| kit.item_data.collect { |elem| res << elem['id'] } }
  end

  def get_fresh_item_ids
    ids = form_item_ids - get_used_item_ids
    [ids.sample, ids.sample].uniq.compact
  end

  def get_used_item_ids
    tmp_data_hash = @account.onboarding_templates.select(:template_data).map(&:template_data)
    tmp_data_hash.inject([]) { |arr, tmp_hash| arr << tmp_hash[:custom_data][:items]  }.flatten.uniq
  end
end
