module Import::FreshdeskCustomField

  CHARACTER_FIELDS = (1..80).collect { |n| "ffs_#{"%02d" % n}" }
  NUMBER_FIELDS = (1..20).collect { |n| "ff_int#{"%02d" % n}" }
  DATE_FIELDS = (1..10).collect { |n| "ff_date#{"%02d" % n}" }
  CHECKBOX_FIELDS = (1..10).collect { |n| "ff_boolean#{"%02d" % n}" }
  TEXT_FIELDS = (1..10).collect { |n| "ff_text#{"%02d" % n}" }
  DECIMAL_FIELDS = (1..10).collect { |n| "ff_decimal#{"%02d" % n}" }

    FIELD_COLUMN_MAPPING = {
      "text"      => [["text" , "dropdown"], CHARACTER_FIELDS],
      "dropdown"  => [["text" , "dropdown"], CHARACTER_FIELDS],
      "number"    => ["number", NUMBER_FIELDS],
      "checkbox"  => ["checkbox", CHECKBOX_FIELDS],
      "date"      => ["date", DATE_FIELDS],
      "paragraph" => ["paragraph", TEXT_FIELDS],
      "decimal"   => ["decimal", DECIMAL_FIELDS]
    }


  def create_field_fd_fs(field_details, account = current_account, context = Workspace.current)
    # skipping unsupported fields from FS
    return if FIELD_COLUMN_MAPPING[field_details[:type]].nil?
    if field_details[:field_type] == "nested_field"
      old_field = scoper(context).find_by(name: new_flexifield_alias(field_details[:name], account))
      if old_field
        #rename level1
        old_name = old_field.name
        old_field.update_attribute(:name,"original_#{old_field.name}")
        old_field.flexifield_def_entry.update_attribute(:flexifield_alias,"original_#{old_name}")
        #rename its level 2 and 3 alias both in nested fields and flexifielddef entry
        old_field.nested_ticket_fields.each do |nested_field|
          old_name = nested_field.name
          nested_field.update_attribute(:name,"original_#{old_name}")
          nested_field.flexifield_def_entry.update_attribute(:flexifield_alias,"original_#{old_name}")
        end
      end
    end

    field_details.delete(:id)
    nested_fields =field_details.delete(:nested_ticket_field)

    ticket_field = process_field(field_details, account, context)
    return if ticket_field.nil?

    if ticket_field.field_type == "nested_field"
      nested_fields.each do |nested_field|
        nested_field.symbolize_keys!
        is_saved = create_nested_field(ticket_field, nested_field, account)
        ticket_field.destroy and return unless is_saved
      end
    end

  end

  def process_field(field_details, account = Account.current, context = Workspace.current)
    ticket_field = scoper(context).build(field_details.slice(*Import::CustomField::TICKET_FIELD_ACCESSIBLE_KEYS))

    if ticket_field.non_filterable_field?
      ticket_field.name = new_flexifield_alias(field_details[:name], account)
    else
      ff_prop = ff_meta_data(field_details, account)
      ff_def_entry = FlexifieldDefEntry.new
      ff_prop.each { |column, value| ff_def_entry.send(:write_attribute, column, value) }
      ticket_field.name = ff_def_entry.flexifield_alias
      ticket_field.flexifield_def_entry = ff_def_entry
    end
    # ticket_field.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    ticket_field.workspace_id = field_details[:workspace_id] || context.try(:display_id) || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    ticket_field.build_field_mapping(field_details)
    @invalid_fields.push(ticket_field) and return unless ticket_field.save
    ticket_field
  end

  def scoper(context = current_account)
    context.ticket_fields
  end

  def ff_meta_data(field_details, account=current_account)
    type = field_details.delete(:type)
    ff_def = account.flexi_field_defs.first
    {
      flexifield_def_id: ff_def.id,
      flexifield_coltype: type,
      flexifield_alias: new_flexifield_alias(field_details[:name], account),
      flexifield_order: field_details[:position], # ofc. there'll be gaps.
      import_id: field_details.delete(:import_id),
      workspace_id: field_details[:workspace_id] || Workspace.current.try(:display_id) || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    }
  end

  def new_flexifield_alias name,account
    #create flexifield_alias the same as that in the export file, replacing the account id
    freshdesk_id = (name.match /(\d*$)/).captures[0]
    name.sub freshdesk_id,(account.id).to_s
  end

  def create_nested_field(ticket_field, nested_field, account=current_account)
      nested_field[:type] = "dropdown"
      nested_field[:position] = 1
      nested_field[:workspace_id] = ticket_field.workspace_id
      incorrect_data = (nested_field[:label].blank? || nested_field[:type].blank? || nested_field[:level].blank?)

      @invalid_fields.push(ticket_field) and ticket_field.errors.add(:base, "Incorrect values for level 2 and level 3 for dependant field") and return false if incorrect_data
      nested_ff_def_entry = FlexifieldDefEntry.new ff_meta_data(nested_field,account)
      nested_field.delete(:id)
      nested_field.delete(:position)
      nested_ticket_field = ticket_field.nested_ticket_fields.build(nested_field.slice(*Import::CustomField::TICKET_NESTED_FIELD_ACCESSIBLE_KEYS))
      nested_ticket_field.name = nested_ff_def_entry.flexifield_alias
      nested_ticket_field.account = account
      nested_ticket_field.flexifield_def_entry = nested_ff_def_entry
      is_saved = nested_ticket_field.save
      @invalid_fields.push(nested_ticket_field) unless is_saved
      is_saved
  end

end
