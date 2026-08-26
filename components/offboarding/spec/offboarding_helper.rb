# frozen_string_literal: true

module OffboardingHelper
  include SupportOffboardingControllerMethods
  include FormService::EmpOnboardingConstants
  include LookupFields::Constants
  include Catalog::ItemHelper

  TRANSLATED_ACTORS_BY_TOKEN = ACTORS.map { |i| [i[0], i[1]] }.to_h
  DEFAULT_NESTED_LVL_TEMPLATES_COUNT = 2
  FORMSERV_ACCEPTED_FILE_TYPES_DEFAULT = 'pdf,txt,jpeg,jpg,png'
  FORMSERV_MAXIMUM_NUMBER_OF_FILES_DEFAULT = '5'

  def build_form
    return @account.employee_offboarding_form if @account.employee_offboarding_form.present?

    offboarding_form = @account.build_employee_offboarding_form(name: 'Employee Offboarding Form'.freeze, fields: [])
    offboarding_form.save!
    offboarding_form
  end

  def build_asset_form
    asset_form = @account.offboarding_asset_form || @account.build_offboarding_asset_form(name: 'Offboarding Asset Form'.freeze)
    asset_form.fields = form_fields
    asset_form.save
    sync_eof_data asset_form
    create_actors asset_form
    asset_form
  end

  def build_software_form
    software_form = @account.offboarding_software_form || @account.build_offboarding_software_form(name: 'Offboarding Software Form'.freeze)
    software_form.fields = form_fields
    software_form.save
    sync_eof_data software_form
    create_actors software_form
    software_form
  end

  def update_offboarding_form(form, actors, fields)
    form.form_data[:actors] = actors
    form.form_data[:fields] = fields
    form.fields = fields
    form.save!
  end

  def build_asset_and_offboarding_form
    delete_all_actors_with_forms(Account.current.employee_offboarding_form)
    allow_any_instance_of(Account).to receive(:offboarding_actors_from_cache).with(instance_of(Offboarding::AssetForm)).and_return([{ id: 1, name: 'HR Manager', visible_initiator_fields: []}])
    actors = actor_json
    fields = form_fields
    update_offboarding_form(Account.current.employee_offboarding_form, actors, fields)

    asset_actors = [{ 'id' => 1, 'name' => 'HR Manager', 'active' => true, 'internal' => true, 'software_statuses' => true }]
    update_offboarding_form(Account.current.offboarding_asset_form, asset_actors, fields)
  end

  def template_data
    [{ name: '{{cf_employee_name}} - Employee Offboarding Request', template_data: { custom_data: { deletable: false, subject: '{{cf_employee_name}} - Employee Offboarding Request', group_id: nil }, field_data: {}}, parent_template_id: 1 },
      { name: 'Conduct exit interview', template_data: { custom_data: { deletable: true, subject: 'Conduct exit interview' }, field_data: {} },
        nested_templates: [{ name: 'Retrieve assets - {{Managed by Group}}', template_data: { custom_data: { type: :asset, deletable: false, subject: 'Retrieve assets - {{Managed by Group}}' }, field_data: {} }},
                           { name: 'Retrieve software - {{Software name}}', template_data: { custom_data: { type: :software, deletable: false, subject: 'Retrieve software - {{Software name}}' }, field_data: {} }},
                           { name: 'Revoke softwares', template_data: { custom_data: { type: :other_softwares, deletable: false, subject: 'Revoke softwares' }, field_data: {} } }]
      },
      { name: 'Collect ID Card', template_data: { custom_data: { deletable: true, subject: 'Collect ID Card' }, field_data: {} } },
      { name: 'Deactivate Email ID', template_data: { custom_data: { deletable: true, subject: 'Deactivate Email ID' }, field_data: {} } },
      { name: 'Deactivate Security Access', template_data: { custom_data: { deletable: true, subject: 'Deactivate Security Access' }, field_data: {} } },
      { name: 'Calculate full and final Amount', template_data: { custom_data: { deletable: true, subject: 'Calculate full and final Amount' }, field_data: {} },
        nested_templates: [{ name: 'Provide Relieving letter', template_data: { custom_data: { deletable: true, subject: 'Provide Relieving letter' }, field_data: {} } }]
      }].freeze
  end

  def build_template(temp_data, parent_template_id, options = {})
    template = @account.offboarding_templates.build(name: temp_data[:name])
    template.template_type = Offboarding::Template::PARENT_TEMPLATES[:offboarding]
    template.template_data = temp_data[:template_data]
    assign_data(template, options)
    template.parent_template_id = temp_data[:parent_template_id] || parent_template_id
    template.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    template.save!
    template.reload
  end

  def assign_data(template, options = {})
    template.template_data[:field_data] = options[:field_data] if options[:field_data].present?
    template.template_data['asset_data'] = options[:asset_data] if options[:asset_data].present?
    template.template_data['software_data'] = options[:software_data] if options[:software_data].present?
  end

  def create_templates(options = {})
    template_data.each do |temp_data|
      template = build_template(temp_data, nil, options)
      temp_data[:nested_templates].each { |temp_data| build_template(temp_data, template.id, options) } if temp_data[:nested_templates].present?
    end
  end

  def create_templates_without_spl_tkt_template(options = {})
    template_data.each do |temp_data|
      build_template(temp_data, nil, options)
    end
  end

  def create_v2_fields_and_actors_with_attachment
    load_employee_offboarding_form.reload.bulk_update_fields({fields: v2_fields_attachment})
    sync_eof_data(account.employee_offboarding_form)
    create_actors(account.employee_offboarding_form)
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

  def form_default_fields_v2_with_attachment
    {
      initiator: [
        {label: 'Employee Name', column_name: 'employee_name', name: 'employee_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: 'custom_text', field_class: 'actor_1', default: false, required: false},
        {label: 'Employee Email Address', column_name: 'actor_3', name: 'actor_3', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: 'custom_email', field_class: 'actor_1', default: true, required: true},
        {label: 'Department', column_name: 'department_name', name: 'department_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: false, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: '', link: '/lookup_choices', conditions: '[]'}},
        {label: 'Reporting Manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: '', link:'/lookup_choices', conditions: '[]'}},
        build_attachment_field_data_eof
      ],
      reporting_manager: [
          {label: 'Select Block', column_name: 'block', name: 'cf_block', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Wing', column_name: 'wing', name: 'cf_wing', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Workstation', column_name: 'cf_workstation_no', name: 'workstation_no', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false}
        ],
      employee: []
    }
  end

  def build_attachment_field_data_eof(options = {})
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

  def load_employee_offboarding_form
    @onb_form ||= @account.employee_offboarding_form
  end

  def of_parent_template
    @parent_template ||= @account.offboarding_templates.parent_template
  end

  def build_mail
    remove_mail
    stake_holder_2_mail = account.email_notifications.build(notification_type: Itil::EmailNotificationConstants::OFFBOARDING_MAIL_NOTIFICATION_ACTOR_X, requester_template: '<p>Hi, <br>This is to inform you that an offboarding request form is pending for your action. Please mark the assets used by the employee to be retrieved or transferred to a different employee from the URL below.<br>{{stakeholder_form_url}}<br>Regards,</p>', requester_subject_template: 'Employee Offboarding for {{employee_name}}', options: { 'reminder': 1 }, workspace_id: Workspace.primary_workspace_display_id, requester_notification: true, agent_notification: false, version: 2)
    stake_holder_2_mail.save!
  end

  def remove_mail
    @account.email_notifications.where(notification_type: Itil::EmailNotificationConstants::OFFBOARDING_MAIL_NOTIFICATION_ACTOR_X).destroy_all
  end

  def enable_offboarding_feature_and_flags
    @account.features.offboarding.create
    @account.enable_support_v2
    @account.clear_account_features_cache
    build_form if @account.employee_offboarding_form.blank?
  end

  def disable_offboarding_feature_and_flags
    @account.disable_support_v2
    @account.features.offboarding.destroy
    @account.offboarding_asset_form&.destroy!
    @account.employee_offboarding_form&.destroy!
    @account.offboarding_software_form&.destroy!
    @account.clear_account_features_cache
  end

  def create_actors(form, actors = actor_json)
    form.form_data[:actors] = actors
    form.update_columns(form_data: form.form_data)
  end

  def load_employee_offboarding_form
    @account.reload
    @account.employee_offboarding_form.presence || build_form
  end

  def load_offboarding_software_form
    @account.reload
    @account.offboarding_software_form.presence || build_software_form
  end

  def load_offboarding_asset_form
    @account.reload
    @account.offboarding_asset_form.presence || build_asset_form
    @ofb_form ||= @account.employee_offboarding_form
  end

  def actor_json
    [ {'id': 1, 'name': I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:initiator]), 'active': true, 'internal': true, 'software_statuses': Cmdb::Application::STATUS_CODES.key(:managed)},
      {'id': 2, 'name': I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:reporting_manager]), 'active': true, 'internal': true, 'visible_initiator_fields': [], 'email_type': 1501}
    ]
  end

  def remove_actors(form)
    return if form&.reload.nil?
    form.form_data&.delete(:actors)
    @account.clear_offboarding_actors_from_cache(form)
    form.update_columns(form_data: form.form_data)
  end

  def create_100_actors
    actors = []
    bool = [true, false]
    100.times.each  do |id|
      actors << {'id': id, 'name': Faker::Lorem.characters(number: 120), 'active': bool[rand(bool.size)] , 'internal': bool[rand(bool.size)], }
    end
    create_actors(actors)
  end

  def form_fields(form_fields = form_default_fields_v2)
    actor_fields = form_fields
    [
      {label: 'HR Form', name: "actor_#{INITIATOR}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:initiator]},
      {label: 'Reporting Manager Form', name: "actor_#{ACTORS_BY_TOKEN[:reporting_manager]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:reporting_manager]}
    ]
  end

  def delete_all_actors_with_forms(form = load_employee_offboarding_form)
    remove_actors(form)
    form.reload.bulk_update_fields({fields:[]}) if form
  end

  def form_default_fields_v2
    {
      initiator: [
          {label: 'Employee Name', column_name: 'cf_employee_name', name: 'cf_employee_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: 'custom_text', field_class: 'actor_1', default: false, required: false},
          {label: 'Contact Number', column_name: 'cf_contact_number', name: 'cf_contact_number', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_number] , field_type: 'custom_number', field_class: 'actor_1', default: false, required: false},
          {label: 'Employee Email Address', column_name: 'actor_3', name: Offboarding::Constants::OFFBOARDING_USER_FIELD_NAME, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: 'custom_email', field_class: 'actor_1', default: true, required: true},
          {label: 'Department', column_name: 'department_name', name: 'department_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: false, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: '', link: '/lookup_choices', conditions: '[]'}},
          {label: 'Reporting Manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: '', link:'/lookup_choices', conditions: '[]'}},
          {label: 'Date of joining', column_name: 'doj', name: 'doj', field_type: 'custom_date_time', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time], field_class: 'actor_1', default: false, required: false},
          {label: 'Reporting Managers', column_name: 'msf_rm', name: 'msf_reporting_managers', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup],
           field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: '', link:'/lookup_choices', conditions: '[]'}}           ],
      reporting_manager: [
          {label: 'Select Block', column_name: 'block', name: 'cf_block', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Wing', column_name: 'wing', name: 'cf_wing', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Workstation', column_name: 'cf_workstation_no', name: 'workstation_no', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false}
        ]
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

  def create_v2_fields_and_actors_with_amp_value_choices(fields = v2_fields_amp_value_choice)
    load_employee_offboarding_form.reload.bulk_update_fields({fields: fields})
    sync_eob_data
    create_actors(load_employee_offboarding_form)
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

  def form_default_fields_with_date_field
    {
      initiator: [
        { label: 'Employee Name', column_name: 'cf_employee_name', name: 'cf_employee_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_type: 'custom_text', field_class: 'actor_1', default: false, required: false },
        { label: 'Contact Number', column_name: 'cf_contact_number', name: 'cf_contact_number', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_number], field_type: 'custom_number', field_class: 'actor_1', default: false, required: false },
        { label: 'Employee Email Address', column_name: 'actor_3', name: Offboarding::Constants::OFFBOARDING_USER_FIELD_NAME, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: 'custom_email', field_class: 'actor_1', default: true, required: true },
        { label: 'Department', column_name: 'department_name', name: 'department_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, field_options: { visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: '', link: '/lookup_choices', conditions: '[]' } },
        { label: 'Reporting Manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: { visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: '', link: '/lookup_choices', conditions: '[]' } },
        { label: 'Date of joining', column_name: 'doj', name: 'doj', field_type: 'custom_date_time', field_options: { date_only: true }, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time], field_class: 'actor_1', default: false, required: false },
        { label: 'Reporting Managers', column_name: 'msf_rm', name: 'msf_reporting_managers', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup], field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: { visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: '', link: '/lookup_choices', conditions: '[]' } }
      ],
      reporting_manager: [
        { label: 'Select Block', column_name: 'block', name: 'cf_block', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: true, required: false },
        { label: 'Select Wing', column_name: 'wing', name: 'cf_wing', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false },
        { label: 'Select Workstation', column_name: 'cf_workstation_no', name: 'workstation_no', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false }
      ]
    }
  end

  def form_default_fields_v2_with_bo
    {
      initiator: [
        {label: 'Employee Name', column_name: 'cf_employee_name', name: 'cf_employee_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: 'custom_text', field_class: 'actor_1', default: false, required: false},
        {label: 'Employee Email Address', column_name: 'actor_3', name: Offboarding::Constants::OFFBOARDING_USER_FIELD_NAME, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: 'custom_email', field_class: 'actor_1', default: true, required: true},
        {label: 'Department', column_name: 'department_name', name: 'department_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: false, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: '', link: '/lookup_choices', conditions: '[]'}},
        {label: 'Reporting Manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: '', link:'/lookup_choices', conditions: '[]'}},
          {label: 'Date of joining', column_name: 'doj', name: 'doj', field_type: 'custom_date_time', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time], field_class: 'actor_1', default: false, required: false},
          {label: 'Bo lookup field', column_name: 'bo_lookup_field', name: 'bo_lookup_field', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
            field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: 'bo_1', bot_question: '', link:'/lookup_choices', conditions: '{\"agent\":[],\"requesters\":[]}'}},
         ],
      reporting_manager: [
          {label: 'Select Block', column_name: 'block', name: 'cf_block', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Wing', column_name: 'wing', name: 'cf_wing', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Workstation', column_name: 'cf_workstation_no', name: 'workstation_no', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false}
        ]
    }
  end

  def update_form_group(account, grp_ids, isagent = false)
    ofb_form = account.employee_offboarding_form
    form_meta = ofb_form.form_data
    form_meta[:active_stakeholder_id] = 2
    form_meta[:groups] = isagent ? {'requester' => [], 'agent' => grp_ids} : {'requester' => grp_ids, 'agent' => []}
    ofb_form.include_fields.update(form_data: form_meta)
  end

  def create_v2_fields_and_actors(fields = v2_fields)
    load_employee_offboarding_form.reload.bulk_update_fields({fields: fields})
    sync_eof_data(load_employee_offboarding_form)
    create_actors load_employee_offboarding_form
  end

  def create_v2_fields_and_actors_with_bo_lookup(fields = v2_fields_bo)
    load_employee_offboarding_form.reload.bulk_update_fields({fields: fields})
    sync_eof_data(load_employee_offboarding_form)
    create_actors load_employee_offboarding_form
  end

  def v2_fields(form_fields = form_default_fields_v2)
    actor_fields = form_fields
    [
      {label: 'HR Form', name: "actor_#{INITIATOR}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:initiator]},
      {label: 'Reporting Manager Form', name: "actor_#{ACTORS_BY_TOKEN[:reporting_manager]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:reporting_manager]}
    ]
  end

  def v2_fields_bo(form_fields = form_default_fields_v2_with_bo)
    actor_fields = form_fields
    [
      {label: 'HR Form', name: "actor_#{INITIATOR}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:initiator]},
      {label: 'Reporting Manager Form', name: "actor_#{ACTORS_BY_TOKEN[:reporting_manager]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: actor_fields[:reporting_manager]}
    ]
  end

  def create_offboarding_lookup_field(options: {})
    load_actor_form(id: options[:actor_id])
    options.merge!({field_class: load_actor_form.name, parent_form_id: load_actor_form.id})
    new_field_data = build_lookup_field_data_eof(options)
    formserv_create_field(existing_field_names, new_field_data)
    end

  def create_multilookup_field(options = {})
    load_actor_form(id: options[:actor_id])
    options.merge!({field_class: load_actor_form.name, parent_form_id: load_actor_form.id})
    options[:type] = :custom_multi_lookup
    new_field_data = build_lookup_field_data_eof(options)
    formserv_create_field(existing_field_names, new_field_data)
  end

  def sync_eof_data(form)
    form.send(:sync_to_db)
    form.update_columns(form_data: form.form_data)
  end

  def formserv_create_field(existing_field_names, new_field_data)
    new_field_data.each do |field|
      next if existing_field_names.include?(field[:name])
      load_employee_offboarding_form.create_field field
    end
  end

  def construct_form_data(fields, asset_fields = nil, software_fields = nil, options = {})
    { 'field_data' => get_fields_data(fields, options),
      'asset_data' => get_fields_data(asset_fields),
      'software_data' => get_fields_data(software_fields)
    }
  end

  def build_form_data(fields, asset_fields = nil, software_fields = nil)
    { 'field_data' => get_fields_data(fields),
      'asset_data' => get_asset_sw_fields_data(asset_fields),
      'software_data' => get_asset_sw_fields_data(software_fields)
    }
  end

  def get_fields_data(fields, options = {})
    form_field_data = []
    return form_field_data if fields.blank?
    fields.map do |field|
      form_field_data << construct_ofb_field_data(field, options)
    end
    form_field_data
  end
  
  def construct_ofb_field_data(field, options = {})
    field_data = field_data_format(field, options)
    field_data[:datasource] = field.data_source if field.data_source != 0
    field_data[:field_options] = field.field_options if field.field_options
    if field.field_options.key?('date_only')
      field_data[:options] = 'date_only'.freeze
    elsif field.dependent?
      setup_dependent_field_data_options(field, field_data)
    elsif field.field_options[:isSection].present?
      field_data.merge!({options: 'dynamic', options_meta: []})
      section_fields = field.section_for(field_data[:value])
      section_fields.each do |section_field|
        field_data[:options_meta] << construct_ofb_field_data(section_field)
      end
    end
    return field_data
  end

  def setup_dependent_field_data_options(field, field_data)
    field_data[:options] = 'dependent'.freeze
    level2 = field.fields.first
    return if level2.blank?
    field_data[:options_meta] = [field_data_format(level2)]
    level3 = level2.fields.first
    field_data[:options_meta] << field_data_format(level3) if level3.present?
  end

  def field_data_format(field, options = {})
    {
      id: field.id,
      name: field.name,
      type: field.type,
      label: field.label,
      text: Faker::Lorem.characters(number: 20),
    }.merge(get_field_value(field, options))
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

  def get_field_value(field, options = {})
    field_type_values_hash = build_field_type_values_hash(field, options)
    value = field_type_values_hash[field.field_type.to_sym]
    value.is_a?(Hash) ? value : { value: value }
  end

  # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize
  def build_field_type_values_hash(field, options = {})
    {
        custom_text: Faker::Lorem.sentence,
        custom_paragraph: Faker::Lorem.paragraph,
        custom_email: Account.current.users.last.email,
        custom_date_time: options[:custom_date_time] || build_custom_date_time_value,
        custom_date: build_custom_date_value,
        custom_dropdown: field.choices.sample.value,
        nested_field: field.choices.sample.value,
        custom_number: rand(100..500),
        custom_big_number: rand(100..500),
        custom_decimal: rand(100..500) * 9.8,
        custom_checkbox: [false, true].sample,
        custom_lookup_bigint: get_lookup_value(field.data_source.to_i),
        custom_multi_select_dropdown: build_custom_multi_select_dropdown_value(field),
        custom_multi_lookup: build_custom_multi_lookup_value(field)
    }
  end
  # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize

  def build_custom_date_time_value
    date_val = Time.zone.now
    { value_date: date_val.strftime('%F') , value_time: date_val.strftime('%T'), value: date_val.strftime('%F')}
  end

  def build_custom_date_value
    date_val = Time.zone.now
    { value_date: date_val.strftime('%F') , value_time: date_val.strftime('%T'), value: date_val.strftime('%F')}
  end

  def build_custom_multi_lookup_value(field)
    [get_lookup_value(field.data_source.to_i), get_lookup_value(field.data_source.to_i), get_lookup_value(field.data_source.to_i)].uniq
  end

  def build_custom_multi_select_dropdown_value(field)
    [field.choices.sample.value, field.choices.sample.value].uniq
  end

  def form_default_fields_v2_with_dynamic_sections(all_fields = false)
    {
      initiator: [
        {label: 'Employee Name', column_name: 'cf_employee_name', name: 'cf_employee_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: 'custom_text', field_class: 'actor_1', default: false, required: false},
        {label: 'Employee Email Address', column_name: 'actor_3', name: Offboarding::Constants::OFFBOARDING_USER_FIELD_NAME, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: 'custom_email', field_class: 'actor_1', default: true, required: true},
        {label: 'Department', column_name: 'department_name', name: 'department_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: false, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: '', link: '/lookup_choices', conditions: '[]'}},
        {label: 'Reporting Manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: '', link:'/lookup_choices', conditions: '[]'}},
         ] << (all_fields ? dynamic_section_with_all_fields : build_dynamic_section_data),
      reporting_manager: [
          {label: 'Select Block', column_name: 'block', name: 'cf_block', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Wing', column_name: 'wing', name: 'cf_wing', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Workstation', column_name: 'cf_workstation_no', name: 'workstation_no', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false}
        ]
    }
   end

  def dynamic_section_with_all_fields(options = {})
    dynamic_dd = get_field({type: :custom_dropdown, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
    dynamic_dd[:field_options][:isSection] = true
    dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
    update_dynamic_dd_choices(dynamic_dd, options)
    dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
    dynamic_dd
  end

  def update_dynamic_dd_choices(dynamic_dd, options = {})
    section_field_types = options[:section_types] || Catalog::ItemHelper::FIELD_TYPES - [:custom_big_number, :nested_field]
    dynamic_dd[:choices].each do |ch|
      field_ids = []
      section_field_types.each do |field_type|
        f = get_field({ type: field_type, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal], date_only: field_type == :custom_date_time})
        next unless f
        dynamic_dd[:fields] << f
        field_ids << f[:id]
      end
      ch[:dependent_ids] = { field: field_ids }
      dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
    end
  end

  def load_actor_form(id: INITIATOR)
    load_actor_form_without_memoize(id: id)
  end

  def load_actor_form_without_memoize(id: INITIATOR)
    load_employee_offboarding_form.find_field_by(:name, "actor_#{id}")
  end

  def existing_field_names
    load_actor_form.fields.collect { |f| f.name }
  end

  def get_field_template_eof(options)
    hsh = {
     label: options.fetch(:label, Faker::Lorem.sentence(word_count: 2)),
     name: options.fetch(:name, nil),
     custom: options[:custom] || true,
     placeholder: Faker::Lorem.sentence(word_count: 2),
     required: options.fetch(:required, false),
     visible: true,
     choices: options[:choices] || [],
     action: options[:action] || 'create',
     type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[options[:type] || :custom_text],
     fields: options[:fields] || [],
     position: options[:position],
     field_options: {'visible_in_portal' => options[:visible_in_portal] || 'true'},
     field_class: options[:field_class],
     parent_id: options[:parent_form_id]
     }
    hsh[:field_options]['date_only'] = options[:date_only] if options[:date_only]
    hsh[:field_options][:dependent] = 'true' if options[:dependent_dropdown]
    hsh
 end

  def get_field_eof(options = {})
    case options[:type]
    when :nested_field
      nested_field_three_level_eof
    when :custom_dropdown, :custom_multi_select_dropdown
      options[:choices] = options[:choices] || field_choices(3)
      get_field_template_eof(options)
    when :custom_date_only
    else
      get_field_template_eof(options)
    end
  end

  def create_offboarding_request(offboarding_data, args = {})
    @offboarding_request = Account.current.offboarding_requests.new
    @offboarding_request.requester_id = @user.id
    field_data_values, default_field_values = decode_and_symbolize(JSON.parse(offboarding_data))
    @offboarding_request.request_data = default_field_values
    @offboarding_request.actor_data_attributes = field_data_values.merge(actor_id: INITIATOR)
    if args[:create_ticket]
      @offboarding_request.status = STATUS[:in_progress]
      @offboarding_request.ticket_id = create_offboarding_ticket.id
    end
    @offboarding_request.save
    @offboarding_request.reload
  end

  def create_offboarding_requests(args)
    offboarding_requests = []
    args[:count].times do
      offboarding_requests << create_offboarding_request(args[:data], args)
    end
    offboarding_requests
  end

  def create_offboarding_ticket(params = {})
    test_ticket = FactoryBot.build(:ticket, status: Ticket::TicketField::TicketStatus::OPEN,
                                          requester_id:  current_user.id,
                                          subject: Faker::Lorem.words(number: 10).join(' '),
                                          source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding],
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

  def nested_field_three_level_eof
    {'label' => Faker::Lorem.sentence(word_count: 2), 'custom' => true, 'parent_id' => load_actor_form.id, 'field_class' => load_actor_form.name,
   'visible' => true,
   'choices' =>
    [{'value' => 'category 1', 'id' => 'category 1_0', 'position' => 1, 'level' => 0, 'dependent_ids' => {'choice' => ['subcategory 1_1', 'subcategory 2_4', 'subcategory 3_7']}},
     {'value' => 'category 2', 'id' => 'category 2_8', 'position' => 9, 'level' => 0, 'dependent_ids' => {'choice' => ['subcategory 1_9']}}],
   'action' => 'create',
   'type' => 1003,
   'fields' =>
    [{'label' => 'City',
      'custom' => true,
      'visible' => true,
      'choices' =>
       [{'value' => 'subcategory 1', 'id' => 'subcategory 1_1', 'position' => 2, 'level' => 1, 'dependent_ids' => {'choice' => ['item 1_2', 'item 2_3']}},
        {'value' => 'subcategory 2', 'id' => 'subcategory 2_4', 'position' => 5, 'level' => 1, 'dependent_ids' => {'choice' => ['item 1_5', 'item 2_6']}}],
      'levels' => [],
      'action' => 'create',
      'type' => 1003,
      'fields' =>
       [{'label' => 'Town', 'custom' => true, 'required' => false, 'visible' => true,
         'choices' =>
          [{'value' => 'item 1', 'id' => 'item 1_2', 'position' => 3, 'level' => 2, 'dependent_ids' => {'choice' => []}},
           {'value' => 'item 2', 'id' => 'item 2_3', 'position' => 4, 'level' => 2, 'dependent_ids' => {'choice' => []}},
           {'value' => 'item 1', 'id' => 'item 1_5', 'position' => 6, 'level' => 2, 'dependent_ids' => {'choice' => []}}],
         'levels' => [],
         'action' => 'create',
         'type' => 1003,
         'fields' => []}]}]
     }
 end

  def build_lookup_field_data_eof(options = {})
    lookup_fields = []
    options[:type] = options[:type] || :custom_lookup_bigint
    DATA_SOURCES.each do |datasource|
      # datasource example: [id, datasource, filters_supported, datasource_class, account_association]
      next if datasource[0].in?(ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES)
      lookup_field = get_field_eof(options)
      lookup_field[:field_options]['data_source'] = datasource[0].to_s
      lookup_field[:field_options]['link'] = '/lookup_choices'
      lookup_fields << lookup_field
    end
    lookup_fields
  end

  def build_lookup_field_eof(datasource, options = {})
    actor_fields = []
    options[:type] = :custom_lookup_bigint
    lookup_field = get_field_eof(options)
    lookup_field[:field_options]['data_source'] = DATA_SOURCES_BY_TOKEN[datasource].to_s
    lookup_field[:field_options]['link'] = '/lookup'
    actor_fields << lookup_field
    actor_fields
  end
  
  def group_ids
    @groups ||= @account.groups.select(:id).map(&:id)
  end

  def form_field_ids
    form_field_data[:fields].keys
  end

  def form_field_data
    load_employee_offboarding_form.form_data
  end

  def offboarding_template_params(options = {}, is_parent = false)
    tmp_name = options[:name] || Faker::Name.name
    group_id = options[:group_id] || group_ids.sample
    f_ids = options[:field_ids] || [form_field_ids.sample.dup, form_field_ids.sample.dup]# string keys(field_ids) are frozen, so using dup
    workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    templ_params = { template: {
      name: tmp_name,
      template_data: {
        custom_data: { subject: tmp_name, group_id: group_id, workspace_id: workspace_id },
        field_data: f_ids,
        status: 2
      },
      parent_template_id: is_parent ? 1 : 0
    } }
    templ_params[:template][:template_data]['status'] = 2
    templ_params
  end

  def create_offboarding_template(options = {}, is_parent = false)
    off_template_params = offboarding_template_params({name: options[:name]}, is_parent)
    of_template = FactoryBot.build(:employee_offboarding_templates, off_template_params[:template].merge({account_id: @account.id}))
    of_template.save
    of_template
  end

  def off_parent_template
    @parent_template ||= @account.offboarding_templates.parent_template
  end

  def active_second_stakeholder_id(form)
    (@account.employee_offboarding_form.eof_ticket_flag(:active_stakeholder_id) != INITIATOR) ? form.active_users.find { |actor| actor[:id] != INITIATOR }[:id] : INITIATOR
  end

  def get_asset_sw_fields_data(fields)
    return {} if fields.blank?

    fields
  end
end
