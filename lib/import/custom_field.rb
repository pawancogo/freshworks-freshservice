# encoding: utf-8

module Import::CustomField
  
  ZENDESK_FIELD_TYPES = {
    'FieldCheckbox' => 'checkbox',
    'FieldText' => 'text',
    'FieldTagger' => 'dropdown',
    'FieldInteger' => 'number',
    'FieldTextarea' => 'paragraph',
    'FieldDecimal' => 'decimal',
    'FieldContent' => 'content',
    'FieldMultiselect' => 'multi_select_dropdown'
  }

  CHAR_DROP_DOWN_LIMIT = 80
  NUMBER_FIELDS_LIMIT = 20
  DATE_FIELDS_LIMIT = 10
  CHECKBOX_FIELDS_LIMIT = 10
  TEXT_FIELDS_LIMIT =  10
  DECIMAL_FIELDS_LIMIT = 10
  MS_FIELD_LIMIT = 30
  SECTION_LIMIT = 5

  JSON_FIELD_DATA_COLUMNS = Set.new(%w(text_blob paragraph_blob multi_dropdown_data))

  PREFIX_KEY_FIELDS = {'custom_multi_select_dropdown' => 'msf_', 'custom_multi_lookup' => 'msf_', 'custom_lookup' => 'lf_'}.freeze
  MSF_VIR_COL_PREFIX = { ticket: 'mstf_', gf_ticket: 'gf_mstf_', gf_change: 'gf_mscf' }.freeze
  LF_VIR_COL_PREFIX = 'lf_bigint_'.freeze
  GF_LF_VIR_COL_PREFIX = 'gf_lf_bigint_'.freeze
  NON_FF_VIR_COL_PREFIX = { text: 'ctf_', paragraph: 'cpf_', global_text: 'gf_ctf_', global_paragraph: 'gf_cpf_' }.freeze
  NON_FF_OLD_COL_PREFIX = { text: 'ffs_', paragraph: 'ff_text' }.freeze
  MULTISELECT_TYPES = %w(custom_multi_select_dropdown custom_multi_lookup).freeze
  NON_FILTERABLE_FIELD_TYPES = %w(custom_text custom_paragraph).freeze
  DROPDOWN_TYPES = %w(nested_field custom_dropdown).freeze
  LOOKUP_TYPES = %w(custom_lookup custom_multi_lookup).freeze
  GLOBAL_COMMON_PREFIX = 'gf_'

  NON_FLEXI_LIMITS = {
    custom_lookup: 20,
    custom_multi_lookup: MS_FIELD_LIMIT,
    custom_multi_select_dropdown: MS_FIELD_LIMIT,
    custom_content: 50,
    custom_text: {
      standard: 150,
      special: 150
    },
    custom_paragraph: {
      standard: 50,
      special: 170
    }
  }.freeze

  # can be removed after merging with FIELD_COLUMN_MAPPING
  NEW_FLEXIFIELD_LIMITS = {
    dropdown: 150,
    date: 25
  }.deep_freeze

  MAX_LENGTH_MINI_PARAGRAPH = 3000
  NESTED_FIELD_CHOICES_LIMIT = 15000

  CHARACTER_FIELDS = (1..CHAR_DROP_DOWN_LIMIT).collect { |n| "#{NON_FF_OLD_COL_PREFIX[:text]}#{"%02d" % n}" }.freeze
  NUMBER_FIELDS = (1..NUMBER_FIELDS_LIMIT).collect { |n| "ff_int#{"%02d" % n}" }.freeze
  DATE_FIELDS = (1..DATE_FIELDS_LIMIT).collect { |n| "ff_date#{"%02d" % n}" }.freeze
  CHECKBOX_FIELDS = (1..CHECKBOX_FIELDS_LIMIT).collect { |n| "ff_boolean#{"%02d" % n}" }.freeze
  TEXT_FIELDS = (1..TEXT_FIELDS_LIMIT).collect { |n| "#{NON_FF_OLD_COL_PREFIX[:paragraph]}#{"%02d" % n}" }.freeze
  DECIMAL_FIELDS = (1..DECIMAL_FIELDS_LIMIT).collect { |n| "ff_decimal#{"%02d" % n}" }.freeze
  MS_FIELDS = (1..MS_FIELD_LIMIT).collect { |n| "#{MSF_VIR_COL_PREFIX[:ticket]}#{"%02d" % n}" }.freeze
  GLOBAL_FIELD_PREFIX = {nested_field: 'gf_string_'}

  NON_FLEXIFIELDS = {
    custom_multi_lookup: MS_FIELDS,
    custom_multi_select_dropdown: MS_FIELDS,
    custom_lookup: (1..NON_FLEXI_LIMITS[:custom_lookup]).collect { |n| "#{LF_VIR_COL_PREFIX}#{"%02d" % n}" }.freeze,
    custom_text: (1..NON_FLEXI_LIMITS[:custom_text][:standard]).collect { |n| "#{NON_FF_VIR_COL_PREFIX[:text]}#{"%02d" % n}" }.freeze,
    custom_paragraph: (1..NON_FLEXI_LIMITS[:custom_paragraph][:standard]).collect { |n| "#{NON_FF_VIR_COL_PREFIX[:paragraph]}#{"%02d" % n}" }.freeze
  }.freeze

  NON_FLEXIFIELDS_COLUMNS_SPECIAL_LIMITS = {
    custom_text: (1..NON_FLEXI_LIMITS[:custom_text][:special]).collect { |n| "#{NON_FF_VIR_COL_PREFIX[:text]}#{"%02d" % n}" }.freeze,
    custom_paragraph: (1..NON_FLEXI_LIMITS[:custom_paragraph][:special]).collect { |n| "#{NON_FF_VIR_COL_PREFIX[:paragraph]}#{"%02d" % n}" }.freeze
  }.freeze

  FLEXIFIELDS_COLUMNS_SPECIAL_LIMITS = {
    dropdown: (1..NEW_FLEXIFIELD_LIMITS[:dropdown]).collect { |n| "#{NON_FF_OLD_COL_PREFIX[:text]}#{"%02d" % n}" }.freeze,
    date: (1..NEW_FLEXIFIELD_LIMITS[:date]).collect { |n| "ff_date#{"%02d" % n}" }.freeze
  }.deep_freeze

  NON_SERIALIZED_PARAGRAPH_FIELDS = NON_FLEXIFIELDS[:custom_paragraph][0...10].freeze

  # Whenever you add new fields here, ensure that you add it in search indexing.
  FIELD_COLUMN_MAPPING = {
    "text"         => [["text" , "dropdown"], CHARACTER_FIELDS],
    "dropdown"     => [["text" , "dropdown"], CHARACTER_FIELDS],
    "number"       => ["number", NUMBER_FIELDS],
    "checkbox"     => ["checkbox", CHECKBOX_FIELDS],
    "date"         => ["date", DATE_FIELDS],
    "paragraph"    => ["paragraph", TEXT_FIELDS],
    "decimal"      => ["decimal", DECIMAL_FIELDS]
  }.freeze

  VISIBLE_IN_APPROVALS_PAGE = 'visible_in_approvals_page'.freeze

  GLOBAL_FIELD_LIMITS = {
    multiselect: 20, # multi_lookup and multi_select_dropdown
    custom_paragraph: 10,
    custom_lookup: 10,
    custom_number: 10,
    custom_decimal: 10,
    custom_date: 10,
    custom_checkbox: 10,
    custom_multi_lookup: 20,
    custom_multi_select_dropdown: 20,
    custom_text: 30,
    custom_dropdown: 30,
    nested_field: 30,
    custom_content: 50
  }

  GLOBAL_FIELD_COLUMNS = {
    custom_multi_lookup: (1..GLOBAL_FIELD_LIMITS[:custom_multi_lookup]).collect { |n| "gf_mstf_#{"%02d" % n}" }.freeze,
    custom_multi_select_dropdown: (1..GLOBAL_FIELD_LIMITS[:custom_multi_select_dropdown]).collect { |n| "gf_mstf_#{"%02d" % n}" }.freeze,
    custom_text: (1..GLOBAL_FIELD_LIMITS[:custom_text]).collect { |n| "gf_ctf_#{"%02d" % n}" }.freeze,
    custom_paragraph: (1..GLOBAL_FIELD_LIMITS[:custom_paragraph]).collect { |n| "gf_cpf_#{"%02d" % n}" }.freeze,
    custom_lookup: (1..GLOBAL_FIELD_LIMITS[:custom_lookup]).collect { |n| "gf_lf_bigint_#{"%02d" % n}" }.freeze,
    custom_number: (1..GLOBAL_FIELD_LIMITS[:custom_number]).collect { |n| "gf_int_#{"%02d" % n}" }.freeze,
    custom_decimal: (1..GLOBAL_FIELD_LIMITS[:custom_decimal]).collect { |n| "gf_decimal_#{"%02d" % n}" }.freeze,
    custom_date: (1..GLOBAL_FIELD_LIMITS[:custom_date]).collect { |n| "gf_date_#{"%02d" % n}" }.freeze,
    custom_checkbox: (1..GLOBAL_FIELD_LIMITS[:custom_checkbox]).collect { |n| "gf_boolean_#{"%02d" % n}" }.freeze,
    custom_dropdown: (1..GLOBAL_FIELD_LIMITS[:custom_dropdown]).collect { |n| "gf_string_#{"%02d" % n}" }.freeze,
    nested_field: (1..GLOBAL_FIELD_LIMITS[:nested_field]).collect { |n| "gf_string_#{"%02d" % n}" }.freeze
  }

  TICKET_FIELD_ACCESSIBLE_KEYS = [
    :name, :label, :label_in_portal, :description, :field_type, :position, :required,
    :visible_in_portal, :editable_in_portal, :required_in_portal, :required_for_closure,
    :flexifield_def_entry_id, :field_options, :default, :deleted, :api_name, :level, :parent_id, :prefered_ff_col,
    :import_id, :choices, :picklist_values_attributes, :workspace_id, :ticket_statuses_attributes,
    :nested_fields_attributes, :ws_field_mappings_attributes, :state, :field_choice_ws_mappings_attributes
  ]
  TICKET_NESTED_FIELD_ACCESSIBLE_KEYS = [:name, :label, :label_in_portal, :description, :level,
    :workspace_id, :flexifield_def_entry_id, :ticket_field_id, :prefered_ff_col, :state, :deleted, :api_name]
  HELPDESK_PICKLIST_ACCESSIBLE_KEYS = %i(value choices position api_name parent_module sub_picklist_values_attributes _destroy id virtual_id display_id).freeze
  HELPDESK_TICKET_STATUS_KEYS = %i(name customer_display_name stop_sla_timer deleted is_default ticket_field_id position api_name  _destroy id status_id virtual_id).freeze
  SECTION_FIELD_ACCESSIBLE_KEYS = %i(base_field_id base_field_type position)

  def import_flexifields (base_dir, account = current_account)
    doc = REXML::Document.new(File.new(File.join(base_dir, "ticket_fields.xml")))
    ff_def = account.ticket_field_def
    @invalid_fields = []
    
    REXML::XPath.each(doc,'//record') do |record|
      field_type = record.elements["type"].text
      import_id = record.elements["id"].text
      import_entry = scoper(account).all_custom_fields.find_by(import_id: import_id)
      next if import_entry.present?
      next unless (field_type = ZENDESK_FIELD_TYPES[field_type])
      field_prop = {
        :type => field_type,
        :field_type => "custom_#{field_type}",
        :label => record.elements["title"].text,
        :required => record.elements["is-required"].text,
        :visible_in_portal => record.elements["is-visible-in-portal"].text,
        :editable_in_portal => record.elements["is-editable-in-portal"].text,
        :required_in_portal => record.elements["is-required-in-portal"].text,
        :position => 100, #Heck #$%^^
        :import_id => import_id,
        :description => record.elements["description"].text
        }

      if field_prop[:field_type] == 'custom_dropdown' || field_prop[:field_type] == 'custom_multi_select_dropdown'
        field_prop[:picklist_values_attributes] = record.elements.collect("custom-field-options/custom-field-option") do |op|
          {:value => op.elements["name"].text}
        end
      else
        field_prop[:choices] = record.elements.collect("custom-field-options/custom-field-option") do |op|
          [op.elements["name"].text]
        end
      end
      create_field field_prop, account
    end
  end

  def create_field(field_details , account=current_account)
    field_details.delete(:id)
    whitelist_picklist_attributes(field_details)
    ticket_field = scoper(account).build(field_details.slice(*TICKET_FIELD_ACCESSIBLE_KEYS))
    ticket_field.workspace_id = Workspace.current&.display_id
    ticket_field.build_field_mapping(field_details)
    if field_details[:type].eql?('content') || PREFIX_KEY_FIELDS.key?(field_details[:field_type]) || ticket_field.non_filterable_field? || ticket_field.global_field_preferred_col?
      fld_name = field_name(field_details[:label], account, field_details[:field_type])
      nested_fields = field_details.delete(:levels) if field_details[:field_type].eql?('nested_field')
      ticket_field.name = fld_name
    else
      ff_def_entry = FlexifieldDefEntry.new ff_meta_data(field_details, account)
      nested_fields = field_details.delete(:levels)
      ticket_field.name = ff_def_entry.flexifield_alias
      ticket_field.flexifield_def_entry = ff_def_entry
    end

    # Use validator for field validation
    validator = Field::ItilField::Validators::TicketFieldValidation.new
    validator.validate(ticket_field, ticket_field_and_nested_field_info, field_details, unique_label: true)

    if ticket_field.errors.messages.empty? && ticket_field.save
      add_field_names_and_labels(ticket_field)
    else
      @invalid_fields.push(ticket_field) and return
    end

    if ticket_field.field_type == "nested_field"
      (nested_fields || []).each do |nested_field|
        nested_field.symbolize_keys!
        nested_field.delete(:action)
        is_saved = create_nested_field(ticket_field, nested_field, account)
        unless is_saved
          ticket_field.destroy
          @tkt_field_id_alias_hash = nil
          current_account.reload
          return
        end
      end
    end
  end

  def update_custom_field(custom_field, field_params)
    return false unless validate_field_labels(custom_field, field_params)

    custom_field.update(field_params.slice(*TICKET_FIELD_ACCESSIBLE_KEYS))
  end

  def scoper(account = current_account)
    Workspace.current.ticket_fields
  end

  def optimized_scoper(account = Workspace.current)
    account.ticket_fields_only
  end

  def ff_meta_data(field_details, account=current_account)
    type = field_details.delete(:type)
    ff_def = account.ticket_field_def
    ff_meta = {
      :flexifield_def_id => ff_def.id,
      :flexifield_coltype => type,
      :flexifield_alias => field_name(field_details[:label], account),
      :flexifield_order => field_details[:position], #ofc. there'll be gaps.
      import_id: field_details.delete(:import_id),
    }
    ff_meta[:workspace_id] = Workspace.current.display_id
    ff_meta
  end

  def create_nested_field(ticket_field, nested_field, account=current_account)
      incorrect_data = (nested_field[:label].blank? || nested_field[:type].blank? || nested_field[:level].blank?)

      @invalid_fields.push(ticket_field) and ticket_field.errors.add(:base,"Incorrect values for level 2 and level 3 for dependant field") and return false if incorrect_data
      nested_ff_def_entry = FlexifieldDefEntry.new ff_meta_data(nested_field, account) unless Workspace.current.try(:global_workspace?)
      nested_field.delete(:id)
      nested_field.delete(:position)
      nested_ticket_field = ticket_field.nested_ticket_fields.build(nested_field.slice(*TICKET_NESTED_FIELD_ACCESSIBLE_KEYS))
      nested_ticket_field.account = account
      nested_ticket_field.workspace_id = Workspace.current.display_id
      if nested_ticket_field.workspace.try(:global_workspace?)
        nested_ticket_field.name = field_name(nested_field[:label], account)
      else
        nested_ticket_field.name = nested_ff_def_entry.flexifield_alias
        nested_ticket_field.flexifield_def_entry = nested_ff_def_entry
      end
      if ticket_field_and_nested_field_info[:names].include?(nested_ticket_field.name)
        nested_ticket_field.errors.add(:base, I18n.t('common_activities.custom_field_error'))
        @invalid_fields.push(nested_ticket_field) and return false
      end

      validator = Field::ItilField::Validators::TicketFieldValidation.new
      validator.validate_duplicate_label(nested_ticket_field, ticket_field_and_nested_field_info)
      validator.validate_duplicate_requester_label(nested_ticket_field, ticket_field_and_nested_field_info)
      @invalid_fields.push(nested_ticket_field) and return false if nested_ticket_field.errors.present?

      is_saved = nested_ticket_field.save
      @invalid_fields.push(nested_ticket_field) and return false unless is_saved

      add_field_names_and_labels(nested_ticket_field)
      is_saved
  end

  def field_name(label, account = current_account, type = nil)
    # Generate unique field name using the field name generator
    prefix = PREFIX_KEY_FIELDS[type]
    name_generator = Field::FieldNameGenerator.new(ticket_field_and_nested_field_info[:names], { suffix: "_#{account.id}", prefix: prefix, unique_name: true })
    name_generator.generate(label)
  end

  private

  def whitelist_picklist_attributes(field_details)
    return if field_details[:picklist_values_attributes].blank?
    accessible_keys = HELPDESK_PICKLIST_ACCESSIBLE_KEYS.map(&:to_s)
    field_details[:picklist_values_attributes].map! { |picklist_hash| picklist_hash.extract!(*accessible_keys) }
  end

  def validate_field_labels(custom_field, field_params)
    validator = Field::ItilField::Validators::TicketFieldValidation.new

    if label_changed?(custom_field, field_params, :label)
      validator.validate_duplicate_label(custom_field, ticket_field_and_nested_field_info, field_params[:label])
      return false if custom_field.errors.any?
    end

    if label_changed?(custom_field, field_params, :label_in_portal)
      validator.validate_duplicate_requester_label(custom_field, ticket_field_and_nested_field_info, field_params[:label_in_portal])
      return false if custom_field.errors.any?
    end

    return true unless custom_field.nested_field? && field_params[:nested_fields_attributes]

    validate_nested_field_labels(custom_field, field_params[:nested_fields_attributes], validator)
  end

  def validate_nested_field_labels(custom_field, nested_fields_attributes, validator)
    existing_labels = custom_field.nested_levels.filter_map { |nf| nf[:label] }
    existing_requester_labels = custom_field.nested_levels.filter_map { |nf| nf[:label_in_portal] }

    nested_fields_attributes.each do |nested_field_params|
      validator.validate_duplicate_label(custom_field, ticket_field_and_nested_field_info, nested_field_params[:label]) if nested_label_changed?(existing_labels, nested_field_params, :label)
      validator.validate_duplicate_requester_label(custom_field, ticket_field_and_nested_field_info, nested_field_params[:label_in_portal]) if nested_label_changed?(existing_requester_labels, nested_field_params, :label_in_portal)

      return false if custom_field.errors.any?
    end

    true
  end

  def label_changed?(custom_field, field_params, label_key)
    field_params[label_key].present? && !field_params[label_key].eql?(custom_field.public_send(label_key))
  end

  def nested_label_changed?(existing_labels, nested_field_params, label_key)
    nested_field_params[label_key].present? && !existing_labels.include?(nested_field_params[label_key])
  end

  def ticket_field_and_nested_field_info(account = Account.current)
    return @ticket_field_and_nested_field_info if @ticket_field_and_nested_field_info.present?

    @ticket_field_and_nested_field_info = { names: [], labels: Set.new, requester_labels: Set.new }

    Workspace.bound_identifier.ticket_fields_from_cache.each do |field|
      add_ticket_field_info(field, account)
    end

    @ticket_field_and_nested_field_info
  end

  def add_ticket_field_info(field, account)
    add_field_names_and_labels(field)
    add_nested_field_info(field) if field.nested_field? || field.category_field?
  end

  def add_nested_field_info(field)
    field.nested_ticket_fields.each do |nested_field|
      add_field_names_and_labels(nested_field)
    end
  end

  def add_field_names_and_labels(field)
    @ticket_field_and_nested_field_info[:names] << field.name
    @ticket_field_and_nested_field_info[:labels] << field.label.downcase
    @ticket_field_and_nested_field_info[:requester_labels] << field.label_in_portal.downcase
  end
end
