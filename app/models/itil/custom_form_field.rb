class Itil::CustomFormField < ApplicationRecord

  include Cache::Memcache::Itil::CustomField
  include Cache::Memcache::PicklistValues
  include CustomFieldValue
  include Itil::SaveModelChanges
  include MspContentChange
  include ::UtilityConcerns::CentralService
  include ApiFormFieldMethods
  include Itil::WorkspaceFieldHelperMethods
  include LookupFields::Constants
  include ::InstanceManagementConcerns::SandboxConcern
  include Workspace::FieldChoiceHelper
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include Itil::FieldLabelHelper
  include IdGeneratorConcern

  id_generator_options(
    table: 'formserv_field_id_generator',
    enabled: -> (_record) { Account.current.itil_field_id_generator_enabled? }
  )

  central_publishable central_target: :custom_form_field, on: %i[create update], blueprint: Itil::CustomFormFieldBlueprint
  
  xss_sanitize only: [:name, :label, :description], plain_sanitizer: [:name, :label, :description]
  
  DEFAULT_CATEGORY = "default_category"
  NESTED_FIELD = "nested_field"
  CUSTOM_DROPDOWN = 'custom_dropdown'
  CUSTOM_MULTI_LOOKUP = 'custom_multi_lookup'
  FIELD_WITH_CHOICES = %w(custom_dropdown custom_multi_select_dropdown default_category nested_field default_status default_change_type)
  ALL_NESTED_FIELDS = [NESTED_FIELD, DEFAULT_CATEGORY].deep_freeze
  TYPE_TO_FILTER ={
    :"Itil::ProblemField" => :itil_problem_cust_fields,
    :"Itil::ChangeField" => :itil_change_cust_fields,
    :"Itil::ReleaseField" => :itil_release_cust_fields
  }
  self.table_name = "itil_custom_form_fields"

  has_many :picklist_values, -> { order(:position) }, as: :pickable, class_name: 'Itil::PicklistValue', 
    dependent: :destroy, inverse_of: :pickable

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  
  # for audit tracking changes
  attr_accessor :changed_for_audit

  alias_attribute :prefered_col_name, :column_name

  has_many :nested_fields, -> { order(:level) }, class_name: 'Itil::NestedField', dependent: :destroy

  has_many :itil_statuses, -> { order(:position) }, class_name: "Itil::Status", foreign_key: :custom_field_id, 
    dependent: :destroy, inverse_of: :itil_custom_field

  has_many :workspace_field_mappings, class_name: 'Itil::CustomFormFieldWsMapping', foreign_key: :field_id, inverse_of: :itil_field, dependent: :destroy
  has_many :ws_field_mappings, class_name: 'Itil::CustomFormFieldWsMapping', foreign_key: :field_id, inverse_of: :itil_field
  has_many :field_choice_ws_mappings, class_name: 'Itil::FieldChoiceWsMapping', foreign_key: :field_id, dependent: :destroy, inverse_of: :itil_custom_field

  # PCR Fields ESM Scopes
  scope :workspace_fields, -> (workspace_id = Workspace.primary_workspace_display_id) do
    joins(:ws_field_mappings).includes([:picklist_values, :nested_fields]).where("itil_custom_form_field_ws_mapping.workspace_id" => workspace_id).order('itil_custom_form_field_ws_mapping.position')
  end

  validates_associated :itil_statuses, if: :status_field?

  validates_presence_of :name
  validates :name, uniqueness: { scope: [:account_id, :type, :workspace_id] }
  validate :handle_planning_field, if: -> { wlm_field? }

  validate :set_column_name, on: :create, unless: :is_default_field?
  before_validation :strip_label, :populate_choices

  alias_attribute :title, :label
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.safe_send(:format_api_name)) }

  before_update :delete_nested_fields, if: [:deleted?, :nested_field?]
  before_update :collect_deleted_choices_central, if: [:custom_multiselect_dropdown?]
  after_commit :clear_picklist_value_from_cache
  after_commit :collect_nested_enabled_choices, on: :update, if: :create_nested_mapping?
  after_commit :collect_enabled_choices, on: :update, if: :create_choice_mapping?
  after_commit :create_global_field_choice_mapping, on: :create, if: :create_global_choice_mapping?
  after_commit :push_itil_nested_fields_to_central, on: :update, if: :nested_field?

  # after_commit :clear_cache, on: :destroy, unless: :deleted?

  # after_commit :deactivate_widgets, on: :destroy, if: -> {Account.current.custom_dashboard_enabled?}
  handle_sandbox_operation

  scope :custom_fields, -> { where("column_name is not null") }
  # dummy scope so that it wont affect Table UI.
  scope :all_custom_fields, -> { where("column_name is not null") }
  scope :nested_custom_fields, -> { where(field_type: NESTED_FIELD) }
  scope :custom_dropdown_fields, -> { where(field_type: "custom_dropdown") }
  scope :custom_date_fields, -> { where(field_type: "custom_date") }
  scope :custom_checkbox_fields, -> { where("column_name is not null and field_type = 'custom_checkbox'") }
  scope :custom_text_fields, -> { where(field_type: "custom_text") }

  scope :visible, -> { where(deleted: false) }

  accepts_nested_attributes_for :picklist_values, :ws_field_mappings, :itil_statuses, allow_destroy: true
  accepts_nested_attributes_for :nested_fields

  attr_accessor :enabled_choices, :added_choices

  include Itil::FactoryReports::SchemaChangePublisher

  CHAR_DROP_DOWN_LIMIT = 50
  NUMBER_FIELDS_LIMIT = 10
  DATE_FIELDS_LIMIT = 10
  CHECKBOX_FIELDS_LIMIT = 5
  TEXT_FIELDS_LIMIT =  10
  DECIMAL_FIELDS_LIMIT = 10
  MS_FIELD_LIMIT = 30
  LF_FIELD_LIMIT = 20

  DROPDOWN_FIELD = %w[custom_dropdown custom_multi_select_dropdown]

  class << self
    def change_field_visible_to_user?(field_name:, user: User.current)
      user.agent? || Account.current.change_fields_from_cache.find { |field| field.name.eql?(field_name) }.field_options.dig(:meta, :visible_in_portal)
    end

    def category_field
      find_by(field_type: DEFAULT_CATEGORY)
    end

    def deactivate_widgets(group_by_values,mod_type)
      SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {category: group_by_values,
          module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[mod_type]})
    end

    def delete_from_custom_filter(filters,field_names)
      filters.each do |filter|
        con_arr = filter.data[:data_hash]
        unless  con_arr.blank?
          con_arr.delete_if do |condition|
            field_names.include?(condition["condition"])
          end
          filter.query_hash = con_arr
          filter.save
        end
      end
    end

    def all_change_fields
      Itil::CustomFormField.where(account_id: Account.current.id, type: ['Itil::ChangeAnalysisField', 'Itil::ChangeField'])
    end
  end

  def type_to_filter
    TYPE_TO_FILTER[self.type.to_sym] 
  end

  def choices(item = nil, admin_pg = false, workspace: Workspace.current)
    case field_type
      when "custom_dropdown" then
        admin_pg ? admin_page_choices : picklist_values.collect { |c| [c.value, c.value] }
      when "custom_multi_select_dropdown" then
        if admin_pg
          admin_page_choices
        else
          picklist_values_array = []
          picklist_values.each do |c|
            if c.display_id.blank? || c.value.blank?
              Rails.logger.tagged("NULL-VALUE-IN-CENTRAL-PAYLOAD-FOR-#{Account.current.id}") { Rails.logger.info(": Either display id or value is null for choice: #{c.value}, display id: #{c.display_id}, in Account id: #{Account.current.id}") }
              next
            end
            picklist_values_array.push([c.value, c.display_id])
          end
          picklist_values_array
        end
      when "default_agent" then
        if admin_pg #Load only first element for form fields to enhance performance
          workspace ||= account
          agent = bound_context(workspace).agents_from_cache[0]
          # TODO: can the first agent be biz agent?
          agent ? [[agent.user.name,agent.user.id]] : []
        else
          custom_group_agents(item)
        end
      when "default_group" then
      workspace ||= account
        if admin_pg #Load only first element for form fields to enhance performance
          group = bound_context(workspace).groups_from_cache.first
          group ? [[CGI.unescapeHTML(group.name), group.id]] : []
        else
          bound_context(workspace).groups_from_cache.collect { |c| [CGI.unescapeHTML(c.name), c.id] }
        end
      when "default_department" then
        if admin_pg #Load only first element for form fields to enhance performance
          department = account.departments.first
          department ? [[department.name,department.id]] : []
        else
          Itil::Department.get_departments.collect { |dept| [dept[1], dept[0]] }
        end
      when NESTED_FIELD
        picklist_values.collect { |c| [c.value, c.value] }
      when DEFAULT_CATEGORY then
        account.category_picklist_values.collect { |c| [c.value, c.value] }
      else
         []
     end
  end

  # rubocop:disable Metrics/CyclomaticComplexity
  def choices_hash(t_flag = false, workspace: Workspace.current) # Need to clean up flag as part pcr_custom_field_translation
    case field_type
      when "custom_dropdown" then
        picklist_values.each_with_object({}) { |c, hash| hash[c.value] = t_flag ? c.translated_value : c.value }
      when "custom_multi_select_dropdown" then
        picklist_values.each_with_object({}) { |c, hash| hash[c.display_id] = t_flag ? c.translated_value : c.value }
      when "default_agent" then
        workspace ||= account
        bound_context(workspace).all_agents_from_cache.each_with_object({}) { |c, hash| hash[c.user.id] = c.user.deactivated_name }
      when "default_group" then
        workspace ||= account
        bound_context(workspace).groups_from_cache.each_with_object({}) { |c, hash| hash[c.id] = CGI.unescapeHTML(c.name) }
      when NESTED_FIELD
        picklist_values.each_with_object({}) { |c, hash| hash[c.value] = t_flag ? c.translated_value : c.value }
      when DEFAULT_CATEGORY then
        account.category_picklist_values.each_with_object({}) { |c, hash| hash[c.value] = t_flag ? c.translated_value : c.value }
      else
        {}
     end
  end

  def picklist_values_by_display_id
    case field_type
    when CUSTOM_DROPDOWN, NESTED_FIELD
      picklist_values.collect { |c| [c.value, c.display_id] }
    else
      choices
    end
  end

  def choices=(c_attr)
    picklist_values.clear
    c_attr.each_with_index do |c, index| 
      if c.size > 2 && c[2].is_a?(Array)
        picklist_values.build({:value => c[0], :position => index+1, :choices => c[2]})
      else
        picklist_values.build({:value => c[0], :position => index+1})
      end
    end  
  end

  def status_field?
    self.field_type.eql?("default_status")
  end

  def category_field?
    self.field_type == DEFAULT_CATEGORY
  end

  def workspace_field?
    field_type.eql?('default_workspace')
  end

  def export_name
    is_default_field? ? name : trim_name(name)
  end

  def non_filterable_field?
    false
  end

  def dom_type
    default_fields[field_type.to_sym][:dom_type]
  end
  
  def field_name
    default_fields[field_type.to_sym][:form_field] || name
  end
   
  def is_default_field?
    default_fields[field_type.to_sym][:type] === :default
  end
  alias_method :default_field?, :is_default_field?

  def nested_choices
    picklist_vals = category_field? ? account.category_picklist_values : picklist_values
    picklist_vals.includes(:sub_picklist_values).collect do |c|
      [c.value, c.value, c.sub_picklist_values.collect do |sub_c|
            [sub_c.value, sub_c.value, sub_c.item_picklist_values.collect { |i_c| [i_c.value, i_c.value] } ]
        end
      ]
    end
  end

  def translated_nested_choices
    picklist_vals = category_field? ? account.category_picklist_values : picklist_values
    picklist_vals.includes(:sub_picklist_values).collect do |c|
      [c.value, c.translated_value, c.sub_picklist_values.collect do |sub_c|
        [sub_c.value, sub_c.translated_value, sub_c.item_picklist_values.collect do |i_c|
          [i_c.value, i_c.translated_value, i_c.display_id] end, sub_c.display_id ]
      end, c.display_id
      ]
    end
  end

  def api_nested_choices
    picklist_vals = (category_field? ? account.category_picklist_values : picklist_values)
    picklist_vals.includes(:sub_picklist_values).collect do |c|
      [c.value, c.sub_picklist_values.collect do |c|
        [c.value, c.item_picklist_values.collect { |c| c.value } ]
      end.to_h]
    end.to_h
  end
  alias :formatted_nested_choices :api_nested_choices

  # used in api v2, private_api = true is used for department choices and custom_dropdown, custom_multi_select_dropdown translated choices label
  def api_choices(private_api = false, unescape_html = false)
    if 'default_department'.eql?(field_type) && private_api
      Account.current.department_search_enabled? ? [] : Itil::DepartmentBlueprint.render_as_hash(Account.current.departments, view: :choices)
    elsif 'default_workspace'.eql?(field_type)
      workspace_list = User.current.agent? ? Workspace.get_workspaces("create_#{module_name.to_s.pluralize}".to_sym, false) : Workspace.get_workspaces([], false)
      WorkspaceBlueprint.render_as_hash(workspace_list, view: :choices)
    elsif DROPDOWN_FIELD.include?(field_type)
      picklist_values.each_with_object([]) { |obj, arr| arr.push({id: obj.id, display_id: obj.display_id, value: obj.value}.merge!(choices_label(obj, private_api, unescape_html))) }
    else
      []
    end
  end

  def choices_label(picklist_value, private_api, unescape_html = false)
    private_api ? { label: picklist_value.translated_value(unescape_html) } : {}
  end

  # used in private api v2 to support translated label for nested fields choices
  def api_translated_nested_choices(unescape_html = false)
    picklist_vals = category_field? ? account.category_picklist_values : picklist_values
    picklist_vals.includes(sub_picklist_values: :sub_picklist_values).collect do |picklist_field|
      { id: picklist_field.id, display_id: picklist_field.display_id, value: picklist_field.value, label: picklist_field.translated_value(unescape_html),
        nested_options: picklist_field.sub_picklist_values.collect do |sub_picklist_field|
          { id: sub_picklist_field.id, display_id: sub_picklist_field.display_id, value: sub_picklist_field.value, label: sub_picklist_field.translated_value(unescape_html),
           nested_options: sub_picklist_field.sub_picklist_values.collect do |nested_field|
             { id: nested_field.id, display_id: nested_field.display_id, value: nested_field.value, label: nested_field.translated_value(unescape_html) }
           end
          }
        end
      }
    end
  end

  def nested_choices_hash
    picklist_vals = category_field? ? account.category_picklist_values.includes(sub_picklist_values: :sub_picklist_values) : picklist_values
    picklist_vals.collect do |picklist_field|
      construct_nested_choice_hash(picklist_field).merge(
        nested_options: picklist_field.sub_picklist_values.collect do |sub_picklist_field|
          construct_nested_choice_hash(sub_picklist_field).merge(
           nested_options: sub_picklist_field.item_picklist_values.collect do |nested_field|
            construct_nested_choice_hash(nested_field)
           end
          )
        end
      )
    end
  end

  def nested_choice_hash_by_level(level_id = 1)
    choices_by_level = nested_choices_hash
    (level_id - 1).times do
      inner_level_choices = choices_by_level.each_with_object([]) do |value, arr|
        if value[:nested_options]
          value[:nested_options].each do |ch_hsh|
            arr << ch_hsh.merge!(parent_choice_display_id: value[:display_id])
          end
        end
      end
      choices_by_level = inner_level_choices
    end
    choices_by_level
  end

  def push_itil_nested_fields_to_central
    nested_fields.each do |nested_fld|
      nested_fld.sync_itil_nested_field_to_central
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def nested_choices_with_special_case(special_cases = [], t_flag = false) # temp flag is added for PCR custom translations
    special_cases = special_cases.collect{ |default| 
                                            Itil::PicklistValue.new(:value =>default[0]) }

    picklist_vals = category_field? ? account.category_picklist_values : picklist_values
    (special_cases + picklist_vals.includes(:sub_picklist_values).all).collect do |c|
        current_sp = [] 
        unless c.sub_picklist_values.empty? && special_cases.map(&:value).exclude?(c.value)
          current_sp = special_cases.select{ |sp| sp.value == c.value }
          current_sp = current_sp.empty? ? special_cases : current_sp
        end

        subcategory_val = (current_sp + c.sub_picklist_values).collect do |sub_c|
          current_sp = []
          unless sub_c.item_picklist_values.empty? && special_cases.map(&:value).exclude?(sub_c.value)
            current_sp = special_cases.select{ |sp| sp.value == sub_c.value }
            current_sp = current_sp.empty? ? special_cases : current_sp   
          end
          
          item_val = (current_sp + sub_c.item_picklist_values).collect { |i_c| [i_c.value, t_flag ? i_c.translated_value : i_c.value] }
          [sub_c.value, t_flag ? sub_c.translated_value : sub_c.value, item_val ]
        end
      [c.value, t_flag ? c.translated_value : c.value, subcategory_val ]
    end
  end
  
  def nested_levels
    nested_fields.map{ |l| { :id => l.id, :label => l.label,
      :name => l.name, :level => l.level, :field_type => "nested_child" } } if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field_type)
  end

  def translated_nested_levels
    nested_fields.map do |l|
      {
        id: l.id,
        label: l.translated_label,
        name: l.name, level: l.level, field_type: "nested_child"
      }
    end if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field_type)
  end

  def level
    1 if nested_field?
  end
  
  def levels
    nested_fields.map{ |l| { :id => l.id, :name => l.name, :label => l.label,
      :description => l.description, :level => l.level, :position => 1,
      :type => "dropdown" } } if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field_type)
  end
  
  def level_three_present
    (nested_fields.last.level == 3) if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field_type)
  end
  
  def html_unescaped_choices(mod = nil)
    case field_type
       when "custom_dropdown" then
         # {"data-id" => c.id} - Dead code possibly, following the same like ticket field for BR execution.
        picklist_values.collect { |c| [CGI.unescapeHTML(c.translated_value), c.value, {"data-id" => c.id}, {"data-display-id" => c.display_id}] }
       when "custom_multi_select_dropdown" then
        picklist_values.collect { |c| [CGI.unescapeHTML(c.translated_value), c.display_id, {"data-display-id" => c.display_id}] }
       when "default_source" then
         Helpdesk::TicketSource.source_choices_by_id.map(&:reverse)
       when "default_ticket_type" then
         account.ticket_types_from_cache.collect { |c| [CGI.unescapeHTML(c.value), c.value] }
       when "default_agent" then
        custom_group_agents(mod)
       when "default_group" then
         account.groups_from_cache.collect { |c| [c.name, c.id] }
       when "default_department" then
         account.departments.collect { |e| [e.name, e.id] }
       when NESTED_FIELD then

         picklist_values.collect { |c| [CGI.unescapeHTML(c.translated_value), c.value, {"data-display-id" => c.display_id}] }
       when DEFAULT_CATEGORY then
         account.category_picklist_values.collect { |c| [CGI.unescapeHTML(c.translated_value), c.value, {"data-display-id" => c.display_id}] }
       when 'default_workspace' then
         Workspace.dropdown_choices_by_privilege("create_#{module_name.to_s.pluralize}".to_sym, true)
       else
         []
     end
  end

  def like_nested_field?
    ALL_NESTED_FIELDS.include?(field_type)
  end
  alias_method :dependent_field?, :like_nested_field?

  def multi_select_field?
    field_type.eql?('custom_multi_select_dropdown')
  end

  def custom_lookup_field?
    field_type.eql?('custom_lookup')
  end

  def lookup_field?
    custom_lookup_field?
  end

  def all_multi_select_field?
    multi_lookup_field? || multi_select_field?
  end

  def multi_lookup_field?
    field_type == CUSTOM_MULTI_LOOKUP
  end

  def all_lookup_field?
    lookup_field? || multi_lookup_field?
  end

  def bo_lookup?
    custom_bo_lookup_supported? && all_lookup_field? && data_source.to_s.starts_with?('bo_')
  end

  def bo_id
    return unless bo_lookup?
    field_options.dig(:bo_id)
  end

  def get_resource_field_name
    WorkspaceStrategies::Helpers::Analytics.fetch('workspace_field_label')
  end

  # return all form field names in custom object lookup conditions
  def lookup_condition_fields
    return [] unless bo_lookup? && field_options[:conditions].present?
    field_options[:conditions].each_with_object([]) { |condition, f_names| f_names << condition[:value] if condition[:parent_value]&.eql?("#{module_name}_fields") }
  end

  def user_lookup_field?
    data_source.in?(LookupFields::Constants::USER_LOOKUP_DATASOURCES)
  end

  def data_source
    return unless mod_type.eql?('change_field') && field_options
    source_value = JSON.parse(field_options)['data_source'] rescue field_options[:data_source]
    (custom_bo_lookup_supported? && source_value.to_s.starts_with?('bo_')) ? source_value : source_value.to_i
  end

  def data_source_label
    bo_lookup? ? data_source : DATA_SOURCES_TOKEN_BY_KEY[data_source]&.to_s
  end

  def lookup_location_field?
    data_source_label.eql?('locations')
  end

  def all_lookup_location_field?
    all_lookup_field? && lookup_location_field?
  end

  # To be overridden in the child classes, for now supported only for change module
  def custom_bo_lookup_supported?
    false
  end

  def custom_group_agents(item, workspace: Workspace.current)
      # TODO: Need to handle biz agent restriction. refer commons_controller#group_agents
      if item && item.group_id
        agent_list = account.users.where(agent_groups: { group_id: item.group_id })
          .joins("inner join agent_groups on agent_groups.observer = false and users.account_id = agent_groups.account_id and users.id = agent_groups.user_id")
          .select("coalesce(concat(users.name,' ',users.string_uc02), users.name) as name, users.id").collect { |c| 
            [c.name_with_suffix, c.id] 
          }
        
        agent_list << [item.owner.deactivated_name, item.owner_id] if item.owner&.deactivated_agent?
        return agent_list
      end
      current_context = item.try(:workspace) ? item.workspace : workspace
      current_context ||= account
      agent_list = bound_context(current_context).agents_from_cache.collect { |c| [c.user.name_with_suffix, c.user.id] }
      agent_list << [item.owner.deactivated_name, item.owner_id] if item&.owner&.deactivated_agent?
      agent_list
  end
  def set_column_name
    return compute_global_field_column if global_field?
    type = nested_field? ? "dropdown" : self.class::FIELD_CLASS[field_type.to_sym][:dom_type]
    hash = {}
    col_name = ( self.class::FIELD_COLUMN_MAPPING[type][1] - used_columns(hash) ).first
    errors.add(:base, hash[:deleted] ? I18n.t('itil.field_templates.shortly_available') : I18n.t('itil.field_templates.limit_reached')) if col_name.blank?
    self.column_name = col_name
  end
  
  USED_COLUMNS_TYPE = [:nested_field, :custom_text, :custom_dropdown].deep_freeze
  private_constant :USED_COLUMNS_TYPE
  def used_columns(field_details = {})
    Workspace.current.safe_send("#{module_name}_fields").includes(:nested_fields).where(field_type: limitable_field_types).inject([]) do |result, field|
      result << field.column_name
      if field.send(:nested_field?)
        result << field.nested_fields.map(&:column_name)
        field_details[:deleted] = true if field.nested_fields.map(&:deleted).include?(true)
      end
      field_details[:deleted] = true if field.deleted?
      result.flatten.compact
    end || []
  end
  
  def schedule_field_reset_job
    delete_column_array = [self.column_name]
    self.nested_fields.each do |nf| 
      delete_column_array << nf.column_name
    end
    SidekiqWorker.enqueue(UpdateItilFieldValueSidekiq, { custom_field_id: id, col_array: delete_column_array,
      dom_type: dom_type, account_id: account_id, mod: mod_type, workspace_id: Workspace.current.try(:display_id)})
  end

  def status_values(mod)
    itil_statuses.visible.map do |status|
      status_hash = { status_id: status.status_id, name: Itil::Status.translate_status_name(mod.downcase, status, "Itil::#{mod.titleize}Constants::DEFAULT_STATUSES".constantize, false),
      deleted: status.deleted, is_default: status.is_default }
      status_hash[:sla_timer] = status.sla_timer if (is_a?(Itil::ChangeField) && Account.current.change_sla_policy_enabled?) ||
        (is_a?(Itil::ProblemField) && Account.current.problem_sla_policy_enabled?)
      status_hash.merge!(choice_enabled: status.choice_ws_enabled)
      status_hash
    end
  end

  def trigger_sb_pre_delete
  end

  def trigger_sb_post_delete
    trigger_sb_central_changes
    schedule_field_reset_job
    clear_cache
  end

  def trigger_sb_post_create
    trigger_sb_central_changes
    publish_to_factory_reports
    clear_cache
  end

  def trigger_sb_post_update(deleted_choices = nil)
    trigger_sb_central_changes
    publish_to_factory_reports
    clear_cache
  end

  def is_dropdown_or_date_or_nested_field?
    is_dropdown_or_nested_field? || self.field_type.to_sym == :custom_date
  end

  def is_dropdown_or_nested_field?
    nested_field? || self.field_type.to_sym == :custom_dropdown
  end

  def editable_label?
    false
  end

  def admin_page_choices
    picklist_values.collect { |c| c.admin_pg_array }
  end

  def get_label_name(field, module_type)
    return field.label unless field.is_default_field?
    return I18n.t("ticket_fields.fields.#{msp_content('department')}") if field.field_type.eql?("default_department")
    I18n.t("itil.#{module_type}.fields.#{field.name}")
  end

  def translated_label(unescape_html = false, skip_custom_field_translation = false)
    return Itil::ChangeField.change_fields_custom_labels(unescape_html)[name.to_sym] if Account.current.change_fields_rename? && mod_type.eql?("change_field") && Itil::ChangeConstants::DEFAULT_EDITABLE_FIELDS.include?(name.to_sym)
    if is_default_field?
      return I18n.t("#{type.demodulize.tableize}.fields.#{field_type.eql?('default_department') ? msp_content('department') : name}") unless type.eql?('Itil::ChangeAnalysisField')
      return I18n.t("change_planning_fields.fields.#{name}") if type.eql?('Itil::ChangeAnalysisField') && field_options.is_a?(Hash) && !field_options&.dig(:meta, :name_changed)
    end
    return unescape_html ? CGI.unescapeHTML(label) : label if skip_custom_field_translation
    unescape_html ? CustomTranslate.unescaped_label(label) : CustomTranslate.label(label)
  end

  def nested_field?
    self.field_type.eql?("nested_field".freeze)
  end
  
  def mod_type
    @mod_type ||= self.type.demodulize.underscore
  end
  
  def clear_cache
    send(:"clear_#{mod_type.pluralize}_cache")
  end

  def central_field_options
    field_options
  end

  def parse_model_changes(_changes)
    if _changes.key?(:name)
      f_name = (is_default_field? ? _changes[:name][1] : trim_name(_changes[:name][1]))
      _changes[:name] = [Enrichment::Constant::DONT_CARE_VALUE, f_name]
    end
    _changes
  end

  # Trim account_id at suffix
  def central_v2_name
    return name if is_default_field?
    trim_name(name)
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def global_field?
    workspace.try(:global_workspace?)
  end

  def parsed_field_options
    begin
      JSON.load(field_options)
    rescue
      {}
    end
  end

  def field_options=(options)
    options = (options || {}).to_json if options.is_a?(Hash)
    write_attribute(:field_options, options)
  end

  def im_required
    field_with_choices? ? true : false
  end

  def self.push_fields_to_central(field_type)
    send("#{field_type}s").include_inactive.select(&:is_default_field?).each do |field|
      begin
        AccountSignup::FixturesHelper.push_to_central(field_type, field)
      rescue => e
        AccountSignup::FixturesHelper.log_push_error(field_type, field, e)
      end
    end
  end

  private

  def format_api_name
    formatted_value = if Import::CustomField::PREFIX_KEY_FIELDS.key?(field_type)
      "#{Import::CustomField::PREFIX_KEY_FIELDS[field_type]}#{label}"
    else
      label
    end
    trim_api_name(formatted_value, length: 50)
  end

  # Trim account_id at suffix
  def trim_name(_name)
    begin
      _name[0..(_name.rindex('_') - 1)]
    rescue
      _name
    end
  end

  def create_choice_mapping?
    global_field? && (custom_dropdown_field? || custom_multiselect_dropdown? || status_field?)
  end

  def create_nested_mapping?
    like_nested_field? && global_field?
  end

  def create_global_choice_mapping?
    global_field? && Workspace.current.try(:global_workspace?) && (field_type.eql?('custom_dropdown') || multi_select_field? || status_field? || like_nested_field?)
  end

  def custom_dropdown_field?
    self.field_type.eql?("custom_dropdown")
  end

  def custom_multiselect_dropdown?
    field_type.eql?("custom_multi_select_dropdown")
  end

  def level1_choices
    picklist_values
  end

  def delete_nested_fields
    nested_fields.each do |nf|
      nf.deleted = true
    end
  end

  #this method is written to publish sandbox data to fatory reports post sync operation
  def publish_to_factory_reports
    get_model_changes
    publish_schema_changes_to_factory_reports
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  def push_to_central_v2?
    changed_for_audit || (model_changes.keys - [:position]).any? || # ignore position-only updates
    (nested_field? && (nested_fields.any?(&:audit_changed?) || picklist_values.any?(&:nested_audit_changed?))) || # check if any nested fields were updated.
    ((custom_dropdown_field? || custom_multiselect_dropdown?) && picklist_values.any?(&:audit_changed?))
  end

  def collect_deleted_choices_central
    deleted_choices = @choices&.map { |ch| ch["id"] if ch["_destroy"] == 1 }&.compact
    @model_changes[:deleted_choices] = picklist_values.collect { |ch| ch.display_id if deleted_choices.include?(ch.id) }.compact if deleted_choices.present?
  end

  def clear_picklist_value_from_cache
    return unless Itil::ItilValidationHelper::DROP_FIELDS.include?(field_type)
    safe_send("clear_#{module_name}_picklist_value_from_cache".to_sym)
  end

  def compute_global_field_column
    field_list = self.class::GLOBAL_FIELD_COLUMNS[field_type.to_sym]
    compute_next_prefix_col(field_list)
  end

  def compute_next_prefix_col(field_limit)
    col_name = (field_limit - used_columns).first
    errors.add(:base, I18n.t('itil.field_templates.limit_reached')) if col_name.blank?
    self.column_name = col_name
  end

  def construct_nested_choice_hash(picklist_field)
    {id: picklist_field.id, display_id: picklist_field.display_id, value: picklist_field.value, label: picklist_field.value, position: picklist_field.position, choice_enabled: ( Workspace.single_workspace_mode || picklist_field.choice_ws_enabled(Workspace.current, self) ) }
  end

  def limitable_field_types
    if USED_COLUMNS_TYPE.include?(field_type.to_sym)
      USED_COLUMNS_TYPE
    elsif Import::CustomField::MULTISELECT_TYPES.include?(field_type)
      Import::CustomField::MULTISELECT_TYPES
    else
      field_type
    end
  end

  def bound_context(workspace)
    @bound_context ||= Workspace.bound_identifier(workspace)
  end

  def config_module_type
    "#{mod_type.to_s.camelize}Configuration".to_sym
  end

  def field_with_choices?
    FIELD_WITH_CHOICES.include?(field_type)
  end

  def wlm_field?
    if is_a?(Itil::ProblemField)
      ::Ticket::ApiTicketConstants::WORKLOAD_MANAGEMENT_FIELDS.include?(name)
    else
      name == 'planned_effort'
    end
  end
end
