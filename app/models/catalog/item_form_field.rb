class Catalog::ItemFormField
include ::Formserv::FormField
include Catalog::CustomFieldHelper
  extend Inherits::Field

  inherits_field field_choice_class: 'Catalog::ItemFormFieldChoice',
                 form_id: 'catalog_item_form_id'

  include LookupFields::LegacyConstants
  include LookupFields::Constants
  include ::Formserv::CentralService
  include Cache::Memcache::PicklistValues
  include ::Formserv::ContentFieldMethods
  include ApiFormFieldMethods
  include ::Formserv::FormFieldOverridableMethods
  include ::InstanceManagement::ConfigurationConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::CatalogConcerns::ItemFormFieldTranslation
  include ::ReferenceForm::DerivedFieldPreferences
  include Formserv::Attachment::FieldMethods
  include Formserv::Formula::FieldMethods
  include Formserv::FieldOptionsHelper

  alias picklist_values choices
  alias default_field? default
  alias field_name name
  alias_attribute :configuration_label, :label

  attr_accessor :level, :im_api_name
  before_save :set_im_api_name
  before_save :set_field_choices_api_name
  before_save :trim_label, if: Proc.new { (label.length > 255 && !content_field?) || (content_field? && field_options['content_name'].length > 255) }
  before_save :validate_static_rich_text_field, if: Proc.new { content_field? && !id.present? }
  before_save :validate_field_choice_length, if: Proc.new { !deleted && (dropdown? || nested_field?) }
  before_save :trim_content_details, if: -> { content_field? }
  validate :lookup_field_params, if: Proc.new { !deleted && lookup_field? }
  before_save :bo_lookup_params, if: Proc.new { !deleted && (lookup_field? || multi_lookup_field?) && bo_lookup? }
  before_save :multiselect_field_limit, if: Proc.new { multi_select_field? && new_field? }
  before_save :transform_validation_constraint, if: -> { field_options.present? && field_options[:validation_constraint].present? }
  central_publishable central_target: :catalog_item_form_field, blueprint: Catalog::ItemFormFieldBlueprint, formserv: true

  INVALID_CHOICE_ID = '_0'
  MULTISELECT_FIELD_LIMIT = 20
  ATTACHMENT_FIELD_LIMIT = 10
  MSF_COL_PREFIX = 'msf_ri_'.freeze
  ATTACHMENT_COL_PREFIX = 'attachment_ri_'.freeze
  MS_FIELDS = (1..MULTISELECT_FIELD_LIMIT).collect { |n| "#{MSF_COL_PREFIX}#{"%02d" % n}" }.freeze
  DIGIT_PREFIX = 'cd_'.freeze

  STATIC_RICH_TEXT_FIELD_LIMIT = 50
  DROPDOWN_CHOICE_LIMIT = 255
  FORMULA_FIELD_LIMIT = 5
  VALID_FIELD_TYPES = (Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN.values - [Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_number]]).freeze

  OVERRIDABLE_FIELD_OPTIONS = %w(required_for_create visible_in_portal visible_in_public visible_in_agent_portal requester_can_edit required_for_closure displayed_to_requester archived prepopulation_value displayed_to_approver).freeze
  OVERRIDABLE_ATTRIBUTES = %w(label placeholder required deleted)
  DEFAULT_OPTION_OVERRIDE = %w(im_api_name derived_option_preferences derived_attribute_preferences)
  DEFAULT_ATTRIBUTE_OVERRIDE = []
  CUSTOM_VALIDATION_FIELD_TYPES_SUPPORTED = %w(custom_text custom_number custom_date custom_decimal custom_url custom_checkbox custom_date_time custom_big_number).freeze
  UNSUPPORTED_FIELD_TYPES_CUSTOM_VALIDATION = %w(
    custom_rich_text custom_static_rich_text custom_attachment custom_multi_select_dropdown
    custom_multi_lookup custom_lookup_bigint custom_paragraph
  ).freeze

  def validate_choices?
    !dependent?
  end

  def nested_field?
    dependent? && parent_field && column_name && !section_field?
  end

  def validate_uniqueness_for_api_name
    current_name = api_name(nested_field?)
    @parent_form.flat_fields.each do |field|
      if current_name.eql? field.api_name(field.nested_field?)
        error_message = {"developerMessage": "attribute 'name' - '#{current_name}' already exists"}.to_json
        base_field = parent_field.present? ? root_field : self
        base_field.errors.add(:errors, error_message)
        return
      end
    end
  end

  #Overridding to support name uniquenesss across nested fields and index of length 100 in db
 # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
 def populate_meta_data
    fld_name = name
    lbl_name = label.parameterize('_')
    self.name = name_from_type if lbl_name.blank? && name.blank?
    if field_type == 'custom_multi_select_dropdown' || field_type == 'custom_multi_lookup'
      self.name = lbl_name if name.blank?
      self.column_name = compute_ms_column
    elsif field_type == 'custom_attachment'
      self.name = lbl_name if name.blank?
      self.column_name = compute_attachment_column
    elsif content_field?
      self.name = static_rich_text_field_name(field_options["content_name"]) unless name.present?
    elsif formula_field?
      self.name = lbl_name if name.blank?
      self.column_name = compute_formula_column
      self.editable = false
    else
      # for new fields, will be nil before super
      super
    end
    unless fld_name
      uniq_identifier = (column_name.split('_')[-1]).concat('_') if dependent? && parent_field && column_name && !section_field?
      name.insert(3, "#{uniq_identifier}") if uniq_identifier # nested field uniqueness
      self.name = name.slice(0..99) if name.length > 100
      self.name = append_digit_prefix if (label =~ /\d/) == 0 # append cd_ before name if first character is digit
      name.concat("_#{@parent_form.account_id}")   # to avoid collision in _date _time input field
    end
    validate_uniqueness_for_api_name if id.blank? || (multi_select_field? && new_field?)
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def compute_ms_column
    used_col_list = @parent_form.all_multi_select_fields.map(&:column_name)
    (MS_FIELDS - used_col_list).first
  end

  def pick_columns_from_tables_or_blobs(form)
    #removed blob check from super method, as we don't support blob types in catalog item.
    (Account.current.catalog_extra_fields? ? form.class.get_additional_field_details[type] : 
        form.class::CUSTOM_DB_COLUMN_NAMES_BY_FIELD_TYPE_KEY[type]) || []
  end

  def validate_static_rich_text_field
    content_count = @parent_form.fields.count { |x| x.content_field? }
    @parent_form.fields.select { |x| x.has_section? }.each do |df|
    content_count += df.fields.count { |f| f.content_field? }
    end
    errors.add(label.to_sym, 'Max custom fields reached') if content_count >= STATIC_RICH_TEXT_FIELD_LIMIT
  end

  def validate_field_choice_length
    return if choices.detect { |x| x.value.length > DROPDOWN_CHOICE_LIMIT }.blank?
    base_field = parent_field.present? ? root_field : self
    base_field.errors.add(label, 'exceeded_choice_length')
  end

  def lookup_field_params
    return if DATA_SOURCES_TOKEN_BY_KEY.key?(data_source) || (Account.current.itam_powered_from_device42? && ITAM_DATA_SOURCES_TOKEN_BY_KEY.key?(data_source)) || bo_lookup?
    possible_values = DATA_SOURCES_TOKEN_BY_KEY.keys
    possible_values += ITAM_DATA_SOURCES_TOKEN_BY_KEY.keys if Account.current.itam_powered_from_device42?
    errors.add(:lookup_field, "Invalid data source for lookup field. Possible values #{possible_values}")
  end

  def bo_lookup_params
    field_options[:bo_id] = field_options[:data_source].split('_').last
  end

  def field_type
    case service_field_type
      when :custom_dropdown
        dependent? ? "nested_field".freeze : "custom_dropdown".freeze
      when :custom_big_number
        "custom_number".freeze
      when :custom_date_time
        "custom_date".freeze
      else
        service_field_type.to_s
    end
  end

  def service_field_type
    Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[type]
  end

  def transform_field_opt_to_api_name(dep_required = false)
    dependency_hash = []
    all_field_obj = _parent_form.flat_fields
    lookup_hash = { department_id: 'Itil::Department', location_id: 'Cmdb::Location',
                    requester_group_id: 'Itil::RequesterGroup', agent_group_id: 'Group', ci_type_id: 'Cmdb::CiType' }
    options = field_options.deep_dup
    if options['bo_id'].present?
      business_object = Account.current.business_objects.find_by(id: options['bo_id'])
      dependency_hash << business_object
      options['bo_api_name'] = business_object&.api_name
    end
    if has_section?
      field_options_info = (options['section_info'].is_a?(String) ? JSON.parse(options['section_info']) : options['section_info'])
      section_info = field_options_info.each do |sec_options|
        # Preserve section-defined order by mapping IDs to names using a lookup
        id_to_name = all_field_obj.to_h { |f| [f.id, f.name] }
        sec_options['sectionFields'] = sec_options['sectionFields'].filter_map { |fid| id_to_name[fid] }
      end
      options['section_info'] = section_info
    end
    if all_lookup_field?
      field_options_cond = (options['conditions'].is_a?(String) ? JSON.parse(options['conditions']) : options['conditions'])
      lookup_fields = field_options_cond.each do |_category, conditions|
        conditions.each do |cond|
          if lookup_hash[cond['name'].to_sym].present?
            model = Object.const_get(lookup_hash[cond['name'].to_sym]).find_by(id: cond['value'])
            dependency_hash << model
            cond['value'] = model.try(:api_name)
          elsif options['bo_id'].present? && business_object.present?
            field_dependencies = transform_co_lookup(business_object, cond, all_field_obj)
            dependency_hash.concat(field_dependencies)
          end
        end
      end
      options['conditions'] = lookup_fields
    end
    if options['prepopulation_value'].present?
      service = UserFields::Service.new(current_user: nil)
      source_field = service.fetch_source_field(options['prepopulation_value'])
      options['prepopulation_value'] = service.construct_placeholder_value(source_field&.api_name)
      # Only add to dependency_hash if it's a real ContactField (not a virtual field like location_name or department)
      dependency_hash << source_field if source_field.present? && !source_field.respond_to?(:virtual_field)
    end
    dep_required ? dependency_hash : options
  end

  def transform_co_lookup(business_object, cond, all_field_obj)
    field_dependency = []
    lego_field = business_object.lego_fields.find { |field| field.name.eql?(cond['name']) }

    if cond['parent_value'].eql?('item_fields')
      source_field = all_field_obj.find { |i| i.name.eql?(cond['value']) }
      cond['value'] = source_field&.api_name
      field_dependency << source_field
    elsif cond['parent_value'].eql?('current_user')
      source_field = Account.current.all_contact_fields.find_by(name: cond['value'])
      cond['value'] = source_field&.api_name
      field_dependency << source_field
    elsif lego_field&.type.in?([Itil::BusinessObject::BoConstants::FIELD_TYPES[:auto_complete], Itil::BusinessObject::BoConstants::FIELD_TYPES[:relationship], Itil::BusinessObject::BoConstants::FIELD_TYPES[:section]])
      cond, field_dependency = Itil::BusinessObject::ImLegoFieldsHelper.transform_cond_value(lego_field, cond, true, lego_field_partially_completed: true)
    end
    field_dependency
  end

  # def hard_delete
  #   SidekiqWorker.enqueue(NullifyCustomFields::CatalogFormservDelete,{:field_id => self.id, :item_id => self.form_id})
  # end

  def bo_lookup?
    field_options[:data_source].to_s&.starts_with?("bo_")
  end

  def requester_can_edit?
    field_options[:requester_can_edit].eql?('true')
  end

  def fs_portal_requester_visible_fields
    fields.select { |field| field.custom && !field.deleted && !field.archived? && field.field_options[:displayed_to_requester] == "true".freeze }
  end

  def approver_visible?
    field_options[:displayed_to_approver] == 'true'.freeze
  end

  def non_content_field?
    field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT
  end

  def field_options
    return set_required_options(super) unless override_applicable?
    derived_set = @field_options.slice(*derived_option_preferences)
    set_required_options(reference_field_options.merge(derived_set))
  end

  def label
    override_applicable? ? fetch_override(:label) : super
  end

  def placeholder
    override_applicable? ? fetch_override(:placeholder) : super
  end

  def required
    override_applicable? ? fetch_override(:required) : super
  end

  def deleted
    override_applicable? ? fetch_override(:deleted) : super
  end

  def archived?
    field_options.dig(:archived) == 'true' || false
  end

  def custom_validation_field?
    field_options['validation_type'] == 'custom' && field_options['validation_constraint'].present?
  end

  def regex_validation_field?
    field_options['validation_type'] == 'regex' && field_options['validation_constraint'].present?
  end

  def validation_enabled?
    Account.current.service_catalog_custom_validation? && field_options['validation_constraint'].present?
  end

  def  choices= attr
    if dependent?
      @choices = []
    elsif dropdown?
      @choices = []
      set_choice_id!(attr)
    end
    @update_from_service = false
    super(attr)
  end

  def dom_type
    field_type_key = service_field_type.to_s
    field_type_key.slice!('custom_')    
    case field_type_key
      when 'date_time'.freeze
        'date'.freeze
      when 'dropdown'.freeze
        dependent? ? 'dropdown_blank'.freeze : 'dropdown'.freeze
      when 'big_number'.freeze
        'number'.freeze
      else
        field_type_key
    end
 end

 def name_from_type
   "cf_#{field_type.sub('custom_', '')}_#{(Time.now.to_f * 100000).to_i}"
 end

  # Replaces {{current_field}} placeholder in validation_constraint with actual field name
  # Called via before_save callback for both create and update operations
  # Transforms validation_constraint based on validation_type and replaces {{current_field}} placeholder
  def transform_validation_constraint
    validation_constraint = field_options[:validation_constraint]
    return if validation_constraint.blank?

    validation_type = field_options[:validation_type]
    suffix = "_#{@parent_form.account_id}"
    field_name = name.end_with?(suffix) ? name.chomp(suffix) : name
    # Handle regex validation type (skip if already regexMatch({{...}}) or regexMatch(toString({{...}})))
    if validation_type == 'regex' && !validation_constraint.match?(/regexMatch\((?:toString\()?\{\{/)
      # Reconstruct as regexMatch(toString({{field_name}}), 'pattern')
      validation_constraint = "regexMatch(toString({{#{field_name}}}), '#{validation_constraint}')"
    elsif validation_constraint.include?('{{current_field}}')
      # Replace {{current_field}} placeholder with actual field name
      validation_constraint = validation_constraint.gsub('{{current_field}}', "{{#{field_name}}}")
    end

    field_options[:validation_constraint] = validation_constraint
  end

  def col_type
    field_type_key = service_field_type.to_s
    field_type_key.slice!('custom_')    
    case field_type_key
      when 'date_time'.freeze
        'date'.freeze
      when 'dropdown'.freeze
        'dropdown'.freeze
      when 'big_number'.freeze
        'number'.freeze
      else
        field_type_key
    end
  end

  def self.get_type_from_db_type db_type
    ret_type = case db_type
                when "custom_number".freeze
                  :custom_big_number
                when "custom_date".freeze
                  :custom_date_time
                when "nested_field".freeze
                  :custom_dropdown
                else
                  db_type.to_sym
                end
    Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[ret_type]
  end

 # def populate_meta_data
 #  self.name = label.parameterize('_') if name.blank?
 #  super
 # end

  def ui_choices
    if multi_select_dropdown?
      @ui_choices ||= admin_choices.collect { |c| [CGI.unescapeHTML(c[:value]), c[:id]] }
    else
      @ui_choices ||= admin_choices.collect { |c| [CGI.unescapeHTML(c[:value]), c[:value].to_sym] }
    end

  end

  def admin_choices
    choices.collect do |choice|
      { :id       => choice.id,
        :name     => choice.value,
        :value    => choice.value,
        :position => choice.position,
        :_destroy => choice._destroy
      }
    end
  end

  def dropdown?
    service_field_type == :custom_dropdown
  end

  def html_unescaped_choices(mod = nil)
    case service_field_type
     when :custom_dropdown then
       choices.collect { |c| [CGI.unescapeHTML(c.value), c.value] }
     else
       []
    end
  end

  def nested_choices
    return [] unless dependent?
    level_2 = fields.first
    level_3 = level_2.fields.first
    self.choices.collect { |c|
      [c.value, c.value, sub_picklist_values(level_2,c.dependent_ids[:choice]).collect { |sub_c|
            [sub_c.value, sub_c.value, sub_picklist_values(level_3,sub_c.dependent_ids[:choice]).collect { |i_c| [i_c.value,i_c.value] } ] }
      ]
    }
  end

  def formatted_nested_choices
    return [] unless dependent?
		level2 = fields.first
		level3 = level2.fields.first
		choices.collect do |c|
		  [c.value, sub_picklist_values(level2, c.dependent_ids[:choice]).collect do |sub_c|
		    [sub_c.value, sub_picklist_values(level3, sub_c.dependent_ids[:choice]).collect do |i_c|
		      i_c.value
        end]
        end.to_h]
      end.to_h
  end

  # output format for jQuery.nested_select_tag() : [ value, display_value, [sub_choices_array]]
  def nested_choices_sanitized
    return [] unless dependent?
    level2 = fields.first
    level3 = level2.fields.first
    choices.collect do |c|
      [c.value, sanitized_nested_choice_display_value(c.value), sub_picklist_values(level2, c.dependent_ids[:choice]).collect do |sub_c|
            [sub_c.value, sanitized_nested_choice_display_value(sub_c.value), sub_picklist_values(level3, sub_c.dependent_ids[:choice]).collect { |i_c| [i_c.value, sanitized_nested_choice_display_value(i_c.value)] } ]
      end
      ]
    end
  end

  private def sanitized_nested_choice_display_value(value)
    CGI.escape_html(CGI.unescapeHTML(value.to_s))
  end

  def nested_levels
    return unless dependent?
    nes_levels  = []
    level2 = self.fields.first.as_json.symbolize_keys!
    level2[:level] = 2
    nes_levels << level2
    if self.fields.first.fields.first
      level3  = self.fields.first.fields.first.as_json.symbolize_keys!
      level3[:level] = 3
      nes_levels << level3
    end
    nes_levels
  end

  def translated_nested_levels
    nes_levels = []
    level2_field = fields.first
    level2_field_json = level2_field.as_json
    level2_field_json[:level] = 2
    translate_field_attributes(level2_field, level2_field_json)
    nes_levels << level2_field_json.symbolize_keys!
    level3_field = level2_field.fields.first
    if level3_field
      level3_field_json = level3_field.as_json
      level3_field_json[:level] = 3
      translate_field_attributes(level3_field, level3_field_json)
      nes_levels << level3_field_json.symbolize_keys!
    end
    nes_levels
  end

  def nested_fields
    return unless dependent?
    level_2 = self.fields.first
    level_2.level= 2
    n_fields = [level_2]
    level_3 = level_2.fields.first
    if level_3
      n_fields << level_3
      level_3.level = 3
    end
    n_fields
  end

  def nested_field_choices(columns)
    level2field = fields.first
    level3field = level2field.fields.first
    choices.map do |level1choice|
      formatted_dropdown_choice(level1choice, columns).merge(
        nested_choices: sublevel_choices(self, level1choice, level2field).map do |level2choice|
          formatted_dropdown_choice(level2choice, columns).merge(
            nested_choices: sublevel_choices(level2field, level2choice, level3field).map do |level3choice|
              formatted_dropdown_choice(level3choice, columns)
            end
          )
        end
      )
    end
  end

  # will return root nested field id of nested child field
  def nested_root_field_id
    level = nested_level.to_i
    return if level < 2
    field_itr = self
    (level - 1).times do
      field_itr = field_itr.parent_field
    end
    field_itr&.id
  end

  def as_json(options = {})
    load_preferred_attributes if derived
    set_required_options(@field_options)

    # When old_format is false: apply field_options_for_api (liquid, expression_details, whitelist) only when building for API.
    # When options are empty (e.g. admin edit form @custom_fields.to_json) we skip so expr stays in formserv (evalserv) format.
    unless options[:old_format]
      result_hash = super
      apply_field_options_for_api_to_json(result_hash, options) if building_field_options_for_api?(options)
      return result_hash
    end

    result_hash = if options[:ember]
             ember_json(super, options[:translate], options[:include_validation_metadata] )
           elsif dependent? && options[:include_nested_choice_objs] && Account.current.esm_service_items_prefill?
             # Use Formserv's default serialization for nested fields (same as ember)
             super
           else
             nested = options.delete :nested
             hsh = {}
             json_common_fields hsh, options, nested
            unless nested
              hsh[:nested_fields] = nested_field_json options
              hsh[:nested_field_choices] = nested_choices if dependent? && !options[:skip_choices]
            end
             hsh[:sections] = section_field_json options if has_section?
             hsh
    end

    # Apply field_options_for_api to root (and recurse into json['fields'] when present). Root is already set in
    # json_common_fields; this pass ensures consistent options and handles nested when structure uses 'fields'.
    # Always call so attachment and formula roots get same treatment; options control strip and include_expression_details.
    apply_field_options_for_api_to_json(result_hash, options)
    result_hash
  end

  # formserv_field_name is name of the field present in formserv without any modifications. (Required for lookup_choices endpoint etc)
  # api_name is used for create service request (place request) API
  def ember_json(field_json, translate = false, include_validation_metadata = false)
    field_json['name'] = api_name
    field_json['formserv_field_name'] = name
    field_json['field_options'] = (field_json['field_options'] || {}).merge(field_options_for_api(strip: true, include_expression_details: false))
    if translate
      translate_field_attributes(self, field_json) # if translate
      process_nested_fields(field_json, translate) if dependent? || has_section?
    else
      nested_api_name(field_json) if dependent?
      section_api_name(field_json) if has_section?
    end
    # Add validation_details_ui with placeholders_list to field_options
    add_validation_details(field_json) if include_validation_metadata
    field_json
  end

  # Nested level 2 and level 3 names/formserv field names
  # formserv_field_name is name of the field present in formserv without any modifications. (Required for lookup_choices endpoint etc)
  def nested_api_name(field_json)
    return unless field_json['fields'].first
    field_json['fields'].first['formserv_field_name'] = field_json['fields'].first['name']
    field_json['fields'].first['name'] = format_field_name(field_json['fields'].first['name'])
    return unless field_json['fields'].first['fields'].first
    field_json['fields'].first['fields'].first['formserv_field_name'] = field_json['fields'].first['fields'].first['name']
    field_json['fields'].first['fields'].first['name'] = format_field_name(field_json['fields'].first['fields'].first['name'])
  end

  # formserv_field_name is name of the field present in formserv without any modifications. (Required for lookup_choices endpoint etc)
  def section_api_name(field_json)
    field_json['fields'].each_with_index do |section_field, ind|
      field_json['fields'][ind]['formserv_field_name'] = section_field['name']
      field_json['fields'][ind]['name'] = format_field_name(section_field['name'])
      nested_api_name(field_json['fields'][ind]) if field_json['fields'][ind]['fields'].present?
    end
  end

  # Process dependent fields and section fields
  def process_nested_fields(field_json, translate = false)
    field_json['fields'].each do |nested_field|
      nested_field['formserv_field_name'] = nested_field['name']
      nested_field['name'] = format_field_name(nested_field['name'])
      selected_fields = nested_field.dig('field_options', 'dependent') ? _parent_form.flat_dependent_fields : fields # to fetch the fields from dependent fields or section fields
      field = selected_fields.detect { |f| f.id.eql?(nested_field['id']) }
      next unless field

      nested_field['field_options'] = nested_field['field_options'].merge(field.field_options_for_api(strip: true, include_expression_details: false)) if nested_field['field_options']
      translate_field_attributes(field, nested_field) # if translate
      process_nested_fields(nested_field, translate) if nested_field['fields'].present? && (field.dependent? || field.has_section?)
    end
  end

  def translate_field_attributes(field, field_json)
    field_json['label'] = field.translated_label
    field_json['placeholder'] = field.translated_placeholder
    translate_choices(field, field_json['choices']) if field_json['choices'].present?
  end

  def translate_choices(field, choices)
    choices.each do |choice|
      choice['label'] = field.translate_choice_value(choice_value: choice['value'])
    end
  end

  def apply_translations_to_label_and_choices
    self.label = translated_label
    return if choices.blank?
    choices.each do |choice|
      choice.value = translate_choice_value(choice_value: choice.value)
    end
  end
  def choices_hash(translate = false, _workspace = Workspace.current)
    case field_type
      when 'custom_dropdown' then
      picklist_values.each_with_object({}) { |c, hash| hash[c.value] = translate ? translate_choice_value(choice_value: c.value) : c.value }
    when 'custom_multi_select_dropdown' then
      choices.each_with_object({}) { |c, hash| hash[c.id] = translate ? translate_choice_value(choice_value: c.value) : c.value  }
    when 'nested_field' then
      choices.each_with_object({}) { |c, hash| hash[c.value] = translate ? translate_choice_value(choice_value: c.value) : c.value }
    else
      {}
    end
  end

  def format_field_name(formserv_field_name)
    range_start = formserv_field_name.start_with?('cf_') ? 1 : 0
    range_end = (!Current.private_api? || formserv_field_name.ends_with?("_#{Account.current.id}")) ? -2 : -1 # For Public APIs we are always removing the suffix for now
    format_api_name(formserv_field_name, range_start, range_end)
  end

  def api_name (nested= false)
    range_end = (!Current.private_api? || name.ends_with?("_#{Account.current.id}")) ? -2 : -1 # For Public APIs we are always removing the suffix for now
    if name.start_with?("cf_")
      @api_name ||= format_api_name(name, (nested ? 2 : 1), range_end)
    else
      @api_name ||= format_api_name(name, 0, range_end)
    end
  end

  def to_mob_json(options = {})                    
    hsh = {}
    json_common_fields hsh,options
    hsh.delete :id
    hsh[:dom_type] = dom_type
    hsh[:nested_choices] = nested_choices
    hsh[:nested_levels] = nested_level_json
    hsh[:label] = CGI.unescapeHTML(label) if content_field? && label.present?
    if self.has_section?
      hsh[:sections] = section_field_json options, true
    end
    # Add searchable key for lookup fields. True if the field is searchable, False if not.
    if lookup_field?
      hsh[:searchable] = true
      if DATA_SOURCES_BY_TOKEN[:locations].eql?(data_source)
        # Location lookup field is not searchable and location tree is generated for choices.
        hsh[:searchable] = false
        @location_tree ||= location_tree_choice(Account.current.cmdb_locations.select(:id, :name, :ancestry).arrange(order: :name))
        hsh[:choices] = @location_tree
      end
    end
    {"item_field": hsh}
  end

  def date_field?
    field_type == 'custom_date'
  end

  def is_date_only?
    service_field_type == :custom_date_time && field_options["date_only"] == "true".freeze
  end

  def nested_choices_with_special_case(special_cases = [], t_flag = false)
    return [] unless dependent?

    special_cases = prepare_special_cases(special_cases)
    level2 = fields.first
    level3 = level2.fields.first

    (special_cases + choices).collect do |choice|
      process_choice(choice, special_cases, level2, level3, t_flag)
    end
  end

  def nested_level_json
    return unless dependent?
    nested_fields.each.with_index(2).collect do |n_f,index|
      hsh = {}
      #hsh[:id] = n_f.id
      hsh[:label] = n_f.label
      hsh[:name] = n_f.name
      hsh[:level] = index
      hsh[:field_type] = :nested_child
      hsh[:column_name] = n_f.column_name
      hsh
    end
  end

  def nodegroup_skip
    (field_options.blank? || field_options["visible_in_portal"].blank?) ? false : !field_options["visible_in_portal"].to_bool
  end
  
  def portal_field
    custom && !deleted && field_options[:displayed_to_requester] == "true".freeze && !archived?
  end

  def portal_approver_field
    custom && !deleted && approver_visible? && !archived?
  end

  # added below validation because section field got id by UI constructSectionData.
  # if any multiselect field has been added under section field, it wouldn't be considered here to validate count since ui generated id existing.

  # The below method will help us to check if new field is present outside section or new multiselect field is present inside section.
  def new_field?
    id.blank? || (new_field_exist? && root_field && root_field.field_options["section_info"].present?)
  end

  def number_field?
    type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number]
  end

  def lookup_field?
    type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint]
  end

  def multi_lookup_field?
    type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
  end

  def all_lookup_field?
    lookup_field? || multi_lookup_field?
  end

  def multi_select_dropdown?
    type == LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]
  end

  def multi_select_field?
    multi_lookup_field? || multi_select_dropdown?
  end

  def data_source
    return field_options[:data_source] if bo_lookup?
    field_options[:data_source].to_i
  end

  def bo_id
    return unless bo_lookup?
    field_options['bo_id']
  end

  def get_resource_field_name
   "Service Item"
  end

  def has_section?
    field_options[:isSection].present?
  end

  def section_field?
    parent_field.has_section?
  end

  def fetch_sec_field_by_id(val)
    sec_fields.detect { |f| f.id.eql?(val) }
  end

  def fetch_sec_field_with_content_field_by_id(val)
    sec_fields_with_content_fields.detect { |f| f.id.eql?(val) }
  end

  def fetch_portal_sec_field_by_id(val, is_public_approval_page = false)
    selected_fields = is_public_approval_page ? portal_sec_approver_fields : portal_sec_fields
    selected_fields.detect { |f| f.id.eql?(val) }
  end

  def fetch_portal_sec_field_with_content_field_by_id(val)
    portal_sec_fields_with_content_fields.detect { |f| f.id.eql?(val) }
  end

  def fetch_opted_choice(val)
    return [] unless val.present? && val.is_a?(String)
    value = CGI.unescapeHTML(val)
    self.choices.detect { |ch| CGI.unescapeHTML(ch.value).eql?(value) }.try(:dependent_ids).try(:[], :field) || []
  end

  def sec_fields(req = false)
    selected_fields = req ? portal_editable_fields : fields
    @sec_fields ||= selected_fields.select { |field| !field.deleted && !field.archived? && field.field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT }
  end

  def sec_fields_with_nested_fields(req = false)
    selected_fields = req ? portal_editable_fields : fields
    @sec_fields_with_nested_fields ||= selected_fields.map do |field|
      if !field.deleted && !field.archived? && field.field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT
        field.dependent? ? [field] + field.nested_fields : field
      end
    end.flatten.compact
  end

  def sec_fields_with_content_fields
    @sec_fields_with_content_fields ||= fields.select { |field| !field.deleted && !field.archived? }
  end

  def portal_sec_fields
    @portal_sec_fields ||= fields.select { |field| field.portal_field && field.field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT }
  end
  def portal_sec_approver_fields
    @portal_sec_approver_fields ||= fields.select { |field| field.portal_approver_field && field.field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT }
  end

  def portal_editable_fields
    fields.select { |field| field.requester_can_edit? }
  end

  def portal_sec_fields_with_content_fields
    @portal_sec_fields_with_content_fields ||= fields.select { |field| field.portal_field }
  end

  def fetch_sec_fields(req=false)
    req ? portal_sec_fields : sec_fields
  end

  def self.lookup_field_check(identifier)
    identifier.in?([LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]])
  end

  def im_required
    choices.count.positive?
  end

  def im_parent
    _parent_form
  end

  def im_visibility
  	false
  end

  # translation context is set at the item level
  # to call it we can use _parent_form
  # this will be set for all fields in the formserv gem
  delegate :translation_context, to: :_parent_form

  def multilingual_display_name
    display_name(110)
  end

  def data_source_label
    bo_lookup? ? data_source : DATA_SOURCES_TOKEN_BY_KEY[data_source.to_i]&.to_s
  end

  def active_choices
    choices.select { |choice| choice.id.present? }
  end

  def label_value
    content_field? ? field_options[:content_name] : label
  end

  # Returns the field name without the account_id suffix if present
  # e.g., "cf_text_field_123456" -> "cf_text_field" (if account_id is 123456)
  def name_without_account_id_suffix
    suffix = "_#{Account.current.id}"
    name.end_with?(suffix) ? name.chomp(suffix) : name
  end

  def revert_regex_validation_constraint_to_original
    validation_constraint = field_options['validation_constraint']

    return if validation_constraint.blank?
    return unless validation_constraint.match?(/regexMatch\((?:toString\()?\{\{/)

    # Extract pattern from regexMatch({{field_name}}, 'pattern')
    # Pattern: regexMatch(toString({{field_name}}), 'pattern') and regexMatch({{field_name}}, 'pattern') -> extract 'pattern'
    match = validation_constraint.match(/regexMatch\([^,]+,\s*['"](.*?)['"]\)/)
    return if match.blank?
    if override_applicable?
      reference['field_options']['validation_constraint'] = match[1]
    else
      field_options['validation_constraint'] = match[1]
    end
  end

  # Shared logic: extracts placeholders from validation_constraint and sets field_options['validation_expr'].
  # @param field_options [Hash] field_options hash (validation_constraint key as string or symbol)
  # @param strip [Boolean] If true, returns API-style names via format_field_name on the formserv name; if false, returns formserv names with account_id suffix.
  # @return [Hash, nil] field_options if constraint present and set, else nil
  def add_validation_expr_placeholders(field_options, strip: true)
    constraint = field_options['validation_constraint'] || field_options[:validation_constraint]
    return unless constraint

    field = { 'field_options' => { validation_constraint: constraint } }
    placeholders = extract_field_names_from_validation_constraint(field)

    placeholders_list = placeholders.map do |placeholder|
      formserv_field_name = "#{placeholder}_#{Account.current.id}"
      strip ? format_field_name(formserv_field_name) : formserv_field_name
    end.uniq

    field_options['validation_expr'] = { 'placeholders' => placeholders_list }
    field_options
  end

  private

  def prepare_special_cases(special_cases)
    special_cases.collect do |default|
      Catalog::ItemFormFieldChoice.new(
        value: default[0],
        dependent_ids: { choice: [] }
      )
    end
  end

  def add_validation_details(field_json)
    field_options = field_json['field_options']

    if field_options&.dig('validation_constraint').present?
      add_validation_expr_placeholders(field_options, strip: true)
    end

    return if field_json['fields'].blank?
    field_json['fields'].each do |nested_field|
      add_validation_details(nested_field)
    end
  end

  def process_choice(choice, special_cases, level2, level3, t_flag)
    current_special = determine_special_cases(choice, special_cases, level2)
    subcategory_values = process_subcategories(choice, current_special, level2, level3, t_flag)

    [
      choice.value,
      t_flag ? translate_choice_value(choice_value: choice.value) : choice.value,
      subcategory_values
    ]
  end

  def determine_special_cases(choice, special_cases, level)
    if sub_picklist_values(level, choice.dependent_ids[:choice]).empty? &&
       special_cases.map(&:value).exclude?(choice.value)
      []
    else
      special_cases.select { |sp| sp.value == choice.value }.presence || special_cases
    end
  end

  def process_subcategories(choice, current_special, level2, level3, t_flag)
    (current_special + sub_picklist_values(level2, choice.dependent_ids[:choice])).collect do |sub_choice|
      sub_special = determine_special_cases(sub_choice, current_special, level3)
      item_values = process_items(sub_choice, sub_special, level3, t_flag)

      [
        sub_choice.value,
        t_flag ? level2.translate_choice_value(choice_value: sub_choice.value) : sub_choice.value,
        item_values
      ]
    end
  end

  def process_items(sub_choice, current_special, level3, t_flag)
    (current_special + sub_picklist_values(level3, sub_choice.dependent_ids[:choice])).collect do |item|
      [
        item.value,
        (t_flag && level3.present?) ? level3.translate_choice_value(choice_value: item.value) : item.value
      ]
    end
  end

  def static_rich_text_field_name(label) # storing static_rich_text field Field name in metafield
    "cf_#{label.strip.gsub(/\s/, '_').gsub(/\W/, '').gsub(/[^ _0-9a-zA-Z]+/, "").downcase}".squeeze("_")
  end

  def append_digit_prefix
    if %w(custom_multi_select_dropdown custom_multi_lookup).include?(field_type)
      name.insert(0, DIGIT_PREFIX)
    elsif dependent? && parent_field && column_name && !section_field?
      name.insert(6, DIGIT_PREFIX)
    else
      name.insert(3, DIGIT_PREFIX)
    end
  end

  def json_common_fields hsh,options,nested = false
    hsh[:created_at] = Time.zone.parse created_at
    hsh[:deleted] = deleted
    hsh[:description] = nil
    hsh[:id] = id
    hsh[:label] = options[:translate] ? translated_label : label
    hsh[:name] = options[:api_v2] ? api_name(nested) : name
    hsh[:updated_at] = Time.zone.parse updated_at
    if nested
      hsh[:item_field_id] = options[:root_id]
      hsh[:level] = options[:level]
    else
      hsh[:field_options] = field_options.merge({placeholder: options[:translate] ? translated_placeholder : placeholder})
      hsh[:visible_in_portal] = (hsh[:field_options].delete "visible_in_portal").to_bool if hsh.dig(:field_options, 'visible_in_portal').present?
      date_only = hsh[:field_options]["date_only"]
      hsh[:field_options]["date_only"]= date_only.to_bool if date_only
      hsh[:field_options].delete "dependent" if dependent?
      hsh[:field_type] = field_type
      hsh[:type] = type if options[:includes]&.include?('custom_fields')
      hsh[:item_id] = form_id
      hsh[:position] = position
      hsh[:required] = required
      unless options[:skip_choices]
        hsh[:choices] = case hsh[:field_type].to_sym
        when :custom_dropdown
          hsh[:choice_obj] = choices.collect { |c| { id: c.id, value: c.value } }
          choices.collect { |c| [c.value, c.value] }
        when :custom_multi_select_dropdown
          hsh[:choice_obj] = choices.collect { |c| { id: c.id, value: c.value } }
          choices.collect { |c| [c.value, c.id] }
        else
          [].freeze
        end
      end
    end
    hsh[:archived] = (hsh.dig(:field_options, 'archived') == 'true' || false)
    hsh[:reference] = reference
  end

  def section_field_json options={}, is_mobile = false
    sec_fields = self.choices.each_with_object([]) do |ch, arr|
      next unless ch.try(:dependent_ids).try(:[],:field)
      ch_fields = ch.dependent_ids[:field].each_with_object([]) do |f_id, f_arr|
        sec_field = options[:requester] ? fetch_portal_sec_field_with_content_field_by_id(f_id) : fetch_sec_field_with_content_field_by_id(f_id)
        next unless sec_field
        f_arr << (is_mobile ? sec_field.to_mob_json : sec_field.as_json(old_format: true, api_v2: options[:api_v2], skip_choices: options[:skip_choices], translate: options[:translate], include_formula_metadata: options[:include_formula_metadata]))
      end
      ch_value = options[:translate] ? translate_choice_value(choice_value: ch.value) : ch.value
      arr << { name: ch_value, fields: ch_fields }
    end
  end

  def nested_field_json options
    return [] unless dependent?
    levels = []
    nested_fields.each_with_index do |n_f,index|
      levels << n_f.as_json(nested: true, level: index + 2, old_format: true, root_id: id, api_v2: options[:api_v2], translate: options[:translate])
    end 
    levels
  end

  def sub_picklist_values field, dep_ids
    field ? (field.choices.select {|choice| choice.id.in?(dep_ids)}) : []
  end

  # INVALID_CHOICE_ID ('_0') was getting created for choice in same dropdown field due to a bug.
  # value will be set to id only when id is '_0'. To be removed once display_id migration is done
  # so we will replace id with value only if id is ('_0')
  def set_choice_id!(choices)
    choices.each { |choice| choice["id"] = choice['value'] if choice['id'].eql?(INVALID_CHOICE_ID) }
  end

  def multiselect_field_limit
    ms_field_count = find_existing_multiselect_fields.count
    errors.add(label.to_sym, 'Max custom fields reached') if ms_field_count >= MULTISELECT_FIELD_LIMIT
  end

  def new_field_exist?
    !find_existing_multiselect_fields[column_name]
  end

  def find_existing_multiselect_fields
    @parent_form.existing_multi_select_fields
  end

  def sublevel_choices(field, fieldchoice, subfield)
    field.safe_send(:sub_picklist_values, subfield, fieldchoice.dependent_ids[:choice])
  end

  def formatted_dropdown_choice(choice, columns)
    columns.each_with_object({}) do |column, result|
      result[column] = choice.send(column) if choice.respond_to?(column)
    end
  end

  def im_api_name
    field_options['im_api_name'] || field_im_api_name
  end

  def set_im_api_name
    return if field_options['im_api_name'].present? || _parent_form.api_name.blank?
    field_options.merge!({ im_api_name: field_im_api_name })
  end

  def field_im_api_name
    f_api_name = [_parent_form.api_name, self.class.api_name_formator(display_name)].compact.join(::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR)
    f_count = _parent_form.flat_fields.select { |field| field.field_options['im_api_name'].present? && field.field_options['im_api_name'].start_with?("#{f_api_name}") }.count
    return f_api_name if f_count.zero?
    "#{f_api_name}__#{f_count.to_s(16)}"
  end

  def set_field_choices_api_name
    return unless _parent_form.api_name.present? && root_field.blank? && (field_type.in?(%w(custom_dropdown custom_multi_select_dropdown nested_field)))

    set_choices_api_name(self)

    return unless has_section?

    sec_fields.each do |field|
      set_choices_api_name(field)
    end
  end

  def set_choices_api_name(level1)
    return unless level1.field_type.in?(%w(custom_dropdown custom_multi_select_dropdown nested_field))

    level2 = (level1.fields || []).first
    level3 = level2 && (level2.fields || []).first
    @choice_api_names = fetch_all_choice_api_name(level1)

    level1.choices.each do |choice|
      api_name = "#{level1.safe_send(:im_api_name)}#{::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR}#{trim_api_name(self.class.api_name_formator(choice.value), length: 30)}"
      choice.api_name ||= generate_choice_api_name(api_name, 0)
      next if choice.dependent_ids.blank?

      sub_picklist_values(level2, choice.dependent_choice_ids).each do |l2_choice|
        api_name = "#{choice.api_name}#{::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR}#{trim_api_name(self.class.api_name_formator(l2_choice.value), length: 30)}"
        l2_choice.api_name ||= generate_choice_api_name(api_name, 0)
        next if l2_choice.dependent_ids.blank?

        sub_picklist_values(level3, l2_choice.dependent_choice_ids).each do |l3_choice|
          api_name = "#{l2_choice.api_name}#{::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR}#{trim_api_name(self.class.api_name_formator(l3_choice.value), length: 30)}"
          l3_choice.api_name ||= generate_choice_api_name(api_name, 0)
        end
      end
    end

    @choice_api_names = nil
  end

  def fetch_all_choice_api_name(level1)
    level2 = (level1.fields || []).first
    level3 = level2 && (level2.fields || []).first

    api_names = (level1.choices || []).collect(&:api_name)
    api_names.concat((level2.choices || []).collect(&:api_name)) if level2.present?
    api_names.concat((level3.choices || []).collect(&:api_name)) if level3.present?

    api_names
  end

  def generate_choice_api_name(api_name, count)
    curr_api_name = (count > 0) ? "#{api_name}#{::InstanceManagementConcerns::ApiNameGenerator::API_NAME_INCREMENT_SEPARATOR}#{count}" : api_name
    unless curr_api_name.in?(@choice_api_names)
      @choice_api_names << curr_api_name
      return curr_api_name
    end

    count += 1
    generate_choice_api_name(api_name, count)
  end

  def display_name(name_length = 70)
    name.ends_with?("_#{Account.current.id}") ? trim_api_name(name.sub(/_[^_]+\z/, ''), length: name_length) : trim_api_name(name, length: name_length)
  end

  def config_module_type
    :CatalogItemFormFieldConfiguration
  end

  def set_required_options(options)
    options[:displayed_to_approver] = options[:displayed_to_requester] unless options.key?(:displayed_to_approver)
    options[:requester_can_edit] = 'false' if options[:formula] == 'true'
    options
  end
end
