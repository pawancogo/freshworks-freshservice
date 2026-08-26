# Freshquery Initializer
# Empty mapping choices proc as freshquery gem validates if its a proc, even if choice validation is disabled
require Rails.root.join('lib/utils/freshquery')
require_relative 'fresh_query_model.rb'

module Freshquery

  module CommonMethods
    def get_workspace_ids(workspace_id)
      workspace_id.in?([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::WORKSPACE_DISPLAY_ID_ZERO]) ? Account.current.workspaces_from_cache_by_display_ids.keys.join(',') : workspace_id
    end

    def workspace_ids
      proc { Account.current.workspaces_from_cache_by_display_ids.keys.reject { |id| id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } | [Workspace::WORKSPACE_DISPLAY_ID_ZERO] }
    end

    def email_validator
      ApiConstants::EMAIL_VALIDATOR
    end

    def get_requester_id(email)
      Account.current.get_user_for_email(FilterHelper.unescape_single_quote(email))&.id || 0
    end

    def group_ids
      proc { Account.current.groups_from_cache.map(&:id) }
    end
  end

  class FqAssetHelper
    include Singleton

    def group_ids
      proc { Account.current.groups_from_cache.map(&:id) }
    end

    def get_workspace_ids(workspace_id)
      workspace_id.in?([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::WORKSPACE_DISPLAY_ID_ZERO]) ? Account.current.workspaces_from_cache_by_display_ids.keys.join(',') : workspace_id
    end

    def workspace_ids
      proc { Account.current.workspaces_from_cache_by_display_ids.keys.reject { |id| id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } | [Workspace::WORKSPACE_DISPLAY_ID_ZERO] }
    end
  end

  class FqTicketHelper
    include Singleton
    FIELD_TYPE_ARR = [:custom_dropdown, :custom_number, :custom_text, :custom_checkbox, :custom_date].freeze

    def status_ids
      proc { Account.current.ticket_status_values_from_cache.map(&:status_id) }
    end

    def priorities
      ::Ticket::ApiTicketConstants::PRIORITIES
    end

    def urgencies
      ::Ticket::ApiTicketConstants::URGENCIES
    end

    def impacts
      ::Ticket::ApiTicketConstants::IMPACTS
    end

    def group_ids
      proc { Account.current.groups_from_cache.map(&:id) }
    end

    def get_workspace_ids(workspace_id)
      workspace_id.in?([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::WORKSPACE_DISPLAY_ID_ZERO]) ? Account.current.workspaces_from_cache_by_display_ids.keys.join(',') : workspace_id
    end

    def workspace_ids
      proc { Account.current.workspaces_from_cache_by_display_ids.keys | [Workspace::WORKSPACE_DISPLAY_ID_ZERO] }
    end

    def sources
      proc { Account.current.ticket_sources_from_cache.map(&:choice_id) }
    end

    def custom_dropdown_choices
      # used to validate dropdown choices given in request
      proc do
        filter_context = RequestStore.store[:tickets_filter_workspace].presence || Account.current
        filter_context.custom_dropdown_fields_from_cache.each_with_object({}) do |x, res|
          res[::Ticket::ApiTicketHelper.display_name(x.name)] = x.picklist_values.map do |picklist|
            CGI.unescapeHTML(FilterHelper.escape_single_quote(picklist.value))
          end
        end
      end
    end

    def get_requester_id(email)
      Account.current.get_user_for_email(FilterHelper.unescape_single_quote(email))&.id || 0
    end

    def field_info_mappings
      proc {
        field_info_map
      }
    end

    def field_info_map
      field_info_map = RequestStore.store[:field_info_map]
      return field_info_map if field_info_map.present?
      field_info_map = {}

      filter_context = RequestStore.store[:tickets_filter_workspace].presence || Account.current
      context_fields = filter_context.all_ticket_custom_fields(exclude_archived: true)
      context_fields.each_with_object([])  do |field_obj|
        flexi_field_entry = field_obj.flexifield_def_entry
        field_type = field_obj.field_type.to_sym
        name = flexi_field_entry&.flexifield_alias || field_obj.name
        name  = name[0..(name.rindex('_') - 1)] # name is expected to have `_<ACCOUNT_ID>` in suffix
        field_hash = {
          id: field_obj.id,
          name: name,
          column: field_obj.prefered_col_name,
          label: field_obj.label,
          type: field_type
        }
        search_new_arch_key = Search::Utils::SEARCH_READ_MAPPING_API[field_type]
        if search_new_arch_key
          field_hash[:new_arch_type] = search_new_arch_key
          # nested field is not supported in filter API. So directly used level as 1
          field_hash[:new_arch_value] = "#{field_hash[:id]}#{Search::Utils::FIELD_ID_VALUE_SEPARATOR}1#{Search::Utils::FIELD_ID_VALUE_SEPARATOR}"
        end
        field_info_map[name] = field_hash
      end
      RequestStore.store[:field_info_map] = field_info_map
    end

    FIELD_TYPE_ARR.each do |field_type|
      define_method "#{field_type}_mappings" do
        proc {
         get_field_type_map[field_type] 
        }
      end
    end

    def get_field_type_map
      field_type_map = RequestStore.store[:field_type_map]
      return field_type_map if field_type_map.present?
      field_type_map = FIELD_TYPE_ARR.each_with_object({}){|key,result| result[key] = {}}
      filter_context = RequestStore.store[:tickets_filter_workspace].presence || Account.current
      fields_arr = filter_context.all_ticket_custom_fields(exclude_archived: true).select { |field| FIELD_TYPE_ARR.include?(field.field_type.to_sym) && field.deleted == false }
      fields_arr.each do |field_obj|
        field_type = field_obj.field_type.to_sym
        ff_entry = field_obj.flexifield_def_entry
        if ff_entry.present?
          field_type_map[field_type][::Ticket::ApiTicketHelper.display_name(ff_entry.flexifield_alias)] = ff_entry.flexifield_name
        elsif field_obj.global_field?
          field_type_map[field_type][::Ticket::ApiTicketHelper.display_name(field_obj.name)] = field_obj.prefered_ff_col
        elsif field_obj.prefered_ff_col && field_type.eql?(:custom_text)
          field_type_map[field_type][::Ticket::ApiTicketHelper.display_name(field_obj.name)] = field_obj.prefered_ff_col.gsub(Import::CustomField::NON_FF_VIR_COL_PREFIX[:text], Import::CustomField::NON_FF_OLD_COL_PREFIX[:text])
        end
      end
      RequestStore.store[:field_type_map] = field_type_map
    end

    def email_validator
      ApiConstants::EMAIL_VALIDATOR
    end

  end

  class FqChangeHelper
    include Singleton
    include CommonMethods
    include ::Utils::Freshquery

    FIELD_TYPE_ARR = %i(custom_number custom_text custom_checkbox custom_date custom_decimal custom_lookup custom_multi_lookup custom_multi_select_dropdown).freeze
    DROPDOWN_NESTED_FIELD_TYPES = %i(custom_dropdown nested_field nested_child).freeze

    def status_ids
      proc { ::Itil::Status.status_id_by_key(Account.current, 'change').keys }
    end

    def priorities
      ::Itil::ChangeConstants::PRIORITY_NAMES_BY_KEY.keys
    end

    def impacts
      ::Itil::ChangeConstants::IMPACT_NAMES_BY_KEY.keys
    end

    def approval_statuses
      ::Itil::Approval::APPROVAL_NAMES_BY_KEY.keys
    end

    def risks
      ::Itil::ChangeConstants::RISK_NAMES_BY_KEY.keys
    end

    def change_types
      ::Itil::EnrichRfcFormFields::CHANGE_TYPE_CHOICES.map { |val| val[:option_id] }
    end

    def custom_dropdown_and_nested_mappings
      proc do
        filter_context = RequestStore.store[:itil_filter_workspace].presence || Account.current
        filter_context.all_change_fields_from_cache.each_with_object({}) do |field_obj, hsh|
          next unless DROPDOWN_NESTED_FIELD_TYPES.include?(field_obj.field_type.to_sym) && field_obj.deleted == false && !field_obj.is_default_field?
          hsh[field_obj.field_display_name] = field_obj.column_name
        end
      end
    end

    def custom_dropdown_and_nested_choices
      proc do
        filter_context = RequestStore.store[:itil_filter_workspace].presence || Account.current
        dd_choices = get_dropdown_choices(filter_context)
        nested_choices = get_nested_choices(filter_context)
        dd_choices.merge(nested_choices)
      end
    end

    def custom_multi_select_dropdown_choices
      proc do
        field_choices = get_multi_select_dropdown_choices
        field_choices.each_with_object({}) do |(choice, value), hsh|
          key = clean_choice(choice)
          hsh[key] = value.keys
        end
      end
    end

    FIELD_TYPE_ARR.each do |field_type|
      define_method "#{field_type}_mappings" do
        proc {
         get_field_type_map[field_type]
        }
      end
    end

    private

    def get_dropdown_choices(filter_context)
      filter_context.custom_change_dropdown_fields_from_cache.each_with_object({}) do |field_obj, res|
        res[field_obj.field_display_name] = field_obj.picklist_values.map { |picklist| CGI.unescapeHTML(FilterHelper.escape_single_quote(picklist.value)) }
      end
    end

    def get_multi_select_dropdown_choices
      filter_context = RequestStore.store[:itil_filter_workspace].presence || Account.current
      filter_context.change_multi_select_fields_from_cache.values.each_with_object({}) do |field_obj, res|
        res[field_obj.field_display_name] = field_obj.picklist_values.each_with_object({})  { |picklist_value, hash| hash[CGI.unescapeHTML(picklist_value.value)] = picklist_value.display_id }
      end
    end

    def get_nested_choices(filter_context)
      filter_context.change_nested_fields_from_cache.each_with_object({}) do |field_obj, res|
        res[field_obj.field_display_name] = field_obj.picklist_values.map { |picklist| CGI.unescapeHTML(FilterHelper.escape_single_quote(picklist.value)) }
        field_obj.nested_fields.each do |nf|
          res[nf.field_display_name] = nf.picklist_values_by_display_id.map { |picklist| CGI.unescapeHTML(FilterHelper.escape_single_quote(picklist.first)) }.uniq
        end
      end
    end

    def get_field_type_map
      change_field_type_map = RequestStore.store[:change_field_type_map]
      return change_field_type_map if change_field_type_map.present?
      RequestStore.store[:change_field_type_map] = fetch_type_map
    end

    def fetch_type_map
      change_field_type_map = FIELD_TYPE_ARR.index_with { { } }
      filter_context = RequestStore.store[:itil_filter_workspace].presence || Account.current
      filter_context.all_change_fields_from_cache.each do |field_obj|
        next unless valid_field_type?(field_obj)
        field_type = field_obj.field_type.to_sym

        if [:custom_multi_lookup, :custom_lookup, :custom_multi_select_dropdown].include?(field_type)
          change_field_type_map[field_type].merge!(get_lookup_and_msf_config(field_type, field_obj))
        else
          change_field_type_map[field_type][field_obj.field_display_name] = field_obj.column_name
        end
      end
      change_field_type_map
    end

    def valid_field_type?(field_obj)
      FIELD_TYPE_ARR.include?(field_obj.field_type.to_sym) && field_obj.deleted == false && !field_obj.is_default_field?
    end
  end
 
  class FqCustomFieldAnalyticsHelper
    include Singleton

    [:problem,:change,:release].each do |module_name|
      
      define_method "custom_#{module_name}_mappings" do
        proc{ 
          const_class,const_name = Freshquery::FqCustomFieldAnalyticsHelper,"#{module_name}_cust_column_names".upcase
          const_class.const_defined?(const_name) ? const_class.const_get(const_name) :  const_class.const_set(const_name,Itil.const_get("#{module_name.to_s.camelize}CustField").column_names
          .each_with_object({}){ |v,res| res[v] = v if v =~ /string_#{module_name[0..1]}_/ }.merge(TicketConstants::CATEGORY_OPTIONS).deep_freeze) }
      end

      define_method "custom_#{module_name}_choices" do
        proc{ }
      end

      define_method "custom_#{module_name}_date_fields" do
        proc{
         const_class,const_name = Freshquery::FqCustomFieldAnalyticsHelper,"#{module_name}_cust_date_column_names".upcase   
         const_class.const_defined?(const_name) ? const_class.const_get(const_name) : const_class.const_set(const_name,Itil.const_get("#{module_name.to_s.camelize}CustField").column_names
          .each_with_object({}){ |v,res| res[v] = v if v =~  /datetime_#{module_name[0..1]}_/ })  }
      end
    end
  end

  class FqTicketAnalyticsHelper
    
    include Singleton

    def custom_dropdown_choices
      proc { }
    end
  
    def custom_dropdown_mappings
      proc { const_class,const_name = Freshquery::FqCustomFieldAnalyticsHelper,"TICKET_CUST_COLUMN_NAMES"   
             const_class.const_defined?(const_name) ? const_class.const_get(const_name) : const_class.const_set(const_name,Flexifield.column_names
              .each_with_object({}){ |v,res| res[v] = v if v =~ /^ffs/ }.merge(TicketConstants::CATEGORY_OPTIONS).deep_freeze) }
    end
  end

  class FqTaskAnalyticsHelper < FqCustomFieldAnalyticsHelper
    include Singleton

  end

  class FqUserHelper
    include Singleton

    def custom_string_mappings
      proc { User.current.viewable_custom_fields_by_type([:custom_text, :custom_phone_number]).each_with_object({}) { |ff, res| res[ApiUserHelper.contact_cf_query_name(ff.name)] = ff.column_name }.compact.to_h }
    end

    def custom_number_mappings
      proc { User.current.viewable_custom_fields_by_type([:custom_number]).each_with_object({}) { |ff, res| res[ApiUserHelper.contact_cf_query_name(ff.name)] = ff.column_name }.compact.to_h }
    end

    def custom_checkbox_mappings
      proc { User.current.viewable_custom_fields_by_type([:custom_checkbox]).each_with_object({}) { |ff, res| res[ApiUserHelper.contact_cf_query_name(ff.name)] = ff.column_name }.compact.to_h }
    end

    def custom_date_mappings
      proc { User.current.viewable_custom_fields_by_type([:custom_date]).each_with_object({}) { |ff, res| res[ApiUserHelper.contact_cf_query_name(ff.name)] = ff.column_name }.compact.to_h }
    end

    def custom_dropdown_mappings
      proc { User.current.viewable_custom_fields_by_type([:custom_dropdown]).each_with_object({}) { |ff, res| res[ApiUserHelper.contact_cf_query_name(ff.name)] = ff.column_name }.compact.to_h }
    end

    def custom_dropdown_choices
      proc { User.current.viewable_custom_dropdown_field_choices.map { |k, val| [ApiUserHelper.contact_cf_query_name(k.to_s), ApiUserHelper.choice_encode_single_quote(val)] }.to_h }
    end
  end

  class FqWorkspacesHelper
    include Singleton

    def status_keys
      Workspace::WORKSPACE_FILTERABLE_STATES.keys.map(&:to_s)
    end

    def get_state_id(key)
      Workspace::WORKSPACE_FILTERABLE_STATES[key.to_sym]
    end
  end

  class Runner
    include Freshquery::Model
    include Singleton

    fq_schema 'ticket', FqTicketHelper.instance, 512 do
      attribute :priority, choices: :priorities
      attribute :status, choices: :status_ids
      attribute :agent_id, transform: :responder_id, type: :positive_integer
      attribute :urgency, choices: :urgencies
      attribute :impact, choices: :impacts
      attribute :group_id, choices: :group_ids
      attribute :source, choices: :sources
      attribute :created_at, :due_by, :updated_at, type: :date_time
      attribute :tag_ids, :department_id, :requester_id, :created_by, type: :positive_integer
      attribute :frdueby , transform: :frDueBy, type: :date_time
      attribute :tag, transform: :tag_names, type: :string
      attribute :spam, :deleted, type: :boolean
      attribute :email, transform: { alias: :requester_id, transform_value: :get_requester_id }, regex: :email_validator, symbolize_keys: true
      attribute :workspace_id, choices: :workspace_ids, transform: { alias: :workspace_id, transform_value: :get_workspace_ids }, symbolize_keys: true, type: :string

      #ticket filter api
      custom_dropdown mappings: :custom_dropdown_mappings, choices: :custom_dropdown_choices
      custom_string mappings: :custom_text_mappings
      custom_number mappings: :custom_number_mappings
      custom_boolean mappings: :custom_checkbox_mappings
      custom_date mappings: :custom_date_mappings
      field_info_mappings
    end

    fq_schema 'configitem', FqAssetHelper.instance, 512 do
      attribute :asset_type_id, transform: :ci_type_id, type: :positive_integer
      attribute :created_at, :updated_at, type: :date
      attribute :department_id, type: :positive_integer
      attribute :location_id, type: :positive_integer
      attribute :asset_state, transform: :state_name, type: :string
      attribute :user_id, type: :positive_integer
      attribute :agent_id, type: :positive_integer
      attribute :name, type: :string
      attribute :asset_tag, type: :string
      attribute :group_id, choices: :group_ids
      attribute :health, type: :positive_integer
      attribute :mac_addresses, type: :string
      attribute :serial_number, type: :string
      attribute :ip_addresses, type: :string
      attribute :uuid, type: :string
      attribute :item_id, type: :string
      attribute :imei_number, type: :string
      attribute :device42_id, type: :string
      attribute :workspace_id, choices: :workspace_ids, transform: { alias: :workspace_id, transform_value: :get_workspace_ids }, symbolize_keys: true, type: :string
    end

    fq_schema 'cmdb_application', FqAssetHelper.instance, 512 do # added for validation purpose only
      attribute :application_type, type: :string
    end

    # skipping validation for count cluster alone
    fq_schema 'ticketanalytics', FqTicketAnalyticsHelper.instance, 8192, false do
      attribute :priority,:status,:source,:impact,:urgency, type: :integer
      attribute :created_at, :due_by, type: :date_time
      attribute :tag_ids, :group_id, :department_id,:responder_id, type: :integer
      attribute :frdueby , transform: :frDueBy, type: :date_time
      attribute :type, transform: :ticket_type_id, type: :positive_integer
      attribute :tag, transform: :tag_names, type: :string
      attribute :spam, :deleted, :trashed, :status_stop_sla_timer, :status_deleted, type: :boolean
      attribute :association_type, :watcher_ids, :tag_ids,:requester_id,:created_by, type: :positive_integer
      custom_dropdown mappings: :custom_dropdown_mappings, choices: :custom_dropdown_choices
    end

    fq_schema 'problemanalytics', FqCustomFieldAnalyticsHelper.instance, 8192, false  do
      attribute :created_at,  type: :date_time
      attribute :deleted,:known_error, type: :boolean
      attribute :owner_id, :department_id,:group_id,type: :integer
      attribute :requester_id, :watcher_ids, type: :positive_integer
      attribute :priority,:status,:impact, type: :integer
      custom_date_time mappings: :custom_problem_date_fields
      custom_dropdown mappings: :custom_problem_mappings, choices: :custom_problem_choices
    end

    fq_schema 'changeanalytics', FqChangeHelper.instance, 8192 do
      attribute :priority, choices: :priorities
      attribute :status, choices: :status_ids
      attribute :impact, choices: :impacts
      attribute :approval_status, choices: :approval_statuses
      attribute :risk, choices: :risks
      attribute :change_type, choices: :change_types
      attribute :group_id, choices: :group_ids
      attribute :created_at, :planned_end_date, :planned_start_date, :due_by, :updated_at, type: :date_time
      attribute :deleted, type: :boolean
      attribute :agent_id, transform: :owner_id, type: :positive_integer
      attribute :maintenance_window_id, transform: :change_window_id, type: :positive_integer
      attribute :department_id, :requester_id, :watcher_ids, type: :positive_integer
      attribute :email, transform: { alias: :requester_id, transform_value: :get_requester_id }, regex: :email_validator, symbolize_keys: true
      attribute :workspace_id, choices: :workspace_ids, transform: { alias: :workspace_id, transform_value: :get_workspace_ids }, symbolize_keys: true, type: :string
      custom_date_time mappings: :custom_date_mappings
      custom_dropdown mappings: :custom_dropdown_and_nested_mappings, choices: :custom_dropdown_and_nested_choices
      custom_string mappings: :custom_text_mappings
      custom_number mappings: :custom_number_mappings
      custom_boolean mappings: :custom_checkbox_mappings
      custom_lookup mappings: :custom_lookup_mappings
      custom_multi_lookup mappings: :custom_multi_lookup_mappings
      custom_decimal mappings: :custom_decimal_mappings
      custom_multi_select_dropdown mappings: :custom_multi_select_dropdown_mappings, choices: :custom_multi_select_dropdown_choices
    end

    fq_schema 'releaseanalytics', FqCustomFieldAnalyticsHelper.instance, 8192, false do
      attribute :created_at, :planned_end_date, :planned_start_date, type: :date_time
      attribute :deleted, type: :boolean
      attribute :owner_id,:department_id,:group_id,:priority,:release_type,:status, type: :integer
      attribute :requester_id, :watcher_ids, type: :positive_integer
      custom_date_time mappings: :custom_release_date_fields
      custom_dropdown mappings: :custom_release_mappings, choices: :custom_release_choices
    end
    
    fq_schema 'taskanalytics', FqTaskAnalyticsHelper.instance, 8192, false do
      attribute :created_at, :due_date, type: :date_time
      attribute :owner_id,:taskable_id, type: :integer
      attribute :status, type: :integer
      attribute :taskable_type, type: :string
    end

    fq_schema 'user', FqUserHelper.instance, 512 do
      attribute :name, :first_name, :last_name, :job_title, :primary_email, :time_zone, :language, type: :string
      attribute :work_phone_number, transform: :phone, type: :string
      attribute :mobile_phone_number, transform: :mobile, type: :string
      attribute :external_id, type: :string
      attribute :department_id, transform: :department_ids, type: :positive_integer
      attribute :reporting_manager_id, :user_role, type: :positive_integer
      attribute :location_id, type: :integer
      attribute :helpdesk_agent, type: :boolean
      attribute :created_at, :updated_at, type: :date_time
      custom_string mappings: :custom_string_mappings
      custom_number mappings: :custom_number_mappings
      custom_date mappings: :custom_date_mappings
      custom_dropdown mappings: :custom_dropdown_mappings, choices: :custom_dropdown_choices
    end

    fq_schema 'user_fallback_db', FqUserHelper.instance, 512 do
      attribute :first_name, transform: :name, type: :string
      attribute :last_name, transform: :string_uc02, type: :string
      attribute :work_phone_number, transform: :phone, type: :string
      attribute :mobile_phone_number, transform: :mobile, type: :string
      attribute :primary_email, transform: :email, type: :string
      attribute :job_title, :department_id, :email, :external_id, type: :string
      attribute :work_schedule_id, type: :positive_integer
      attribute :location_id, type: :integer
      attribute :workspace_id, type: :integer
      attribute :agent_group_id, type: :integer
    end

    fq_schema 'agent', FqUserHelper.instance, 512 do
      attribute :name, :first_name, :last_name, :job_title, :time_zone, :language, type: :string
      attribute :email, transform: :primary_email, type: :string
      attribute :work_phone_number, transform: :phone, type: :string
      attribute :mobile_phone_number, transform: :mobile, type: :string
      attribute :external_id, type: :string
      attribute :department_id, transform: :department_ids, type: :positive_integer
      attribute :reporting_manager_id, :user_role, type: :positive_integer
      attribute :location_id, type: :integer
      attribute :helpdesk_agent, type: :boolean
      attribute :agent_group_id, transform: :agent_group_ids, type: :integer
      attribute :work_schedule_id, type: :positive_integer
      attribute :workspace_id, transform: :workspace_ids, type: :integer
      attribute :agent_license_type, type: :positive_integer
      attribute :created_at, :updated_at, type: :date_time
      custom_string mappings: :custom_string_mappings
      custom_number mappings: :custom_number_mappings
      custom_date mappings: :custom_date_mappings
      custom_dropdown mappings: :custom_dropdown_mappings, choices: :custom_dropdown_choices
    end

    fq_schema 'workspace', FqWorkspacesHelper.instance, 512 do
      attribute :name, type: :string
      attribute :state, choices: :status_keys, transform: { alias: :state, transform_value: :get_state_id }, symbolize_keys: true, type: :string
    end
  end
end
