# frozen_string_literal: true
module Offboarding
  module Constants
    include LookupFields::LegacyConstants
    INITIATOR = 1
    ACTIVE_ACTORS_LIMIT = 2
    MAXIMUM_ACTORS_LIMIT = 100
    INCLUDES = 1
    DOES_NOT_INCLUDE = 0
    REQUESTS_PER_PAGE = 10
    PARTIALLY_FILLED = 'partially_filled'
    INITIATOR_TEXT = 'initiator'
    ASSET_SELECT_ACTION_FIELD = 'cf_select_action_that_needs_to_be_taken_for_this_asset'
    SOFTWARE_SELECT_ACTION_FIELD = 'cf_select_action_that_needs_to_be_taken_for_this_software'
    LOOKUP_SOURCE_ATTRIBUTE_MAPPING = {all_users: :email, departments: :name}
    PLACEHOLDER_SEPARATOR = 'placeholder_separator'
    PREV_ACTORS = { 1 => :hr, 2 => :reporting_manager }
    ACTORS = [
      [ :initiator, "js_translations.employee_onboarding.actors.initiator", 1],
      [ :reporting_manager , "js_translations.employee_onboarding.actors.reporting_manager", 2]
    ]
    BASE_INPUT_FIELDS = [:initiator_form_active, :asset_form_active, :software_form_active, :asset_ticket_creation,
                         :software_ticket_creation, :agent, :requester, :active_stakeholder_id].freeze
    ACTORS_BOOLEAN_BITMASK = Hash[ACTORS.map { |i| [i[0], 2**(i[2] - 1)] }] # 2**(actor_id - 1)
    ACTOR_INPUT_FIELDS = [:name, :visible_initiator_fields, :email, :items_visible, :software_statuses].freeze
    ACTORS_BY_TOKEN = Hash[ACTORS.map { |i| [i[0], i[2]] }].freeze
    ACTORS_BY_KEY = ACTORS_BY_TOKEN.invert.freeze
    TRANSLATED_ACTORS_BY_KEY = Hash[ACTORS.map { |i| [i[2], I18n.t(i[1])] }].freeze
    MULTISELECT_FIELD_LIMIT = 60
    MULTISELECT_FIELD_FORM_LIMIT = 20
    PARENT_TEMPLATE_ID = [1, 0]
    MSF_COL_PREFIX = 'msf_ri_'.freeze
    MS_FIELDS = (1..MULTISELECT_FIELD_LIMIT).collect { |n| "#{MSF_COL_PREFIX}#{"%02d" % n}" }.freeze
    ASSET_PLACEHOLDER = '{{Managed by Group}}'.freeze
    SW_PLACEHOLDER = '{{Software name}}'.freeze

    FILTER = [:awaiting, :in_progress, :closed].freeze
    STATUS = { awaiting: 1, cancelled: 2, in_progress: 3, closed: 4}.freeze
    STATUS_BY_KEY = STATUS.invert.freeze
    SPECIAL_TEMPLATES = [:asset, :software, :other_softwares].freeze
    STATUS_NAMES = { awaiting: 'Awaiting Information', in_progress: 'Being Processed', complete: 'Request Completed', cancelled: 'Cancelled', closed: 'Closed' }
    CREATED_BY_ME = '-1'
    CREATED_BY_ALL = '0'
    OFFBOARDING_USER_FIELD_NAME = 'cf_employee_email'
    DEFAULT_SOFTWARE_STATUS = [3, 6]

    def self.translate_actor_name(actor_key)
      I18n.t(ACTORS_BY_KEY[actor_key])
    end

    EMAIL_NOTIFICATION_TYPE = {
      2 => Itil::EmailNotificationConstants::OFFBOARDING_MAIL_NOTIFICATION_ACTOR_X
    }

    WHITELISTED_PLACEHOLDER_FIELD_TYPE_KEYS = [:custom_text, :custom_decimal, :custom_url, :custom_dropdown, :custom_date_time, :custom_auto_complete, :custom_email, :custom_big_number, :custom_lookup_bigint, :custom_multi_select_dropdown, :custom_multi_lookup, :custom_checkbox]
    WHITELISTED_PLACEHOLDER_FIELD_TYPES = WHITELISTED_PLACEHOLDER_FIELD_TYPE_KEYS.map { |key| ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[key] }

    EMAIL_CONSTANTS = EMAIL_NOTIFICATION_TYPE.values.freeze

    def self.form_default_fields
      initiator_class = "actor_#{INITIATOR}"
      rm_class = "#{ACTORS_BY_TOKEN[:reporting_manager]}"
      {
        initiator: [
          {label: 'Employee Name', column_name: "employee_name", name: "employee_name", placeholder: "Enter employee name", field_type: "custom_text", field_class: initiator_class, default: false, required: false},
          {label: 'Employee Email Address', column_name: "cf_employee_email", name: "employee_email", placeholder: "Enter employee email id", field_type: "custom_email", field_class: initiator_class, default: true, required: true },
          {label: 'Department', column_name: "department_name", name: "department_name", placeholder: "Select department",
          field_type: "custom_lookup_bigint", field_class: initiator_class, default: true, required: true, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: "", link: "/lookup_choices", conditions: "[]"}},
          {label: 'Reporting Manager', column_name: "reporting_manager", name: "reporting_manager", placeholder: "Enter reporting manager name",
          field_type: "custom_lookup_bigint", field_class: initiator_class, default: true, required: true, field_options: {visible_in_portal: "true", visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: "", link: "/lookup_choices", conditions: "[]"}}
        ],
        reporting_manager: [
          {label: 'Select Action That Needs To Be Taken For This Asset', column_name: "cf_select_action_that_needs_to_be_taken_for_this_asset", name: "cf_select_action_that_needs_to_be_taken_for_this_asset", field_type: "custom_dropdown", field_class: rm_class, default: true, required: false},
          {label: 'Select Action That Needs To Be Taken For This Software', column_name: "cf_select_action_that_needs_to_be_taken_for_this_software", name: "cf_select_action_that_needs_to_be_taken_for_this_software", field_type: "custom_dropdown", field_class: rm_class, default: true, required: false}
        ],
      }.deep_freeze
    end

    def self.default_field_names # extracted by name
      form_default_fields.values.flatten.map { |h| h[:name] }.freeze
    end

    REQUEST_DATA_FIELDS = form_default_fields[:initiator].collect { |initiator_field| initiator_field[:column_name].to_sym if initiator_field[:default] }.compact
    FIELD_LABEL_BY_NAME = Hash[form_default_fields.values.flatten.map { |elem| [elem[:column_name], elem[:label]] }].freeze # .merge({"hr_form" : "HR Form", "reporting_manager_form" : "Reporting Manager Form", "employee_form" : "Employee Form"}).freeze
    FIELD_PLACEHOLDER_BY_NAME = Hash[form_default_fields.values.flatten.map { |elem| [elem[:column_name], elem[:placeholder]] }].freeze
  end
end
