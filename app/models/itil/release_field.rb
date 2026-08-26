class Itil::ReleaseField < Itil::CustomFormField
  include FormFieldsScopeConcern
  include DataVersion::Model

	 FIELD_CLASS = { :default_subject      => { :type => :default, :dom_type => "text",
                                              :form_field => "subject", :visible_in_view_form => false },
                  :default_status       => { :type => :default, :dom_type => "dropdown"},
                  :default_priority     => { :type => :default, :dom_type => "dropdown"},
                  :default_agent        => { :type => :default, :dom_type => "dropdown_blank", :form_field => "owner_id"},
                  :default_group        => { :type => :default, :dom_type => "dropdown_blank", :form_field => "group_id"},
                  :default_release_type       => {:type => :default, :dom_type => "dropdown"} ,
                  :default_planned_start_date   => {:type => :default , :dom_type => "date" },
                  :default_planned_end_date   => {:type => :default , :dom_type => "date" },
                  default_planned_effort: { type: :default, dom_type: "text" },
                  :default_description  => { :type => :default, :dom_type => "html_paragraph", :visible_in_view_form => false,
                                              :form_field => "description_html" },
                  :default_department   => { :type => :default, :dom_type => "dropdown_blank", 
                                             :form_field => "department_id" },                                              
                  :default_category       => { :type => :default, :dom_type => "dropdown_blank"},
                  default_workspace: { type: :default, dom_type: 'dropdown', form_field: 'workspace_id', visible_in_view_form: false },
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
                  :custom_decimal       => {:type => :custom, :dom_type => "decimal",
                                              va_handler: 'decimal'}
                }

  CHARACTER_FIELDS = (1..CHAR_DROP_DOWN_LIMIT).collect { |n| "string_re_#{"%02d" % n}" }
  NUMBER_FIELDS = (1..NUMBER_FIELDS_LIMIT).collect { |n| "long_re_#{"%02d" % n}" }
  DATE_FIELDS = (1..DATE_FIELDS_LIMIT).collect { |n| "datetime_re_#{"%02d" % n}" }
  CHECKBOX_FIELDS = (1..CHECKBOX_FIELDS_LIMIT).collect { |n| "boolean_re_#{"%02d" % n}" }
  TEXT_FIELDS = (1..TEXT_FIELDS_LIMIT).collect { |n| "text_re_#{"%02d" % n}" }
  DECIMAL_FIELDS = (1..DECIMAL_FIELDS_LIMIT).collect { |n| "decimal_re_#{"%02d" % n}" }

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
    string: 30, # single line text, nested fields, dropdown
    custom_paragraph: 10,
    custom_number: 10,
    custom_decimal: 10,
    custom_date: 10,
    custom_checkbox: 5
  }

  GLOBAL_FIELD_COLUMNS = {
    custom_paragraph: (1..GLOBAL_FIELD_LIMITS[:custom_paragraph]).collect { |n| "gf_text_#{"%02d" % n}" }.freeze,
    custom_number: (1..GLOBAL_FIELD_LIMITS[:custom_number]).collect { |n| "gf_long_#{"%02d" % n}" }.freeze,
    custom_decimal: (1..GLOBAL_FIELD_LIMITS[:custom_decimal]).collect { |n| "gf_decimal_#{"%02d" % n}" }.freeze,
    custom_date: (1..GLOBAL_FIELD_LIMITS[:custom_date]).collect { |n| "gf_datetime_#{"%02d" % n}" }.freeze,
    custom_checkbox: (1..GLOBAL_FIELD_LIMITS[:custom_checkbox]).collect { |n| "gf_boolean_#{"%02d" % n}" }.freeze,
    custom_text: (1..GLOBAL_FIELD_LIMITS[:string]).collect { |n| "gf_string_#{"%02d" % n}" }.freeze,
    custom_dropdown: (1..GLOBAL_FIELD_LIMITS[:string]).collect { |n| "gf_string_#{"%02d" % n}" }.freeze,
    nested_field: (1..GLOBAL_FIELD_LIMITS[:string]).collect { |n| "gf_string_#{"%02d" % n}" }.freeze
  }

  WORKSPACE_FIELD_CACHE_KEYS = %i(release_fields release_dropdown_fields release_nested_fields release_date_fields all_release_fields)
  WORKSPACE_FIELD_INSTANCE_VARIABLES = %w(@cached_release_fields @cached_all_release_fields @cached_release_dropdown_fields @cached_release_nested_fields @cached_release_date_fields @memoized_all_release_fields_by_name @memoized_all_release_fields_by_colname)

  EVENT_FIELDS_FOR_SCOPE =  %w{nested_field custom_dropdown custom_checkbox custom_text custom_paragraph custom_number custom_decimal}.deep_freeze
  scope :event_fields, -> { where(field_type: EVENT_FIELDS_FOR_SCOPE) }
  scope :release_fields, -> { includes(:picklist_values).order(:position) }

  def default_fields
     FIELD_CLASS
  end

  def visible_in_view_form?
    view = FIELD_CLASS[field_type.to_sym][:visible_in_view_form]
    ( view.nil? || view )
  end

  def choices(item = nil, admin_pg = false, workspace: Workspace.bound_identifier)
     case field_type
       when "default_priority" then
         Itil::ReleaseConstants.priorities_list
       when "default_release_type" then
       	 Itil::ReleaseConstants.release_type_list
       when "default_status" then
         Itil::Status.fetch_itil_statuses(account, "release", item)
       else
         super
     end
  end

  def choices_hash(t_flag = false, workspace: Workspace.current)
     case field_type
       when "default_priority" then
         Itil::ReleaseConstants.priorities_list_name.to_h
       when "default_release_type" then
         Itil::ReleaseConstants.release_type_list_name.to_h
       when "default_status" then
          Itil::Status.itil_status_names_as_hash_from_cache(account, "release".freeze)
       else
         super(t_flag, workspace: workspace)
     end
  end

  # used for api form field choices, private_api = true is used for department choices and custom_dropdown, custom_multi_select_dropdown translated choices label
  def api_choices(private_api = false, unescape_html = false)
    case field_type
    when "default_priority" then
      Itil::ReleaseConstants.api_priorities_list
    when "default_release_type" then
      Itil::ReleaseConstants.api_release_type_list
    when "default_status" then
      Itil::Status.itil_status_from_cache_by_id_value(account, 'release'.freeze, unescape_html, private_api)
    else
      super(private_api, unescape_html)
    end
  end

  def choices=(c_attr)
    @choices = c_attr
  end

  def populate_choices
    return unless @choices
    if nested_field?
      run_through_picklists(@choices, picklist_values, self)
    elsif("default_status".eql?(self.field_type))
      @choices.each_with_index{|attr,position| update_field_values(attr,position)}
    end
  end

  def html_unescaped_choices(mod = nil)
    case field_type
      when "default_priority" then
        Itil::ReleaseConstants.priorities_list
      when "default_release_type" then
        Itil::ReleaseConstants.release_type_list
      when "default_status" then
        Itil::Status.fetch_itil_statuses(account, "release", mod)
      when "default_department" then
        account.departments.collect { |e| [CGI.unescapeHTML(e.name), e.id] }
      else
        super
    end
  end

  def scoper
    Workspace.current.release_fields
  end

  def fetch_default_status
    return Itil::ReleaseConstants::DEFAULT_STATUSES, "release"
  end

   def central_v2_target
     :release_field
   end

  def module_name
    :release
  end

  def config_module_type
    :ReleaseFieldConfiguration
  end

  def fetch_deleted_object(options)
    return self.class.where(id: options[:central_properties][:id]).rewhere(active: false).first
  end

  def self.trigger_post_signup_callbacks
    send(:push_fields_to_central, :release_field)
  end
end
