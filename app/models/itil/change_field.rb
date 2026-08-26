class Itil::ChangeField < Itil::CustomFormField

  include Itil::ChangeFieldMethods
  include Portal::FormFieldHelper
  include FormFieldsScopeConcern
  include DataVersion::Model
  extend Itil::FormFieldHelperMethods
  include Search::Association::Index

  validate :validate_label, on: [:create, :update]

  after_update :seed_lifecycle_list, if: Proc.new{ field_type.eql?("default_change_type") }

  FIELD_CLASS = { :default_subject      => { :type => :default, :dom_type => "text",
                                              :form_field => "subject", :visible_in_view_form => false },
                  :default_requester    => { :type => :default, :dom_type => "requester",
                                              :form_field => "email"  , :visible_in_view_form => false },
                  :default_status       => { :type => :default, :dom_type => "dropdown"},
                  :default_priority     => { :type => :default, :dom_type => "dropdown"},
                  :default_impact       => {:type => :default, :dom_type => "dropdown"} ,
                  :default_risk         => {:type => :default, :dom_type => "dropdown"} ,
                  :default_change_type  => {:type => :default, :dom_type => "dropdown"} ,
                  :default_agent        => { :type => :default, :dom_type => "dropdown_blank", :form_field => "owner_id"},
                  :default_group        => { :type => :default, :dom_type => "dropdown_blank", :form_field => "group_id"},
                  :default_description  => { :type => :default, :dom_type => "html_paragraph", :visible_in_view_form => false,
                                              :form_field => "description_html" },
                  :default_planned_start_date =>  { :type => :default, :dom_type => "date"},
                  :default_planned_end_date =>  { :type => :default, :dom_type => "date"},
                  default_planned_effort: { type: :default, dom_type: "text" },
                  :default_department   => { :type => :default, :dom_type => "dropdown_blank", 
                                             :form_field => "department_id" },
                  :default_category       => { :type => :default, :dom_type => "dropdown_blank"},
                  :default_change_window  => { :type => :default, :dom_type => "dropdown_blank",
                                              :form_field => "change_window_id", :visible_in_view_form => false},
                  :custom_text          => { :type => :custom, :dom_type => "text",
                                             :va_handler => "text" },
                  :custom_date          => { :type => :custom, :dom_type => "date",
                                           :va_handler => "date_time" },
                  :custom_paragraph     => { :type => :custom, :dom_type => "paragraph",
                                             :va_handler => "text" },
                  :custom_checkbox      => { :type => :custom, :dom_type => "checkbox",
                                             :va_handler => "checkbox" },
                  :custom_number        => { :type => :custom, :dom_type => "number",
                                             :va_handler => "numeric"},
                  :custom_dropdown      => { :type => :custom, :dom_type => "dropdown",
                                             :va_handler => "dropdown"},
                  :nested_field         => {:type => :custom, :dom_type => "dropdown_blank",
                                              :va_handler => "nested_field"},
                  custom_decimal: { type: :custom, dom_type: "decimal",
                                              va_handler: "decimal"},
                  custom_multi_select_dropdown: { type: :custom, dom_type: 'dropdown_blank', va_handler: 'dropdown' },
                  custom_lookup: { type: :custom, dom_type: 'dropdown_blank' },
                  custom_multi_lookup: { type: :custom, dom_type: 'dropdown_blank' },
                  custom_content: { type: :custom, dom_type: "content"},
                  default_workspace: { type: :default, dom_type: 'dropdown', form_field: 'workspace_id', visible_in_view_form: false }
                }

  MSCF_COL_PREFIX = 'mscf_'
  GF_MSCF_COL_PREFIX = 'gf_mscf_'
  LF_VIR_COL_PREFIX = 'lf_bigint_'

  CHARACTER_FIELDS = (1..CHAR_DROP_DOWN_LIMIT).collect { |n| "string_ch_#{"%02d" % n}" }
  NUMBER_FIELDS = (1..NUMBER_FIELDS_LIMIT).collect { |n| "long_ch_#{"%02d" % n}" }
  DATE_FIELDS = (1..DATE_FIELDS_LIMIT).collect { |n| "datetime_ch_#{"%02d" % n}" }
  CHECKBOX_FIELDS = (1..CHECKBOX_FIELDS_LIMIT).collect { |n| "boolean_ch_#{"%02d" % n}" }
  TEXT_FIELDS = (1..TEXT_FIELDS_LIMIT).collect { |n| "text_ch_#{"%02d" % n}" }
  DECIMAL_FIELDS = (1..DECIMAL_FIELDS_LIMIT).collect { |n| "decimal_ch_#{"%02d" % n}" }
  MS_FIELDS = (1..MS_FIELD_LIMIT).collect { |n| "#{MSCF_COL_PREFIX}#{"%02d" % n}" }
  LOOKUP_FIELDS = (1..LF_FIELD_LIMIT).collect { |n| "#{LF_VIR_COL_PREFIX}#{"%02d" % n}" }

  # For preventing non-agents from updating inaccessible change attibutes
  SUPPORT_PROTECTED_ATTRIBUTES = %w[email requester_id deleted]

  FIELD_COLUMN_MAPPING = {
    "text"      => [["text" , "dropdown"], CHARACTER_FIELDS],
    "dropdown"  => [["text" , "dropdown"], CHARACTER_FIELDS],
    "number"    => ["number", NUMBER_FIELDS],
    "checkbox"  => ["checkbox", CHECKBOX_FIELDS],
    "date"      => ["date", DATE_FIELDS],
    "paragraph" => ["paragraph", TEXT_FIELDS],
    "decimal"   => ["decimal", DECIMAL_FIELDS]
  }

  GLOBAL_FIELD_LIMITS = {
    multiselect: 20, # multi_lookup and multi_select_dropdown
    string: 30, # single line text, nested fields, dropdown
    custom_paragraph: 10,
    custom_lookup: 10,
    custom_number: 10,
    custom_decimal: 10,
    custom_date: 10,
    custom_checkbox: 5
  }

  GLOBAL_FIELD_COLUMNS = {
    custom_multi_lookup: (1..GLOBAL_FIELD_LIMITS[:multiselect]).collect { |n| "gf_mscf_#{"%02d" % n}" }.freeze,
    custom_multi_select_dropdown: (1..GLOBAL_FIELD_LIMITS[:multiselect]).collect { |n| "gf_mscf_#{"%02d" % n}" }.freeze,
    custom_paragraph: (1..GLOBAL_FIELD_LIMITS[:custom_paragraph]).collect { |n| "gf_text_#{"%02d" % n}" }.freeze,
    custom_lookup: (1..GLOBAL_FIELD_LIMITS[:custom_lookup]).collect { |n| "gf_lf_bigint_#{"%02d" % n}" }.freeze,
    custom_number: (1..GLOBAL_FIELD_LIMITS[:custom_number]).collect { |n| "gf_long_#{"%02d" % n}" }.freeze,
    custom_decimal: (1..GLOBAL_FIELD_LIMITS[:custom_decimal]).collect { |n| "gf_decimal_#{"%02d" % n}" }.freeze,
    custom_date: (1..GLOBAL_FIELD_LIMITS[:custom_date]).collect { |n| "gf_datetime_#{"%02d" % n}" }.freeze,
    custom_checkbox: (1..GLOBAL_FIELD_LIMITS[:custom_checkbox]).collect { |n| "gf_boolean_#{"%02d" % n}" }.freeze,
    custom_text: (1..GLOBAL_FIELD_LIMITS[:string]).collect { |n| "gf_string_#{"%02d" % n}" }.freeze,
    custom_dropdown: (1..GLOBAL_FIELD_LIMITS[:string]).collect { |n| "gf_string_#{"%02d" % n}" }.freeze,
    nested_field: (1..GLOBAL_FIELD_LIMITS[:string]).collect { |n| "gf_string_#{"%02d" % n}" }.freeze
  }

  WORKSPACE_FIELD_CACHE_KEYS = %i(change_planning_fields change_multi_select_fields change_fields change_dropdown_fields change_nested_fields change_date_fields change_multi_select_fields all_change_fields)
  WORKSPACE_FIELD_INSTANCE_VARIABLES = %w(@cached_change_fields @cached_all_change_multi_select_fields @cached_change_multi_lookup_fields @cached_change_lookup_fields @cached_memoized_change_multi_select_fields @cached_change_planning_fields @cached_change_multi_select_fields @cached_all_change_fields @cached_change_dropdown_fields @cached_change_nested_fields @cached_change_date_fields @memoized_all_change_fields_by_name @memoized_all_change_fields_by_colname)

  EVENT_FIELDS_FOR_SCOPE = %w{nested_field custom_dropdown custom_checkbox custom_text custom_paragraph custom_number custom_decimal custom_multi_select_dropdown custom_lookup custom_multi_lookup}.deep_freeze
  DEFAULT_DROPDOWN_FIELD_TYPES = %w(default_priority default_impact default_risk)

  private_constant :EVENT_FIELDS_FOR_SCOPE
  scope :event_fields, -> { where(field_type: EVENT_FIELDS_FOR_SCOPE) }
  scope :all_lookup_fields, -> { where(field_type: %w[custom_lookup custom_multi_lookup] ) }
  scope :change_fields, -> { includes([:picklist_values, :nested_fields]).order(:position) }

  before_save :trim_content_details, if: -> { field_type == "custom_content".freeze && field_options[:content_details].length > 2000 }

  def default_fields
     FIELD_CLASS
  end

  def editable_label?
    is_default_field? && Itil::ChangeConstants::DEFAULT_EDITABLE_FIELDS.include?(name.to_sym)
  end

  def get_label_name(field, module_type = nil)
    return field.class.change_fields_custom_labels[field.name.to_sym] if field.editable_label?
    super(field, 'change') # module_type can be current_entity in filter component cases
  end

  def label_changed?
    field_options&.dig(:meta, :label_changed)
  end

  def content_field?
    field_type == "custom_content".freeze
  end

  def self.change_fields_custom_labels(unescape_html = false)
    RequestStore.store[:default_change_field_labels] ||= begin
      Account.current.change_fields_from_cache.each_with_object({}) do |field, result|
        result[field.name.to_sym] = field.label_changed? ? (unescape_html ? CGI.unescapeHTML(field.label) : field.label) : I18n.t("change_fields.fields.#{field.name}") if field.editable_label?
      end
    end
  end

  def self.change_fields_default_labels(key)
    I18n.t("change_fields.fields.#{key}")
  end

  def visible_in_view_form?
    view = FIELD_CLASS[field_type.to_sym][:visible_in_view_form]
    ( view.nil? || view )
  end

  def choices(item = nil, admin_pg = false, workspace: Workspace.current)
     case field_type
       when "default_priority" then
        admin_pg ? Itil::ChangeConstants.priority_list_for_admin : Itil::ChangeConstants.priorities_list
       when "default_impact" then
        admin_pg ? Itil::ChangeConstants.impact_list_for_admin : Itil::ChangeConstants.impact_list
       when "default_status" then
          item.nil? ? Itil::Status.fetch_itil_statuses(account, "change".freeze, item) : item.get_status_list("change".freeze)
       when "default_risk" then
        admin_pg ? Itil::ChangeConstants.risk_list_for_admin : Itil::ChangeConstants.risk_list
       when "default_change_type" then
         admin_pg ? Itil::ChangeTypeUtils.change_type_list_for_admin : Itil::ChangeTypeUtils.type_list(item)
       when "default_change_window" then        
         admin_pg ? [["None", 1]] : []
       else
        super
     end
  end

  def choices_hash(t_flag = false, workspace: Workspace.current)
    case field_type
      when "default_priority" then
        Itil::ChangeConstants.priorities_list_name.to_h
      when "default_impact" then
        Itil::ChangeConstants.impact_list_name.to_h
      when "default_status" then
        Itil::Status.itil_status_names_as_hash_from_cache(account, "change".freeze)
      when "default_risk" then
        Itil::ChangeConstants.risk_list_name.to_h
      when "default_change_type" then
        Itil::ChangeTypeUtils.change_type_list_name.to_h
      when "default_change_window" then
        Account.current.change_windows.maintenance_windows.pluck(:id, :name).to_h
      else
        super(t_flag, workspace: workspace)
    end
  end

  # used for api form field choices, private_api = true is used for department choices and custom_dropdown, custom_multi_select_dropdown translated choices label
  def api_choices(private_api = false, unescape_html = false)
    case field_type
      when "default_priority" then
        Itil::ChangeConstants.api_priorities_list(unescape_html)
      when "default_impact" then
        Itil::ChangeConstants.api_impact_list(unescape_html)
      when "default_risk" then
        Itil::ChangeConstants.api_risk_list(unescape_html)
      when "default_change_type" then
        Itil::ChangeTypeUtils.api_change_type_list(unescape_html, private_api)
      when "default_status" then
        Itil::Status.itil_status_from_cache_by_id_value(account, "change".freeze, unescape_html, private_api)
      else
        super(private_api, unescape_html)
    end
  end

  def html_unescaped_choices(mod = nil)
    case field_type
      when "default_priority" then
        Itil::ChangeConstants.priorities_list
      when "default_impact" then
        Itil::ChangeConstants.impact_list
      when "default_status" then
        mod.nil?  ? Itil::Status.fetch_itil_statuses(account, "change".freeze, mod) : mod.get_status_list("change".freeze)
      when "default_risk" then
        Itil::ChangeConstants.risk_list
      when "default_change_type" then
        Itil::ChangeTypeUtils.type_list(mod)
      when "default_department" then
        account.departments.collect { |e| [CGI.unescapeHTML(e.name), e.id] }
      else
        super
    end
  end

  def scoper
    Workspace.current.change_fields
  end

  def fetch_default_status
    [Itil::ChangeConstants::DEFAULT_STATUSES, "change"]
  end

  def get_options
    options = read_attribute(:field_options)
    return JSON.load(options)&.deep_symbolize_keys.try(:[], :choices) if options.present?
    case field_type.to_sym
    when :default_change_type
      Itil::ChangeConstants.change_type_details
    end
  end

  # This method is to ensure that thread variables set for sandbox doesn't affect return value of field_options to
  # central consumers in Itil::CustomFormFieldBlueprint.
  def central_field_options
    return super unless 'default_change_type'.eql?(field_type)
    options = read_attribute(:field_options)
    options.present? ? JSON.load(options)&.deep_symbolize_keys : {choices: Itil::ChangeConstants.types_hash}
  end

  def trigger_sb_post_update(deleted_choices = nil)
    populate_deleted_choices(deleted_choices)
    super
    push_to_central_v2
  end

  def central_v2_target
    :change_field
  end

  def prefered_ff_col
    column_name
  end

  SHOW_CI = 1
  SHOW_ALL = 2
  #Next values should be 2^2 (4), 2^3 (8), and so on. 

  def self.set_ci(account_id, show_ci ,show_all )
    val = 0
    val+= SHOW_CI if show_ci
    val+= SHOW_ALL if show_all
    BaseRedis.set_key(ci_key(account_id),val)
  end

  def self.attach_assets?(account_id)
    value = BaseRedis.get_key(ci_key(account_id))
    value.nil? ? true : !(value.to_i & SHOW_CI).zero?
  end

  def self.attach_all?(account_id)
    value = BaseRedis.get_key(ci_key(account_id))
    value.nil? ? false : !(value.to_i & SHOW_ALL).zero?
  end

  def self.ci_key(account_id)
    key = Itil::RedisKeys::CHANGE_ATTACH_CI % {:account_id => account_id}
  end

  def label_in_portal
    label
  end

  def module_name
    :change
  end

  def set_column_name
    if content_field?
      content_count = Workspace.current.change_fields.where(field_type: 'custom_content').count
      errors.add(:base, I18n.t('itil.field_templates.limit_reached')) unless content_count < Import::CustomField::NON_FLEXI_LIMITS[:custom_content]
    elsif global_field?
      compute_global_field_column
    elsif lookup_field? || all_multi_select_field?
      field_list = (field_type == 'custom_lookup') ? LOOKUP_FIELDS : MS_FIELDS
      compute_next_prefix_col(field_list)
    else
      super
    end
  end

  def fetch_deleted_object(options)
    return self.class.where(id: options[:central_properties][:id]).rewhere(active: false).first
  end

  def self.trigger_post_signup_callbacks
    send(:push_fields_to_central, :change_field)
  end

  def custom_bo_lookup_supported?
    true
  end

  private

  def get_type_choice_changes(changes)
    diff_details = []
    if changes[0].present?
      old_values = JSON.load(changes[0]).deep_symbolize_keys[:choices]
    else
      old_values = Itil::ChangeConstants.change_type_details
    end
    changes[1] = JSON.load(changes[1]) if Thread.current[:account_clone] || changes[1].is_a?(String)
    new_values = changes[1].deep_symbolize_keys[:choices] 
    new_values.each do |new_value|
      old_value = old_values&.detect{|old_value| new_value[:option_id] == old_value[:option_id]} || {}
      changes = {}
      changes[:value] = [old_value[:value], new_value[:value]] if old_value[:value] != new_value[:value]
      changes[:enabled] = [old_value[:enabled], new_value[:enabled]] if old_value[:enabled] != new_value[:enabled]
      if changes.present?
        diff_info = {}
        diff_info[:option_id] = new_value[:option_id]
        diff_info[:changes] = changes
        diff_details << diff_info
      end
    end
    diff_details
  end

  def update_association_es?
    ::Change::Search::ChangeField.update_association?(self)
  end

  def changed_option_ids
    @changed_option_ids ||= ::Change::Search::ChangeField.fetch_changed_option_ids(self)
  end

  def custom_write_params
    @custom_write_params ||= ::Change::Search::ChangeField.fetch_custom_write_params(self)
  end

    def seed_lifecycle_list
      choice_changes = get_type_choice_changes(saved_changes[:field_options]) if field_type.eql?("default_change_type") && saved_changes[:field_options].present?
      return if choice_changes.blank?

      all_types = Itil::ChangeTypeUtils.all_type_hash
      @lifecycle_list = Account.current.stateflows
      enabled, disabled, renamed = [], [], []
      choice_changes.each do |option|
        id = option[:option_id]
        ch = option[:changes]
        enabled << id if ch[:enabled] && !ch[:enabled][0] && ch[:enabled][1]
        disabled << id if ch[:enabled] && ch[:enabled][0] && !ch[:enabled][1]
        renamed << id if ch[:value]
      end
      enabled.each do |type|
        name = renamed.delete(type) ? choice_changes.detect { |item| item[:option_id] == type }[:changes][:value][1] : all_types[type]
        enabled_lifecycle(type, name)
      end
      disabled.each do |type|
        name = renamed.delete(type) ? choice_changes.detect { |item| item[:option_id] == type }[:changes][:value][1] : all_types[type]
        disable_lifecycle(type, name)
      end
      renamed.each do |type|
        value = choice_changes.detect { |item| item[:option_id] == type }[:changes][:value][1]
       rename_lifecycle(type, value)
      end
    end

    def enabled_lifecycle(id, value)
      Account.current.workspaces.visible.each do |workspace|
        lifecycle = get_matching_lifecycle(id, workspace.display_id)
        if lifecycle.present?
          update_existing_lifecycle(lifecycle, value, StateMachine::StateFlow::STATES[:active])
        else
          create_lifecycle_for_type(value, id, workspace.display_id)
        end
      end
    end

    def update_existing_lifecycle(lifecycle, value, status = nil)
      lifecycle.status = status if status.present?
      lifecycle.name = value if value.present?
      lifecycle.save!
    end

    def disable_lifecycle(id, name)
      Account.current.workspaces.visible.each do |workspace|
        lifecycle = get_matching_lifecycle(id, workspace.display_id)
        return if lifecycle.blank?
        update_existing_lifecycle(lifecycle, name, StateMachine::StateFlow::STATES[:inactive])
      end
    end

    def rename_lifecycle(id, name)
      Account.current.workspaces.visible.each do |workspace|
        lifecycle = get_matching_lifecycle(id, workspace.display_id)
        update_existing_lifecycle(lifecycle, name) if name.present? && lifecycle.present?
      end
    end

    def get_matching_lifecycle(change_type, workspace_id)
      @lifecycle_list.detect do |item|
        item.condition_data.first["name"].eql?("change_type") && item.condition_data.first["value"] == change_type && item.workspace_id == workspace_id &&
            (item.status == StateMachine::StateFlow::STATES[:active] || item.status == StateMachine::StateFlow::STATES[:inactive])
      end
    end

    def trim_content_details
      field_options[:content_details] = field_options[:content_details][0..1999]
    end

    def create_lifecycle_for_type(value, id, workspace_id)
      life_cycle = Itil::LifecycleCreationUtils.get_state_flow(value, id)
      state_flow = Itil::LifecycleCreationUtils.create_state_flow(life_cycle, User.current, workspace_id)
      transitions = Itil::LifecycleCreationUtils.get_transitions
      transitions.each do |transition|
        Itil::LifecycleCreationUtils.create_state_transitions(state_flow, transition, nil)
      end
    end

    def config_module_type
      :ChangeFieldConfiguration
    end

    def field_with_choices?
      FIELD_WITH_CHOICES.include?(field_type) || (Account.current.change_fields_rename? && DEFAULT_DROPDOWN_FIELD_TYPES.include?(field_type))
    end
end
