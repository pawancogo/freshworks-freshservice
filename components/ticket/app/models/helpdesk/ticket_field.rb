class Helpdesk::TicketField < ApplicationRecord
  self.primary_key = :id
  self.table_name = :helpdesk_ticket_fields
  serialize :field_options
  attr_writer :choices, :dom_type

  NESTED_FIELD = "nested_field"
  CUSTOM_DROPDOWN = "custom_dropdown"
  CUSTOM_MULTI_LOOKUP = 'custom_multi_lookup'
  DEFAULT_CATEGORY = "default_category"
  ALL_NESTED_FIELDS = [NESTED_FIELD, DEFAULT_CATEGORY].deep_freeze
  SECTION_LIMIT = 5
  CUSTOM_CONTENT = "custom_content"
  ALL_PICKABLE_TYPES = %(nested_field custom_dropdown custom_multi_select_dropdown default_ticket_type)
  FIELD_WITH_CHOICES = %w(custom_dropdown custom_multi_select_dropdown nested_field default_status default_source default_category default_urgency default_impact default_priority)
  WORKSPACE_FIELD_CACHE_KEYS = %i(ws_ticket_custom_dropdown_fields ws_ticket_multi_select_fields ws_ticket_fields ws_all_ticket_custom_fields ws_all_ticket_fields_from_cache ws_ticket_flexifields ticket_type_fields ticket_date_column_to_config ticket_event_fields)
  WORKSPACE_FIELD_INSTANCE_VARIABLES = %w(@custom_dropdown_fields_from_cache @ticket_multi_select_fields_from_cache @load_ticket_fields_from_cache @all_ticket_custom_fields @all_ticket_fields_from_cache @ticket_flexifields_from_cache @ticket_types_from_cache @event_flexifields_from_cache)
  DEFAULT_FIELDS_COLLABORATION_MAPPING = {
    'agent' => 'responder_name',
    'status' => 'status_name',
    'priority' => 'priority_name',
    'source' => 'source_name',
    'department' => 'department_name',
    'group' => 'group_name',
    'urgency' => 'urgency_name',
    'impact' => 'impact_name',
    'requester' => 'requester_name'
  }.deep_freeze

  include Itil::SaveModelChanges
  include ::Ticket::TicketField::TicketStatus
  include ::Ticket::TicketField::TicketSource
  include ::Ticket::TicketField::Memcache
  include CustomFieldValue
  include MspContentChange
  include ::UtilityConcerns::CentralService
  include ApiFormFieldMethods
  include Portal::FormFieldHelper
  include Cache::Memcache::PicklistValues
  include ::SupportPortalCacheUpdation
  include DataVersion::Model
  include LookupFields::Constants
  extend Itil::FormFieldHelperMethods
  include Itil::WorkspaceFieldHelperMethods
  include Workspace::FieldChoiceHelper
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include Search::Association::Index
  include Itil::FieldLabelHelper
  include FreshserviceSdk::WorkspaceStrategies::ModuleConfig

  central_publishable central_target: :ticket_field, blueprint: ::Ticket::TicketFieldBlueprint
  
  xss_sanitize only: [:name, :label, :description, :label_in_portal], plain_sanitizer: [:name, :label, :description, :label_in_portal]
  attr_accessor :ml_prediction
  attr_accessor :enabled_choices, :added_choices
  
  belongs_to_account
  belongs_to :flexifield_def_entry, dependent: :destroy
  has_many :picklist_values, -> { includes(:sub_picklist_values).order(:position) }, as: :pickable, 
    class_name: 'Helpdesk::PicklistValue', dependent: :destroy, inverse_of: :pickable
  
  has_many :dashboard_widgets, -> { 
    where(module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket])
  }, class_name: 'Dashboard::Widget', foreign_key: "config_data->>'category'"

  has_many :level1_picklist_values, -> { order(:position) }, as: :pickable, class_name: 'Helpdesk::PicklistValue'

  has_many :nested_ticket_fields, -> { order(:level) }, class_name: 'Helpdesk::NestedTicketField', dependent: :destroy
    
  has_many :ticket_statuses, -> { order(:position) }, class_name: 'Helpdesk::TicketStatus'
  
  has_many :section_fields, -> { order(:position) }, as: :base_field, class_name: 'Helpdesk::SectionField', dependent: :destroy

  has_many :sections, -> { where(field_type: Helpdesk::Section::SECTION_TYPES[:ticket]) }, class_name: 'Helpdesk::Section', foreign_key: :field_id

  has_many :section_picklist_mappings, through: :sections
  has_many :workspace_field_mappings, class_name: 'Helpdesk::TicketFieldWsMapping', foreign_key: :field_id, inverse_of: :ticket_field, dependent: :destroy
  has_many :ws_field_mappings, class_name: 'Helpdesk::TicketFieldWsMapping', foreign_key: :field_id, inverse_of: :ticket_field
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  has_many :field_choice_ws_mappings, class_name: 'Helpdesk::FieldChoiceWsMapping', foreign_key: :field_id, dependent: :destroy, inverse_of: :helpdesk_ticket_field

  validates_associated :ticket_statuses, if: :status_field?
  validate :check_field_limit, on: :create, unless: :is_default_field?
  validate :ticket_source_choices, if: :source_field?
  validate :validate_label, on: [:create, :update]
  validate :trim_content_details, if: -> { field_type == "custom_content" }
  validate :restrict_default_field_state_update, on: :update, if: -> { is_default_field? && archived_field? }
  validate :check_nested_field_choice_limit, on: [:create, :update], if: -> { NESTED_FIELD.eql?(field_type) }
  validate :handle_planning_field, if: -> { ::Ticket::ApiTicketConstants::WORKLOAD_MANAGEMENT_FIELDS.include?(name) }

  accepts_nested_attributes_for :ticket_statuses, allow_destroy: true
  accepts_nested_attributes_for :picklist_values, allow_destroy: true
  accepts_nested_attributes_for :ws_field_mappings, allow_destroy: true
  accepts_nested_attributes_for :field_choice_ws_mappings, allow_destroy: true
  
  accepts_nested_attributes_for :nested_ticket_fields
  alias :nested_fields_attributes= :nested_ticket_fields_attributes=
  alias :nested_fields :nested_ticket_fields
  alias_attribute :title, :label

  before_validation :strip_label, :populate_choices, :clear_ticket_type_cache

  before_update :collect_deleted_choices_central, if: [:multi_select_field?]
  before_update :delete_nested_fields, if: [:deleted?, :nested_field?]
  before_update :restore_or_archive_nested_fields, if: -> { nested_field? && state_changed? }

  before_save :populate_label
  before_save :set_portal_edit
  before_save :sanitize_content_details, if: -> { field_type.eql?('custom_content') }
  before_save :set_default_state, if: -> { state.blank? }
  
  validates_presence_of :name
  validates_length_of :name, :label, :label_in_portal, maximum: ApiConstants::MAX_LENGTH_STRING

  handle_record_not_unique({index: "index_helpdesk_ticket_fields_on_account_id_and_name_ws",  message: { name: :taken }}, {index: "index_helpdesk_ticket_statuses_on_account_id_and_name", message: {base: I18n.t('status_name_validate_uniqueness_msg')}})

  after_commit :clear_ticket_sources_cache, :if => :source_field?
  after_commit :clear_ticket_picklist_value_from_cache, if: -> { Itil::ItilValidationHelper::DROP_FIELDS.include?(field_type) }
  after_commit :remove_complex_form_key
  after_commit :collect_nested_enabled_choices, on: :update, if: :create_nested_mapping?
  after_commit :collect_enabled_choices, on: :update, if: :create_choice_mapping?
  after_commit :clear_ticket_picklist_cache, if: :selectable_fields?
  after_commit :update_dependency

  after_commit :handle_archived_fields_for_tfs, if: -> { state == FIELD_STATES[:archived] && saved_change_to_state? }, on: :update

  after_commit :create_global_field_choice_mapping, on: :create, if: :create_global_choice_mapping?
  after_commit :push_nested_fields_to_central, on: :update, if: :nested_field?
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.safe_send(:format_api_name)) }

  scope :custom_fields, -> { where(["flexifield_def_entry_id is not null"]) }
  scope :all_custom_fields, -> { where(["flexifield_def_entry_id is not null or prefered_ff_col is not null"]) }
  scope :customer_visible, -> { where(visible_in_portal: true) }
  scope :mandatory_fields, -> { where("required = 1 or required_for_closure = 1") }
  
  DEFAULT_VISIBLE_FIELDS_FOR_SCOPE = ["default_requester", "default_subject", "default_description"].deep_freeze
  private_constant :DEFAULT_VISIBLE_FIELDS_FOR_SCOPE
  scope :visible_fields, -> { where(["field_type not in (?)", DEFAULT_VISIBLE_FIELDS_FOR_SCOPE]) }
  
  scope :customer_editable, -> { where(editable_in_portal: true) }
  scope :type_field, -> { where(name: "ticket_type") }
  scope :status_field, -> { where(name: "status") }
  scope :workspace_field, -> { where(name: "workspace_id") }
  scope :custom_content_fields, -> { where(field_type: "custom_content") }
  scope :all_lookup_fields, -> { where(["field_type IN ('custom_lookup','custom_multi_lookup')"]) }
  scope :custom_and_non_filterable_fields, -> { where("flexifield_def_entry_id is not null or field_type IN ('custom_text', 'custom_paragraph')") }
  scope :ticket_fields, -> { where(deleted: false, parent_id: nil).includes([:picklist_values, :flexifield_def_entry]).order(:position) }
  scope :active_ticket_fields, -> { where(deleted: false, parent_id: nil, state: FIELD_STATES[:active]).includes([:picklist_values, :flexifield_def_entry]).order(:position) }
  scope :ticket_fields_and_picklist_values, -> {
    where(deleted: false, parent_id: nil)
      .includes(picklist_values: :sub_picklist_values)
      .order(:position)
  }
  scope :ticket_fields_with_sections, -> {
    ticket_fields.includes(:section_fields, { sections: [:section_picklist_mappings, :section_fields], nested_ticket_fields: :flexifield_def_entry })
  }

  scope :reserved_sections, -> {
    joins(:sections).where(helpdesk_sections: { field_type: Helpdesk::Section::SECTION_TYPES[:ticket], label: Helpdesk::Section::RESERVED_LABELS })
  }

  scope :all_state_ticket_fields, -> { rewhere(state: [FIELD_STATES[:active], FIELD_STATES[:archived]]) }

  scope :active_fields, -> { where(state: FIELD_STATES[:active]) }

  scope :static_fields_by_strategy, -> { where(field_type: WorkspaceStrategies::Helpers::TicketField.fetch('static_fields')) }

  scope :ticket_fields_only_ws_position, -> (workspace_id = Workspace.primary_workspace_display_id) do
    joins(:ws_field_mappings).where(deleted: false, parent_id: nil, "helpdesk_ticket_field_ws_mapping.workspace_id" => workspace_id).order('helpdesk_ticket_field_ws_mapping.position')
  end

  scope :ticket_fields_ws_position, -> (workspace_id = Workspace.primary_workspace_display_id) do
    ticket_fields_only_ws_position(workspace_id).includes([:flexifield_def_entry, :nested_ticket_fields])
  end

  include Itil::FactoryReports::SchemaChangePublisher

  # Enumerator constant for mapping the CSS class name to the field type
  FIELD_CLASS = { 
    default_subject: { type: :default, dom_type: "text", form_field: "subject", visible_in_view_form: false },
    default_requester: { type: :default, dom_type: "requester", form_field: "email"  , visible_in_view_form: false },
    default_ticket_type: { type: :default, dom_type: "hidden"},
    default_status: { type: :default, dom_type: "dropdown"}, 
    default_priority: { type: :default, dom_type: "dropdown"},
    default_group: { type: :default, dom_type: "dropdown_blank", form_field: "group_id"},
    default_agent: { type: :default, dom_type: "dropdown_blank", form_field: "responder_id"},
    default_source: { type: :default, dom_type: "dropdown"},
    default_description: { type: :default, dom_type: "html_paragraph", form_field: "description_html", visible_in_view_form: false },
    default_urgency: { type: :default, dom_type: "dropdown"},
    default_impact: { type: :default, dom_type: "dropdown" },
    default_department: { type: :default, dom_type: "dropdown_blank", form_field: "department_id" },
    default_category: { type: :default, dom_type: "dropdown_blank"},
    default_planned_start_date: { type: :default, dom_type: "date" },
    default_planned_end_date: { type: :default, dom_type: "date" },
    default_planned_effort: { type: :default, dom_type: "text" },
    custom_text: { type: :custom, dom_type: "text"},
    custom_paragraph: { type: :custom, dom_type: "paragraph"},
    custom_checkbox: { type: :custom, dom_type: "checkbox"},
    custom_number: { type: :custom, dom_type: "number"},
    custom_date: { type: :custom, dom_type: "date"},
    custom_decimal: { type: :custom, dom_type: "decimal"},
    custom_dropdown: { type: :custom, dom_type: "dropdown_blank"},
    custom_content: { type: :custom, dom_type: "content"},
    nested_field: { type: :custom, dom_type: 'dropdown_blank' },
    custom_multi_select_dropdown: { type: :custom, dom_type: 'dropdown_blank' },
    custom_lookup: { type: :custom, dom_type: 'dropdown_blank' },
    custom_multi_lookup: { type: :custom, dom_type: 'dropdown_blank' },
    default_workspace: { type: :default, dom_type: 'dropdown', form_field: 'workspace_id', visible_in_view_form: false }
  }

  PORTAL_SORT_FIELDS = [:default_status, :default_priority]

  CUSTOMIZABLE_DEFAULT_FIELDS = %w(source status impact urgency priority).freeze
  CUSTOMIZABLE_DEFAULT_FIELD_CHOICES = %w(impact urgency priority).freeze

  FIELD_STATES = {
    inactive: 0,
    active: 1,
    archived: 2
  }

  default_scope { where(state: [FIELD_STATES[:active], FIELD_STATES[:archived]]) }

  class << self
    def visible_to_user?(field_name:, user: User.current)
      user.agent? || Account.current.ticket_fields_from_cache.find { |field| field.name.eql?(field_name) }.visible_in_portal?
    end

    def category_field
      find_by(field_type: Helpdesk::TicketField::DEFAULT_CATEGORY)
    end

    def is_type_visible?(account)
      $redis_others.get((Itil::RedisKeys::SHOW_TICKET_TYPE % {:account_id => account.id}))
    end

    def remove_ticket_type_visibility_key(account)
      $redis_others.del((Itil::RedisKeys::SHOW_TICKET_TYPE % {:account_id => account.id}))
    end

    def section_limit
      SECTION_LIMIT + reserved_sections.count
    end

    #AttachCIVisibility - Not writing migration for all accounts. If key exists, don't show Attach CI option.
    #If key doesn't exist, show Attach CI option to requester. 
    #In field templates, when hide attach CI is option is given by admin, delete the key.
    def is_attach_ci_visible?(account)
      #returns true if key does not exist, which means, attach CI should be shown.
      !$redis_others.exists((Itil::RedisKeys::DO_NOT_SHOW_ATTACH_CI % {:account_id => account.id}))
    end

    def remove_attach_ci_not_visible_key(account)
      #deletes existing key
     
      $redis_others.del((Itil::RedisKeys::DO_NOT_SHOW_ATTACH_CI % {:account_id => account.id}))
    end

    def add_attach_ci_not_visible_key(account)
      #adds new key which means attach ci option should not be shown to requester
      $redis_others.set((Itil::RedisKeys::DO_NOT_SHOW_ATTACH_CI % {:account_id => account.id}),true)
    end

    def create_urgency_impact_fields_for_ticket(account)
      TicketConstants::URGENCY_IMPACT.each do |field|
        created_field = account.active_ticket_fields.new(name: "#{field}", label: "#{field}".capitalize,
          label_in_portal: "#{field}".capitalize, description: "Ticket #{field}", state: 1, field_type: "default_#{field}",
          required: 0, visible_in_portal: 0, editable_in_portal: 0, required_for_closure: 0, default: 1)

        created_field.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        created_field.position = Helpdesk::TicketField.where(account_id: account.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).maximum(:position) + 1
        created_field.save

        Workspace::WsFormFieldHelper.create_workspace_field_mapping(created_field) unless created_field.errors.any?
      end
      account.clear_ticket_fields_from_cache
      Helpdesk::TicketField.new.clear_cache
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    def delete_from_filter(nested_drop_fields)
      Account.current.ticket_filters.each do |filter|
        con_arr = filter.data[:data_hash]
        unless  con_arr.blank?
          con_arr.delete_if do |condition|
            nested_drop_fields.include?(condition["condition"])
          end
          filter.query_hash = con_arr
          filter.save
        end
      end
    end

    def deactivate_widgets(ticket_field_names=nil)
      ticket_field_names ||=  name
      SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {category: ticket_field_names,
      module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket]})
    end

    def enable_portal_ci_search(account = Account.current)
      BaseRedis.set_key(Redis::RedisKeys.key(:portal_ci_search, account.id), true)
    end

    def disable_portal_ci_search(account)
      BaseRedis.remove_key(Redis::RedisKeys.key(:portal_ci_search, account.id))
    end

    def portal_ci_search_enabled?(account)
      BaseRedis.key_exists?(Redis::RedisKeys.key(:portal_ci_search, account.id))
    end

    def as_blueprint(options = {})
      ::Ticket::TicketFieldBlueprint.render_as_json(where(nil), options)
    end

    def portal_sort_fields(account = Account.current)
      account.ticket_fields_from_cache.select do |field|
        PORTAL_SORT_FIELDS.include?(field[:field_type].to_sym) and
        field[:visible_in_portal] == true
      end
    end

    def customised_labels_for_default_fields(context = Account.current)
      RequestStore.store[:ticket_default_field_labels] ||= begin
        context.ticket_fields_from_cache.each_with_object({}) do |field, result|
          result[field.name.to_sym] = I18n.t("ticket_fields.fields.#{field.label.downcase}", default: field.label) if field.custom_label?
        end
      end
    end

    [:custom_dropdown, :custom_text, :custom_checkbox, :custom_date].each do |field_type|
      define_method "#{field_type}_fields" do
        where(field_type: field_type)
      end
    end

    [:action, :event].each do |type|
      define_method "#{type}_fields" do
        where("(helpdesk_ticket_fields.default is false and field_type != 'custom_date') or prefered_ff_col is not null")
      end
    end

    def nested_fields
      where(field_type: 'nested_field')
    end

    def nested_and_dropdown_fields
      where("(field_type = 'nested_field' or field_type='custom_dropdown')")
    end
  end

  def tfs_field_name
    # For custom fields, name has account id appended. So removing the account id from the name
    if default?
      name.eql?('group') ? 'group_id' : name
    else
      ::Ticket::ApiTicketHelper.display_name(name)
    end
  end

  def serialized_ticket_field?
    (flexifield_def_entry_id || Import::CustomField::NON_SERIALIZED_PARAGRAPH_FIELDS.include?(prefered_ff_col)) ? false : true
  end

  def create_choice_mapping?
    (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_i) && (field_type.eql?('custom_dropdown') || multi_select_field? || status_field? || ticket_type_field?)
  end

  def create_global_choice_mapping?
    global_field? && Workspace.current.try(:global_workspace?) && (field_type.eql?('custom_dropdown') || multi_select_field? || status_field? || like_nested_field?)
  end

  def text_para_db_column
    serialized_ticket_field? ? "#{dom_type}_blob" : prefered_ff_col
  end

  def custom_translatable?
    !default?
  end

  def customizable_dropdown_field?
    CUSTOMIZABLE_DEFAULT_FIELD_CHOICES.include?(field_name)
  end

  def delete_from_ticket_filter
    if is_dropdown_or_nested_field?
      field_names = ["flexifields.#{flexifield_def_entry.flexifield_name}"]
      self.nested_ticket_fields.includes(:flexifield_def_entry).each do |nf| 
        field_names << "flexifields.#{nf.flexifield_def_entry.flexifield_name}"
      end if nested_field? 
      self.class.delete_from_filter field_names
    end
  end
  
  def is_dropdown_or_nested_field?
    field_type.to_sym == :custom_dropdown || nested_field?
  end
  
  def dom_type
    @dom_type || 
    (field_type.eql?("default_ticket_type") && Helpdesk::TicketField.is_type_visible?(self.account) ? "dropdown" : 
      Helpdesk::TicketField::FIELD_CLASS[field_type.to_sym][:dom_type])
  end

  def field_name
    FIELD_CLASS[field_type.to_sym][:form_field] || name
  end
  
  def visible_in_view_form?
    view = FIELD_CLASS[field_type.to_sym][:visible_in_view_form]
    ( view.nil? || view )
  end
  
  def is_default_field?
    (FIELD_CLASS[field_type.to_sym][:type] === :default)
  end
  alias_method :default_field?, :is_default_field?

  def default_field_choices
    return {} unless  customizable_dropdown_field?
    field_name = field_type.split('_').last
    default_choices = TicketConstants.const_get("#{field_name.upcase}_NAMES_BY_KEY")
    default_choices.each_with_object({}) do |(key, choice), hsh|
      hsh[key] = I18n.t(choice)
    end
  end

  def nested_field?
    field_type.to_sym == :nested_field
  end

  # Used by API V2
  def formatted_nested_choices
    (category_field? ? account.category_field_choices([:sub_picklist_values]) : level1_choices).collect do |c|
      [c.value, c.sub_picklist_values.collect do |c|
        [c.value, c.item_picklist_values.collect { |c| c.value } ]
      end.to_h]
    end.to_h
  end

  def translated_label_in_portal
    return CustomTranslate.by_strategy("ticket_fields.fields.#{translation_key}", default: label_in_portal) if default?
    CustomTranslate.label(label_in_portal)
  end

  def translation_key
    case label_in_portal.downcase
    when 'search a requester'
      'requester'
    when 'requester'
      'requester_field'
    when 'issue related to'
      'issue_related_to'
    else
      label_in_portal.downcase
    end
  end

  def translated_label
    field_label_key = field_type.eql?('default_department') ? msp_content('department') : label.downcase
    return CustomTranslate.by_strategy("ticket_fields.fields.#{field_label_key}", default: label) if default?
    CustomTranslate.label(label)
  end

  def translated_choices(ticket = nil, admin_pg = false, requester_choices = false, workspace: account)
    case field_type
    when "custom_dropdown" then
      if(admin_pg)
        level1_choices.collect { |c| [c.value, CustomTranslate.label(c.value), c.id, c.display_id] }
      else
        level1_choices.collect { |c| [c.value, CustomTranslate.label(c.value)] }
      end
    when "custom_multi_select_dropdown" then
      if admin_pg
        level1_choices.collect { |c| [c.display_id, CustomTranslate.label(c.value), c.value] }
      else
        level1_choices.collect { |c| [c.value, CustomTranslate.label(c.value)] }
      end
    when NESTED_FIELD then
      level1_choices.collect { |c| [c.value, CustomTranslate.label(c.value)] }
    when DEFAULT_CATEGORY then
      account.category_picklist_values.collect { |c| [c.value, CustomTranslate.label(c.value)] }
    else
      choices(ticket, admin_pg, requester_choices, workspace: workspace)
    end
  end

  def translated_choices_mobile(ticket = nil, admin_pg = false)
    case field_type
    when "custom_dropdown" then
      if(admin_pg)
        level1_choices.collect { |c| [CustomTranslate.label(c.value), c.value, c.id, c.display_id] }
      else
        level1_choices.collect { |c| [CustomTranslate.label(c.value), c.value] }
      end
    when "custom_multi_select_dropdown" then
      if admin_pg
        level1_choices.collect { |c| [c.display_id, CustomTranslate.label(c.value), c.value] }
      else
        level1_choices.collect { |c| [CustomTranslate.label(c.value), c.display_id] }
      end
    when NESTED_FIELD then
      level1_choices.collect { |c| [CustomTranslate.label(c.value), c.value] }
    when DEFAULT_CATEGORY then
      account.category_picklist_values.collect { |c| [CustomTranslate.label(c.value), c.value] }
    when "default_source" then
      alert = TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]
      firehydrant = TicketConstants::SOURCE_KEYS_BY_TOKEN[:firehydrant]
      admin_pg ? account.translated_ticket_sources : Helpdesk::TicketSource.active_sources_key_by_name.except!(alert, firehydrant).invert.to_a
    when "default_workspace" then
      WorkspaceBlueprint.render_as_hash(Account.current.ws_logo_from_cache.values, view: :workspace_logo_meta)
    else
      choices(ticket, admin_pg)
    end
  end

  def choices(ticket = nil, admin_pg = false, requester_choices = false, workspace: Workspace.current)
     case field_type
       when 'custom_dropdown' then
          custom_dropdown_choices(admin_pg)
      when 'custom_multi_select_dropdown' then
        multi_dropdown_choices(admin_pg)
      when "default_urgency", "default_impact", "default_priority" then
        fetch_customized_choices(requester_choices)
       when "default_source" then
          admin_pg ? account.translated_ticket_sources : Helpdesk::TicketSource.active_sources_key_by_name.invert.to_a
       when "default_status" then
         Helpdesk::TicketStatus.statuses_from_cache(account)
       when 'default_group' then
        workspace ||= account
        ws = workspace_for_field(:groups, workspace)
        safe_send("#{field_type}_choices", admin_pg, ticket, bound_context(ws))
       when 'default_agent' then
        workspace ||= account
        ws = WorkspaceStrategies::Helpers::TicketField.fetch(:workspace_for_agent_field, workspace)
        safe_send("#{field_type}_choices", admin_pg, ticket, bound_context(ws))
       when "default_ticket_type", "default_department" then
        safe_send("#{field_type}_choices", admin_pg, ticket)
       when NESTED_FIELD then
         level1_choices.collect { |c| [c.value, c.value] }
       when DEFAULT_CATEGORY then
         account.category_field_choices.collect { |c| [c.value, c.value] }
       else
         []
     end
  end

  def choices_hash(translation = false, workspace: Workspace.current)
    case field_type
    when 'default_source' then
      Helpdesk::TicketSource.active_sources_key_by_name(account)
    when 'default_status' then
      Helpdesk::TicketStatus.status_names_from_cache(account).to_h
    when 'default_ticket_type' then
      Workspace.ticket_types(workspace).each_with_object({}) { |c, hash| hash[c.value] = c.value }
    when 'default_agent' then
      workspace ||= account
      bound_context(workspace).all_agents_from_cache.each_with_object({}) { |c, hash| hash[c.user.id] = c.user.deactivated_name }
    when 'default_group' then
      groups = WorkspaceStrategies::Scoper::Base.new(mod: :groups_from_cache, workspace: Workspace.current.try(:global_workspace?) ? nil : workspace ).call
      groups.each_with_object({}) { |c, hash| hash[c.id] = CGI.unescapeHTML(c.name) }
    when 'default_urgency', 'default_impact', 'default_priority' then
      TicketConstants.safe_send("#{field_name}_list")
    else
      picklist_val_choices_hash(translation)
    end
  end

  def picklist_val_choices_hash(translation = false)
    case field_type
    when 'custom_dropdown', 'custom_multi_select_dropdown', NESTED_FIELD then
      field_key = field_type.eql?('custom_multi_select_dropdown') ? 'display_id' : 'value'
      level1_choices.each_with_object({}) { |c, hash| hash[c.safe_send(field_key)] = translation ? c.translated_value : c.value }
    when 'default_category' then
      account.category_field_choices.each_with_object({}) { |c, hash| hash[c.value] = translation ? c.translated_value : c.value }
    else
      {}
    end
  end

  def api_choices(apply_user_scope: false, **options)
    Ticket::TicketField::ApiChoices.new(self, apply_user_scope, options).safe_send(field_type)
  end

  def nested_choices_hash
    picklist_vals = category_field? ? account.category_field_choices([:sub_picklist_values]) : level1_choices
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

  def nested_choices
    picklist_values = category_field? ? account.category_field_choices([:sub_picklist_values]) : level1_choices
    picklist_values.collect do |c|
      [c.value, c.value, c.sub_picklist_values.collect { |sub_c|
        [sub_c.value, sub_c.value, sub_c.item_picklist_values.collect { |i_c| [i_c.value, i_c.value] } ] }
      ]
    end
  end

  def choices_count
    like_nested_field? ? nested_choices_count : choices.count
  end

  def nested_choices_count
    picklist_values = category_field? ? account.category_field_choices([:sub_picklist_values]) : level1_choices
    picklist_values.inject(0) do |count, level1|
      count += 1
      level1.sub_picklist_values.inject(count) do |count, level2|
        count + level2.item_picklist_values.count + 1
      end
    end
  end

  def nested_choice_hash_by_level(level_id = 1)
    choices_by_level = nested_choices_hash
    (level_id - 1).times do
      inner_level_choices = choices_by_level.each_with_object([]) do |value, arr|
        value[:nested_options].each do |ch_hsh|
          arr << ch_hsh.merge!(parent_choice_display_id: value[:display_id])
        end
      end
      choices_by_level = inner_level_choices
    end
    choices_by_level
  end

  def picklist_values_by_display_id
    case field_type
    when CUSTOM_DROPDOWN, NESTED_FIELD then
      level1_choices.collect { |c| [c.value, c.display_id] }
    else
      choices
    end
  end

  def push_nested_fields_to_central
    nested_ticket_fields.each do |nested_tkt_fld|
      nested_tkt_fld.sync_field_to_central
    end
  end

  def translated_nested_choices
    picklist_values = category_field? ? account.category_field_choices([:sub_picklist_values]) : level1_choices
    picklist_values.collect do |c|
      [c.value, CustomTranslate.label(c.value), c.sub_picklist_values.collect do |sub_c|
        [sub_c.value, CustomTranslate.label(sub_c.value), sub_c.item_picklist_values.collect do |i_c|
          [i_c.value, CustomTranslate.label(i_c.value), i_c.display_id] end, sub_c.display_id ]
        end, c.display_id
      ]
    end
  end

  def translated_nested_choices_mobile
    picklist_values = category_field? ? account.category_field_choices([:sub_picklist_values]) : level1_choices
    picklist_values.collect do |c|
      [CustomTranslate.label(c.value), c.value, c.sub_picklist_values.collect do |sub_c|
        [CustomTranslate.label(sub_c.value), sub_c.value, sub_c.item_picklist_values.collect do |i_c|
          [CustomTranslate.label(i_c.value), i_c.value] end ]
        end
      ]
    end
  end

  def handle_archived_fields_for_tfs
    return unless [ CUSTOM_DROPDOWN, NESTED_FIELD ].include?(field_type)

    # Incase of nested fields, remove all the nested fields from the config
    archived_field_names = nested_field? ? nested_fields.map(&:tfs_field_name) : []
    archived_field_names << tfs_field_name
    tfs_config = ::Config.ml_tfs

    # Remove from trained_data if the name matches archived_field_name
    tfs_config.config[:trained_data]&.delete_if do |field|
      archived_field_names.include?(field["name"])
    end

    # Remove from fields if the name matches archived_field_name
    tfs_config.config[:fields]&.delete_if do |field|
      archived_field_names.include?(field)
    end

    tfs_config.save
  end

  def dropdown_choices_with_name
    level1_choices.collect { |c| [c.value, c.value] }
  end

  def nested_choices_with_special_case(special_cases = [], t_flag = false)
    special_cases = prepare_special_cases(special_cases)
    picklist_vals = determine_picklist_values

    (special_cases + picklist_vals).collect do |choice|
      process_choice_with_subcategories(choice, special_cases, t_flag)
    end
  end

  def html_unescaped_src_choices(sel_value=nil)
    src_arr = []
    sel_visibility = true
    account.translated_ticket_sources.each do |src|
     if src[:visible]
       src_arr << [CGI.unescapeHTML(src[:name]), src[:choice_id]]
     elsif src[:choice_id] == sel_value
       sel_visibility = src[:visible]
       src_arr << [CGI.unescapeHTML(src[:name]),src[:choice_id]]
     end
    end
    return { choices: src_arr, active: sel_visibility }
  end

  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def html_unescaped_choices(ticket = nil, choice = nil, workspace: Workspace.current, in_support_portal: false)
    case field_type
       when "custom_dropdown" then
         ws_picklist_values(workspace).collect { |c| [CGI.unescapeHTML(CustomTranslate.label(c.value)), c.value, {"data-id" => c.id}, {"data-display-id" => c.display_id}] }
       when "custom_multi_select_dropdown" then
         ws_picklist_values(workspace).collect { |c| [CGI.unescapeHTML(CustomTranslate.label(c.value)), c.display_id, { 'data-id' => c.display_id }] }
       when "default_urgency", "default_impact", "default_priority" then
          choice = 'agent_choices' unless choice == 'requester_choices'
          TicketConstants.ticket_customizable_choices(choice, field_type.split('_').last).collect { |c| [CGI.unescapeHTML(c[0]), c[1]] }
       when "default_source" then
         account.translated_ticket_sources.each_with_object([]) { |src,src_arr|
           src_arr << [CGI.unescapeHTML(src[:name]), src[:choice_id]] if src[:visible]
         }
       when "default_status" then
         Helpdesk::TicketStatus.statuses_from_cache(account).collect { |c| [CGI.unescapeHTML(c[0]), c[1]] }
       when "default_ticket_type" then
        Workspace.ticket_types(workspace || ticket.try(:workspace)).collect do |c|
          [
            CGI.unescapeHTML(I18n.t("ticket.#{c.value.parameterize.underscore}")),
            c.value,
            {"data-id" => c.id}
          ]
        end
       when "default_agent" then
        return group_agents(ticket)
       when "default_group" then
        current_context = workspace.presence || ticket.try(:workspace) || account
        groups = WorkspaceStrategies::Scoper::Base.new(mod: :groups_from_cache, workspace: Workspace.current.try(:global_workspace?) ? nil : workspace ).call
        groups.collect { |c| [CGI.unescapeHTML(c.name), c.id] }
       when NESTED_FIELD then
         level1_choices.collect { |c| [CGI.unescapeHTML(CustomTranslate.label(c.value)), c.value, {"data-display-id" => c.display_id}] }
       when "default_department"
         obj = (ticket && ticket.requester && (User.current && !User.current.agent?)) ? ticket.actual_requester : (account.features_included?(:department_search) ? nil : account)
         obj.nil? ? [] : obj.departments.collect { |e| [CGI.unescapeHTML(e.name), e.id] }
       when "default_category" then 
         account.category_field_choices.collect { |c| [CGI.unescapeHTML(CustomTranslate.label(c.value)), c.value, {"data-display-id" => c.display_id}] }
       when 'default_workspace' then
          (choice == 'requester_choices') ? Workspace.dropdown_choices_by_privilege([], true, false, true, restrict_to_portal: in_support_portal) : Workspace.dropdown_choices_by_privilege([], true, restrict_to_portal: in_support_portal)
       else
         []
     end
  end
  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity

  def all_status_choices(disp_col_name=nil)
    disp_col_name = disp_col_name.nil? ? "customer_display_name" : "name"
    self.account.ticket_status_values_from_cache.collect{|st| 
      [Helpdesk::TicketStatus.translate_status_name(st, disp_col_name), st.status_id]
    }
  end

  def visible_status_choices(disp_col_name=nil)
    disp_col_name = disp_col_name.nil? ? "customer_display_name" : "name"
    self.account.ticket_status_values_from_cache.each_with_object([]) {|st, ret| 
      ret << [CGI.unescapeHTML(Helpdesk::TicketStatus.translate_status_name(st,disp_col_name)), st.status_id] unless st.deleted?
    }
  end

  def nested_levels
    nested_ticket_fields.map{ |l| 
      { 
        id: l.id, 
        label: (is_default_field? ? I18n.t("ticket_fields.fields.#{l.name}") : l.label),
        label_in_portal: ( (l.label_in_portal.present? && is_default_field?) ? 
          I18n.t("ticket_fields.fields.#{l.label_in_portal.downcase}", default: l.label_in_portal) : 
          l.label_in_portal), 
        name: l.name, 
        level: l.level, 
        field_type: "nested_child",
        prefered_ff_col: l.prefered_ff_col,
        global_field?: l.global_field?
      } 
    } if ALL_NESTED_FIELDS.include?(field_type)
  end

  def translated_nested_levels
    nested_ticket_fields.map{ |l| 
      { 
        id: l.id, 
        label: (is_default_field? ? I18n.t("ticket_fields.fields.#{l.name}") : CustomTranslate.label(l.label)),
        label_in_portal: ( l.label_in_portal.present? ? ( is_default_field? ?
          I18n.t("ticket_fields.fields.#{l.label_in_portal.downcase}", default: l.label_in_portal) :
          CustomTranslate.label(l.label_in_portal) ) : l.label_in_portal ),
        name: l.name, level: l.level, field_type: "nested_child" 
      } 
    } if ALL_NESTED_FIELDS.include?(field_type)
  end

  def like_nested_field? 
     ALL_NESTED_FIELDS.include?(self.field_type)
  end
  alias_method :dependent_field?, :like_nested_field?

  def levels
    nested_ticket_fields.map{ |l| { :id => l.id, :label => (is_default_field? ? I18n.t("ticket_fields.fields.#{l.name}") : CustomTranslate.label(l.label)),
     :label_in_portal => CustomTranslate.label(l.label_in_portal), :description => l.description, :level => l.level, :position => 1,
      :type => "dropdown" } } if ALL_NESTED_FIELDS.include?(field_type)
  end

  def level_three_present
    (nested_ticket_fields.last.level == 3) if ALL_NESTED_FIELDS.include?(field_type)
  end
  
  def to_xml(options = {})
    options[:indent] ||= 2
    xml = options[:builder] ||= ::Builder::XmlMarkup.new(:indent => options[:indent])
    xml.instruct! unless options[:skip_instruct]
    super(:builder => xml, :skip_instruct => true,:except => [:account_id,:import_id], :root => 'helpdesk_ticket_field') do |xml|
      if field_type == NESTED_FIELD
        xml.nested_ticket_fields do
          nested_ticket_fields.each do |nested_ticket_field|
            xml.nested_ticket_field do
              xml.tag!("id",nested_ticket_field.id)
              xml.tag!("name",nested_ticket_field.name)
              xml.tag!("label",nested_ticket_field.label)
              xml.tag!("label_in_portal",nested_ticket_field.label_in_portal)
              xml.tag!("level",nested_ticket_field.level)
            end
          end
        end
        xml.choices do
          picklist_values.each do |picklist_value|
            xml.option do
              xml.tag!("id",picklist_value.id)
              xml.tag!("value",picklist_value.value)
              to_xml_nested_fields(xml, picklist_value)
            end
          end
        end
      else
        xml.choices do
          choices.each do |k,v|  
            if v != "0"
              xml.option do
                xml.tag!("id",k)
                xml.tag!("value",v)
              end
            end
          end
        end
      end
    end
  end

  #Use as_json instead of to_json for future support Rails3 refer:(http://jonathanjulian.com/2010/04/rails-to_json-or-as_json/)
  def as_json(options={})
    options[:include] = [:nested_ticket_fields]
    options[:except] = [:account_id]
    options[:methods] = [:choices]
    options[:methods] = [:nested_choices] if field_type == NESTED_FIELD
    super options
  end

  def to_xml_nested_fields(xml, picklist_value)
    return if picklist_value.sub_picklist_values.empty?
    
    xml.choices do
      picklist_value.sub_picklist_values.each do |sub_picklist_value|
        xml.option do
          xml.tag!("id",sub_picklist_value.id)
          xml.tag!("value",sub_picklist_value.value)
          to_xml_nested_fields(xml, sub_picklist_value)
        end
      end
    end
  end

  # used in support/requester partial
  def company_cc_in_portal?
    field_options.fetch("portalcc") && field_options.fetch("portalcc_to").eql?("company")
  end

  def all_cc_in_portal?
    field_options.fetch("portalcc") && field_options.fetch("portalcc_to").eql?("all")
  end

  def portal_cc_field?
    field_options.fetch("portalcc")
  end

   def section_field?
    field_options.blank? ? false : field_options.symbolize_keys.fetch(:section, false)
  end

  def multi_select_field?
    field_type.eql?('custom_multi_select_dropdown')
  end

  def selectable_fields?
    multi_select_field? || field_type.eql?(CUSTOM_DROPDOWN) || field_type.eql?(NESTED_FIELD)
  end

  def all_multi_select_field?
    multi_lookup_field? || multi_select_field?
  end

  def custom_lookup_field?
    field_type.eql?('custom_lookup')
  end

  def lookup_field?
    custom_lookup_field?
  end

  def multi_lookup_field?
    field_type == CUSTOM_MULTI_LOOKUP
  end

  def all_lookup_field?
     lookup_field? || multi_lookup_field?
  end

  def text_field?
    field_type.eql?('custom_text')
  end

  def data_source
    return unless all_lookup_field?
    datasource = field_options.dig('data_source')
    (Account.current.ticket_custom_lookup? && datasource.to_s.starts_with?('bo_')) ? datasource : datasource.to_i
  end

  def get_resource_field_name
    WorkspaceStrategies::Helpers::Analytics.fetch('workspace_field_label')
  end

  def bo_lookup?
    all_lookup_field? && data_source&.to_s.starts_with?('bo_')
  end

  def bo_id
    return unless Account.current.ticket_custom_lookup? || bo_lookup?
    field_options.dig('bo_id')
  end

  # return all ticket field names in custom object lookup conditions
  def lookup_condition_fields
    return [] unless bo_lookup? && field_options['conditions'].present?
    field_options['conditions'].each_with_object([]) { |condition, f_names| f_names << condition['value'] if condition['parent_value']&.eql?('ticket_fields') }
  end

  def data_source_label
    bo_lookup? ? data_source : DATA_SOURCES_TOKEN_BY_KEY[data_source]&.to_s
  end

  def user_data_source?
    USER_LOOKUP_DATASOURCES.include?(data_source)
  end
  alias_method :user_lookup_field?, :user_data_source?

  def lookup_location_field?
    data_source_label.eql?('locations')
  end

  def matches_lookup_source?(field_name)
    data_source_label.eql?(field_name)
  end

  def all_lookup_location_field?
    all_lookup_field? && lookup_location_field?
  end

  def custom_label?
    CUSTOMIZABLE_DEFAULT_FIELDS.include?(name)
  end

  def content_field?
    field_type.eql?('custom_content')
  end

  def rollback_section_in_field_options
    self.field_options["section"] = false
    self.save
  end

  def section_dropdown?
    ["custom_dropdown"].tap { |f| f.push("default_ticket_type") if Account.current.features_included?(:major_incident) }.include?(field_type)
  end

  def has_sections?
    field_options.blank? ? false : field_options.symbolize_keys.fetch(:section_present, false)
  end

  def has_sections_feature?
    Account.current.features_included?(:dynamic_sections)
  end

  def has_section?
    section_dropdown? && has_sections? && has_sections_feature?
  end

  def category_field?
    self.field_type == DEFAULT_CATEGORY
  end

  def date_only?
    field_options.blank? ? false : field_options.symbolize_keys.fetch(:date_only, false)
  end

  # Using flexifield_def_entry&.flexifield_name || prefered_ff_col will have post deletion issues.
  def column_name
    flexifield_def_entry&.flexifield_name
  end

  def prefered_col_name
    flexifield_def_entry&.flexifield_name || prefered_ff_col
  end

  def field_type_name
    (flexifield_def_entry&.flexifield_coltype || field_type)&.sub('custom_', '')
  end

  def check_field_limit
    if Import::CustomField::NON_FLEXI_LIMITS.key?(field_type.to_sym) || global_field_preferred_col?
      field_types = if Import::CustomField::MULTISELECT_TYPES.include?(field_type)
        Import::CustomField::MULTISELECT_TYPES
      elsif Import::CustomField::DROPDOWN_TYPES.include?(field_type)
        Import::CustomField::DROPDOWN_TYPES
      else
        field_type
      end
      field_cond = ["workspace_id = ? AND field_type IN (?)", workspace_id, field_types]
      nested_fields = (Import::CustomField::DROPDOWN_TYPES.include?(field_type) && global_field_preferred_col?) ? Account.current.nested_ticket_fields.where(workspace_id: workspace_id).map(&:prefered_ff_col) : []
      tkt_fields = Account.current.all_ticket_fields.where(field_cond)
      all_fields = field_type.eql?('custom_content') ? tkt_fields : tkt_fields.map(&:prefered_ff_col) | nested_fields
      errors.add(:base, I18n.t('itil.field_templates.limit_reached')) if all_fields.size >= field_type_limit
      return if content_field?
      vir_col_names = virtual_columns
      compute_next_prefix_col(all_fields, vir_col_names)
    else
      type = [:nested_field, :custom_dropdown].include?(field_type.to_sym) ? 'text' : dom_type
      field_hash = {}
      total_columns = flexifield_columns_new_limit? ? Import::CustomField::FLEXIFIELDS_COLUMNS_SPECIAL_LIMITS[field_col_type.to_sym] : Import::CustomField::FIELD_COLUMN_MAPPING[type][1]
      col_name = (total_columns - used_columns(field_hash, type) ).first
      errors.add(:base, field_hash[:deleted] ? I18n.t('itil.field_templates.shortly_available') :
                                      I18n.t('itil.field_templates.limit_reached')) if col_name.blank?
      flexifield_def_entry.flexifield_name = col_name if col_name.present?
    end
  end

  def used_columns(field_hash, dom_type)
    where_cond, join_type = where_cond_join_type_for_field_limits(dom_type)
    joins_cond = "#{join_type} JOIN flexifield_def_entries AS ff ON ff.account_id = helpdesk_ticket_fields.account_id AND ff.id = helpdesk_ticket_fields.flexifield_def_entry_id"
    Workspace.current.all_ticket_fields.includes(:nested_ticket_fields).joins(joins_cond).where(where_cond).inject([]) do |result, field|
      col_name = field.column_name.presence || field.prefered_ff_col
      col_name = field.vir_to_ffs_col(col_name) if field.non_filterable_field?
      result << col_name
      field_hash[:deleted] = true if field.deleted?
      if field.field_type.to_sym.eql?(:nested_field)
        result << field.nested_ticket_fields.collect { |nf| nf.flexifield_def_entry.flexifield_name }
        field_hash[:deleted] = true if field.nested_ticket_fields.map(&:deleted).include?(true)
      end
      used_nested_fields(field, field_hash, result) if field.field_type.to_sym.eql?(:nested_field)
      result.flatten.compact.uniq
    end || []
  end

  [:text, :paragraph].each do |fld_type|
    # individual methods for both old/new accounts - non_filterable_text_field?, non_filterable_paragraph_field?
    # writes enabled non-filterable fields
    define_method "non_filterable_#{fld_type}_field?" do
      field_type.eql?("custom_#{fld_type}")
    end
  end

  # common method to find non_filterable_field with old limits
  def non_filterable_field?
    non_filterable_text_field? || non_filterable_paragraph_field?
  end

  def flexifield_columns_new_limit?
    Import::CustomField::FLEXIFIELDS_COLUMNS_SPECIAL_LIMITS.key?(field_col_type.to_sym)
  end

  def mini_para_field?
    # TODO remove prefered_ff_col nil check after new_non_filterable_field_limit GA
    non_filterable_paragraph_field? && prefered_ff_col && !prefered_ff_col.match(/^cpf_(0[1-9]|10)$/)
  end

  # For analytics handling.
  # paragraph field - cpf_01 to ff_text01 and text field - ffs_01 to ctf_01
  def field_column_name
    col_name = column_name.presence || prefered_ff_col
    col_name = vir_to_ffs_col(col_name) if non_filterable_paragraph_field?
    col_name
  end

  def field_col_type
    %w(dropdown dropdown_blank).include?(dom_type) ? 'dropdown' : dom_type
  end

  def vir_to_ffs_col(col_name)
    col_name.gsub(Import::CustomField::NON_FF_VIR_COL_PREFIX[dom_type.to_sym], Import::CustomField::NON_FF_OLD_COL_PREFIX[dom_type.to_sym])
  end

  def trim_content_details
    field_options.stringify_keys!
    desc = Nokogiri::HTML(CGI.unescapeHTML(field_options["content_details"])).text
    errors.add(:base, I18n.t("itil.field_templates.desc_content_limit")) if desc.length > 1999
  end

  def sanitize_content_details
    field_options['content_details'] = RailsFullSanitizer.sanitize(field_options['content_details']) if field_options.dig('content_details')
  end

  def schedule_field_reset_job
    SidekiqWorker.enqueue(Ticket::UpdateTicketFieldValuesSidekiq, {custom_field_ids: @delete_column_array, workspace_id: Workspace.current.try(:display_id) })
  end
  
  #NOTE: Added for Ticket Custom Reports -  Returns with special case in [picklist_id,picklist_value] format
  def nested_choices_for_reports special_cases = []
    special_cases = special_cases.collect{ |default| Helpdesk::PicklistValue.new(:value => "0" ,:id => default[0]) }
    picklist_vals = category_field? ? account.category_picklist_values.includes(:sub_picklist_values) : picklist_values
    (special_cases + picklist_vals).collect do |c|
      [c.id || "0", c.value, (special_cases + c.sub_picklist_values).collect { |sub_c|
            [sub_c.id || "0", sub_c.value, (special_cases + sub_c.item_picklist_values).collect { |i_c| [i_c.id || "0", i_c.value] } ] }
      ]
    end
  end

  def trigger_sb_pre_delete
    return if (non_filterable_field? && column_name.blank?) || Sandbox::ModelConstants::NON_FLEXI_FIELD_TYPES.include?(field_type)
    @delete_column_array = [id]
    # self.nested_ticket_fields.each do |nf|
    #   @delete_column_array << nf.flexifield_def_entry.id
    # end
  end

  def trigger_sb_post_delete
    trigger_sb_central_changes
    clear_cache
    clear_ms_ticket_fields_cache
    schedule_field_reset_job
    self.class.deactivate_widgets if Account.current.custom_dashboard_enabled?
    update_version_timestamp
  end

  def trigger_sb_post_create
    create_global_field_choice_mapping
    trigger_sb_central_changes
    publish_to_factory_reports
    clear_cache
    clear_ms_ticket_fields_cache
    update_version_timestamp
  end

  def trigger_sb_post_update(deleted_choices = nil)
    populate_deleted_choices(deleted_choices)
    trigger_sb_central_changes
    publish_to_factory_reports
    clear_cache
    clear_ms_ticket_fields_cache
    update_version_timestamp
  end
  
  def source_field?
    field_type.eql?("default_source".freeze)
  end

  def workspace_field?
    field_type.eql?("default_workspace".freeze)
  end

  def export_name
    is_default_field? ? name : trim_name(name)
  end

  def module_name
    :ticket
  end

  def fetch_type
    field_type_mapping = {
      'nested_field' => 'dropdown',
      'custom_date_time' => 'date'
    }
    field_type_mapping[field_type] || field_type.gsub('custom_', '')
  end

  def visible_to_agents?
    field_options&.fetch('visible_to_agents', nil)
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

  def requester?
    field_type.eql?('default_requester')
  end

  def get_label_name(field, _module_type = nil)
    return CGI.unescapeHTML(field.label) unless field.is_default_field?
    return I18n.t("ticket_fields.fields.#{field.label.downcase}", default: field.label) if field.custom_label?

    # separated out for cleanup of legacy msp changes later
    return I18n.t("ticket_fields.fields.#{msp_content('department')}") if msp_enabled? && field.field_type.eql?("default_department".freeze)

    label_by_strategy
  end

  def label_by_strategy
    CustomTranslate.by_strategy("ticket_fields.fields.#{name}")
  end

    def user_label
      User.current.agent? ? translated_label : translated_label_in_portal
    end

    def workspace
      Workspace.current_workspace(workspace_id)
    end

  def global_field_preferred_col?
    workspace.try(:global_workspace?) && Import::CustomField::GLOBAL_FIELD_COLUMNS.key?(field_type.to_sym)
  end

  def global_field?
    workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def status_field?
    field_type.eql?("default_status")
  end

  def ticket_type_field?
    field_type.eql?("default_ticket_type")
  end

  def create_nested_mapping?
    like_nested_field? && global_field?
  end

  def archived_field?
    state == FIELD_STATES[:archived]
  end

  def level1_choices
    Account.current.cache_ticket_picklists? ? Account.current.ticket_picklist_data_from_cache.fetch(cached_picklist_key, []) : picklist_values
  end

  def cached_picklist_key
    "#{id}_#{Helpdesk::TicketField.name}"
  end

  def fetch_deleted_object(options)
    return self.class.where(id: options[:central_properties][:id]).rewhere(state: Helpdesk::TicketField::FIELD_STATES[:inactive]).first
  end

  def self.new_ticket_workspace
    unless Account.current.multiple_portals_itsm_enabled?
      return show_ws_field? ? Workspace.mode_based_workspace_id : Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    end

    if !show_ws_field? || (show_ws_field? && Portal.current_or_main.only_one_ws_mapped?)
      Portal.current_or_main.first_mapped_ws_id
    else
      Workspace.mode_based_workspace_id
    end
  end

  def self.show_ws_field?
    workspace_field = Helpdesk::TicketField.find_by(name: 'workspace_id')
    return false unless workspace_field
    workspace_field.visible_in_portal && workspace_field.editable_in_portal
  end

  def im_visibility
    section_field? ? false : true
  end

  def im_required
    field_with_choices? ? true : false
  end

  def im_parent
    section_parent_field
  end

  def update_dependency
    section_parent_field&.populate_configuration
  end

  def section_parent_field
    section_fields&.first&.section&.ticket_parent_field if section_field?
  end

  def self.trigger_post_signup_callbacks
    send(:push_fields_to_central)
  end

  protected

    def ticket_source_choices #Added to display duplicate name errors in Frontend
      processed = []
      @choices.each { |choice_hash|
        choice_name = choice_hash.symbolize_keys[:name].downcase
        if processed.include?(choice_name)
          self.errors.add(:base,I18n.t('source_name_uniqueness')) and return false
        else 
          processed << choice_name
        end
      }
    end

    def group_agents(ticket, workspace: Workspace.current) # this method is used for mobile too
      if ticket && ticket.group_id
        agent_list = account.users.where(agent_groups: {group_id: ticket.group_id})
          .joins("inner join agent_groups on agent_groups.observer = false and users.account_id = agent_groups.account_id and  users.id = agent_groups.user_id")
          .select("coalesce(concat(users.name,' ',users.string_uc02), users.name) as name, users.id").collect { |c| 
            [c.name_with_suffix, c.id]
          }

        if !ticket.responder_id || agent_list.any? { |a| a[1] == ticket.responder_id }
          return agent_list
        end

        responder = account.agents_from_cache.detect { |a| a.user.id == ticket.responder_id }
        if responder
          agent_list << [responder.user.name, ticket.responder_id]
        elsif ticket.responder&.deactivated_agent?
          agent_list << [ticket.responder.deactivated_name, ticket.responder_id]
        end
        return agent_list
      end
      current_context = ticket.try(:workspace) ? ticket.workspace : workspace
      current_context ||= Account.current
      agent_list = WorkspaceStrategies::Helpers::Agent.fetch('bound_identifier', current_context, Account.current).agents_from_cache.collect { |c| [c.user.name_with_suffix, c.user.id] }
      agent_list << [ticket.responder.deactivated_name, ticket.responder_id] if ticket&.responder&.deactivated_agent?
      agent_list
    end
 
    def populate_choices
      return unless @choices
      if([NESTED_FIELD].include?(self.field_type))
        clear_picklist_cache
        run_through_picklists(@choices, picklist_values.to_a, self)
      elsif("default_status".eql?(self.field_type))
        @choices.each_with_index{|attr,position| update_ticket_status(attr,position)}
      elsif field_type == "default_source"
        update_ticket_source(@choices)
      end
    end

    def clear_ticket_type_cache
      if(self.field_type.eql?("default_ticket_type"))
        clear_picklist_cache
      end
    end   

    def populate_label
      self.label = name.titleize if label.blank?
      self.label_in_portal = label if label_in_portal.blank?
    end

    def set_portal_edit
      self.editable_in_portal = false unless visible_in_portal if field_type != CUSTOM_CONTENT
      self
    end
    
    def clear_ticket_sources_cache
      account.clear_ticket_sources_from_cache
    end

  private

  def prepare_special_cases(special_cases)
    special_cases.collect { |default| Helpdesk::PicklistValue.new(value: default[0]) }
  end

  def determine_picklist_values
    category_field? ? account.category_field_choices([:sub_picklist_values]) : level1_choices
  end

  def process_choice_with_subcategories(choice, special_cases, t_flag)
    current_special = filter_special_cases(choice, special_cases)
    subcategory_values = process_subcategories(choice, current_special, special_cases, t_flag)

    [
      choice.value,
      t_flag ? choice.translated_value : choice.value,
      subcategory_values
    ]
  end

  def filter_special_cases(choice, special_cases)
    if choice.sub_picklist_values.empty? && special_cases.map(&:value).exclude?(choice.value)
      []
    else
      special_cases.select { |sp| sp.value == choice.value }.presence || special_cases
    end
  end

  def process_subcategories(choice, current_special, special_cases, t_flag)
    (current_special + choice.sub_picklist_values).collect do |subcategory|
      sub_special = filter_special_cases(subcategory, special_cases)
      item_values = process_items(subcategory, sub_special, t_flag)

      [
        subcategory.value,
        t_flag ? subcategory.translated_value : subcategory.value,
        item_values
      ]
    end
  end

  def process_items(subcategory, current_special, t_flag)
    (current_special + subcategory.item_picklist_values).collect do |item|
      [
        item.value,
        t_flag ? item.translated_value : item.value
      ]
    end
  end

  def format_api_name
    formatted_value = if Import::CustomField::PREFIX_KEY_FIELDS.key?(field_type)
      "#{Import::CustomField::PREFIX_KEY_FIELDS[field_type]}#{label}"
    else
      label
    end
    trim_api_name(formatted_value, length: 50)
  end

  def where_cond_join_type_for_field_limits(type)
    flexifield_columns_new_limit? ? [['ff.flexifield_coltype IN (?)', field_col_type], 'INNER'] : [['ff.flexifield_coltype IN (?) OR (field_type IN (?) AND prefered_ff_col IS NOT NULL)', Import::CustomField::FIELD_COLUMN_MAPPING[type][0], "custom_#{type}"], 'LEFT']
  end

  def used_nested_fields(field, field_hash, result)
    nested_tkt_fields = field.nested_ticket_fields
    nested_tkt_fields.each do |nf|
      result << nf.flexifield_def_entry.flexifield_name
    end
    field_hash[:deleted] = true if nested_tkt_fields.map(&:deleted).include?(true)
  end

  def new_field_limit_type
    Account.current.non_flexi_tf_special_limit? ? :special : :standard
  end

  def virtual_columns
    if global_field_preferred_col?
      Import::CustomField::GLOBAL_FIELD_COLUMNS[field_type.to_sym]
    elsif non_filterable_field? && account.non_flexi_tf_special_limit?
      Import::CustomField::NON_FLEXIFIELDS_COLUMNS_SPECIAL_LIMITS[field_type.to_sym]
    else
      Import::CustomField::NON_FLEXIFIELDS[field_type.to_sym]
    end
  end

  def compute_next_prefix_col(used_col_list, vir_col_names)
    self[:prefered_ff_col] = (vir_col_names - used_col_list).first
  end

  def update_association_es?
    ::Ticket::Search::TicketField.update_association?(self)
  end

  def changed_option_ids
    @changed_option_ids ||= ::Ticket::Search::TicketField.fetch_changed_option_ids(self)
  end

  def custom_write_params
    @custom_write_params ||= ::Ticket::Search::TicketField.fetch_custom_write_params(self)
  end

    # Trim account_id at suffix
    def trim_name(_name)
      begin
        _name[0..(_name.rindex('_') - 1)]
      rescue
        _name
      end
    end
    
    def delete_nested_fields
      nested_ticket_fields.each do |nf|
        nf.deleted = true
      end
    end

    def restore_or_archive_nested_fields
      nested_ticket_fields.each do |nf|
        nf.state = state
      end
    end

    def set_default_state
      self.state = FIELD_STATES[:active]
    end

    #this method is written to publish sandbox data to fatory reports post sync operation
    def publish_to_factory_reports
      get_model_changes
      publish_schema_changes_to_factory_reports
    end

    def push_to_central_v2?
      destroyed? || (selectable_fields? && picklist_values.any?(&:audit_changed?)) || (model_changes.keys - [:position]).any? # ignore position-only updates
    end

    def trigger_sb_central_changes
      collect_model_changes_v2
      push_to_central_v2
    end

    def custom_dropdown_choices(admin_pg)
      if(admin_pg)
        admin_page_choices
      else
        level1_choices.collect { |c| [c.value, c.value] }
      end
    end

    def multi_dropdown_choices(admin_pg)
      if(admin_pg)
        admin_page_choices
      else
        level1_choices.collect { |c| [c.value, c.display_id] }
      end
    end

    def fetch_customized_choices(requester_choices)
      choice = (requester_choices == true) ? 'requester_choices' : 'agent_choices'
      TicketConstants.ticket_customizable_choices(choice, field_type.split('_').last).collect { |c| [c[0], c[1]] }
    end

    def remove_complex_form_key
      ServiceBot::ComplexForm::Incident.new(params: {channel: nil}).clear_cache
    end

    def default_ticket_type_choices(admin_pg, _ticket)
      if(admin_pg)
        account.ticket_types_from_cache.collect do |c|
          [c.value, c.value, c.id, c.choice_ws_enabled]
        end
      else
        account.ticket_types_from_cache.collect { |c| [c.value, c.value] }
      end
    end

    def default_group_choices(admin_pg, _ticket, workspace = account)
      if admin_pg # Load only first element for form fields to enhance performance
        group = workspace.groups_from_cache.first
        group ? [[group.name, group.id]] : []
      else
       workspace.groups_from_cache.collect { |c| [CGI.escapeHTML(c.name), c.id] }
      end
    end

    def default_agent_choices(admin_pg, ticket, workspace = account)
      return group_agents(ticket, workspace: workspace) unless admin_pg # Load only first element for form fields to enhance performance
      agent = workspace.agents_from_cache.first
      agent ? [[agent.user.name, agent.user.id]] : []
    end

    def default_department_choices(admin_pg, _ticket)
      if admin_pg # Load only first element for form fields to enhance performance
        department = account.departments.first
        department ? [[department.name, department.id]] : []
      else
        user = User.current
        (user && !user.agent?) ? user.departments.collect { |e| [e.name, e.id] } : Itil::Department.get_departments.collect { |dept| [dept[1], dept[0]] }
      end
    end

    def collect_deleted_choices_central
      deleted_choices = @choices&.map { |ch| ch["id"] if ch["_destroy"] == 1 }&.compact
      @model_changes[:deleted_choices] = picklist_values.collect { |ch| ch.display_id if deleted_choices.include?(ch.id) }.compact if deleted_choices.present?
    end

    def field_type_limit
      if global_field_preferred_col?
        Import::CustomField::GLOBAL_FIELD_LIMITS[field_type.to_sym]
      else
        non_filterable_field? ? Import::CustomField::NON_FLEXI_LIMITS.dig(field_type.to_sym, new_field_limit_type) : Import::CustomField::NON_FLEXI_LIMITS[field_type.to_sym]
      end
    end

    def admin_page_choices
      level1_choices.collect { |c| c.admin_pg_array }
    end

    def construct_nested_choice_hash(picklist_field)
      {id: picklist_field.id, display_id: picklist_field.display_id, value: picklist_field.value, label: picklist_field.value, position: picklist_field.position, choice_enabled: ( Workspace.single_workspace_mode || picklist_field.choice_ws_enabled(Workspace.current, self) )}
    end

    def bound_context(workspace)
      @bound_context ||= Workspace.bound_identifier(workspace)
    end

    def workspace_for_field(module_name, workspace)
      # Use module config to determine if this should use global or local workspace
      # Set module name and use strictly_global? from WorkspaceStrategies::ModuleConfig
      @module_name = module_name
      strictly_global? ? Account.current.global_workspace_from_cache : workspace
    end

    def mod
      @module_name
    end

    def clear_ticket_picklist_cache
      Account.current.clear_picklists_cache
    end

    def restrict_default_field_state_update
      errors.add(:base, I18n.t('ticket_fields.formfield_props.default_field_archive_disabled'))
    end

    def check_nested_field_choice_limit
      errors.add(:base, I18n.t('ticket_fields.formfield_props.nested_field_choice_limit_exceeded')) if nested_field_choice_limit_exceeded?
    end

    def config_module_type
      :TicketFieldConfiguration
    end

    def field_with_choices?
      FIELD_WITH_CHOICES.include?(field_type)
    end

    def self.push_fields_to_central
      ticket_fields.select(&:is_default_field?).each do |field|
      begin
        AccountSignup::FixturesHelper.push_to_central(:ticket_field, field)
      rescue => e
        AccountSignup::FixturesHelper.log_push_error(:ticket_field, field, e)
      end
    end
  end
end
