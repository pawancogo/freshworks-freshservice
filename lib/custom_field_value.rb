module CustomFieldValue
	def update_field_values(attr,position,module_name = "itil",field_table = "itil_statuses",s_id = "status_id")
    attr[:position] = position+1
    attr.symbolize_keys! if attr.respond_to?(:symbolize_keys!)
    t_s = nil
    index = -1
    send(field_table).each do |st|
      index = index+1
      if(st.send(s_id) == attr[s_id.to_sym])
        t_s = st
        break
      elsif((st.name).casecmp(attr[:name]) == 0 and st.deleted?)
        t_s = st
      	t_s.deleted = false # restore the deleted asset_state if the user adds the state with the same name
      	break
	    end
    end

    attr.delete(s_id.to_sym) unless skip_status_id_deletion_from_attributes?
    unless t_s.nil?
      t_s.attributes = attr
	    send("validate_default_#{module_name}_values", t_s)#(t_s,module_name,field_type,s_id)
      send(field_table).to_a[index] = t_s
    else
      return if(attr[:deleted]) 
      t_s = send(field_table).build() 
      t_s.attributes = attr
      t_s.account = account
    end
    t_s.save
  end

  def run_through_picklists(choices, picklists, parent, is_category_field=false)
    # TODO: refactor to avoid checking for instance type and create a model method to decided the control flow
    return run_thru_picklist_hash(choices, picklists, parent, is_category_field, 1) if !instance_of?(Cmdb::CiTypeField)
    choices.each_with_index do |choice, index|
      pl_value = choice[0]
      current_tree = picklists.detect { |p| p.value == pl_value }
      if current_tree
        current_tree.position = index + 1
        if choice[2] 
          run_through_picklists(choice[2], current_tree.sub_picklist_values.to_a, current_tree, is_category_field)
        elsif current_tree.sub_picklist_values.present?
          current_tree.sub_picklist_values.destroy_all
        end
        current_tree.save if is_category_field && current_tree.changed?
      else
        build_picklists(choice, parent, index)
      end
      clear_picklists(picklists.map(&:value) - choices.map(&:first), picklists)
    end
  end

  def run_thru_picklist_hash(choices, picklists, parent, is_category_field, level)
    return if instance_of?(Cmdb::CiTypeField)
    choices = convert_nested_field_format(choices) if Thread.current["zenimport_#{Account.current.id}"] && import_id.present?
    choices.each_with_index do |choice, index|
      pl_id = choice['id']
      current_tree = picklists.detect { |p| p.id == pl_id }
      # avoid new field choices creating multiple times
      next if respond_to?(:id) && id.nil? && picklists.select { |p| p.value == choice['label'] }.present?
      process_nested_choice(parent, choice, current_tree, index, is_category_field, level)
    end
    clear_picklists_from_hash(choices.map { |c| c['id'] if c['_destroy'] == 1 }.compact, picklists)
  end

  def nested_field_choice_limit_exceeded?
    return if @choices.blank?
    choices = (Thread.current["zenimport_#{Account.current.id}"] && import_id.present?) ? convert_nested_field_format(@choices) : @choices
    choice_count = choices.size
    choices.each do |l1_choice|
      choice_count += l1_choice['nested_options'].size
      l1_choice['nested_options'].each do |l2_choice|
        choice_count += l2_choice['nested_options'].size
      end
    end
    choice_count > Import::CustomField::NESTED_FIELD_CHOICES_LIMIT
  end

  private

  def skip_status_id_deletion_from_attributes?
    false
  end

  def convert_nested_field_format(choices)
    @modified_choices_data = []
    fetch_modified_choices(choices, @modified_choices_data)
    @modified_choices_data
  end

  def fetch_modified_choices(choices, choice_data)
    choices.each do |choice|
      value = form_choice_hash(choice, choice_data)
      choice_data.is_a?(Hash) ? choice_data['nested_options'] << value : @modified_choices_data << value
    end
  end

  def form_choice_hash(choice, choice_data)
    choice_data = {}
    choice_data['value'] = choice_data['label'] = choice[0]
    choice_data['nested_options'] ||= []
    fetch_modified_choices(choice[2], choice_data) if choice[2].present?
    choice_data
  end

  def process_existing_choice(choice, current_tree, index, is_category_field, level)
    current_tree.value = RailsFullSanitizer.sanitize(choice['label'])
    current_tree.position = index + 1
    key = (level == 1) ? :sub_picklist_values : :item_picklist_values
    if choice['nested_options'].present?
      run_thru_picklist_hash(choice['nested_options'], current_tree.public_send(key), current_tree, is_category_field, level + 1)
    elsif current_tree.public_send(key).present?
      current_tree.public_send(key).destroy_all
    end if level != 3
    current_tree.save if current_tree.changed?
  end

  def process_nested_choice(parent, choice, current_tree, index, is_category_field, level)
    if choice['id'].present? && current_tree
      process_existing_choice(choice, current_tree, index, is_category_field, level)
    else
      build_picklist_with_hash(choice, parent, index + 1)
    end
  end

  def validate_default_itil_values(t_s)
    default_statuses, mod = t_s.itil_custom_field.fetch_default_status
    if(default_statuses.keys.include?(t_s.status_id))
      t_s.name = (Account.current.change_fields_rename? && mod.eql?('change')) ? Itil::Status.translate_status_name(mod, t_s, default_statuses) : I18n.t("itil.#{mod}.status.#{default_statuses[t_s.status_id]}")
      t_s.deleted = false
      t_s.is_default = true
    end
  end

  def validate_default_cmdb_values(t_s)
    default_states = Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES
    if(default_states.keys.include?(t_s.name))
      t_s.deleted = false
      t_s.is_default = true
    end  
  end

  def build_picklist_with_hash(choice, parent_pl_value, position = nil)
    attributes = { value: RailsFullSanitizer.sanitize(choice['label']), position: choice['position'] || position }
    attributes.merge!(choices: choice['nested_options']) if choice['nested_options']
    attributes.merge!(virtual_id: choice['virtual_id'], display_id: choice['display_id']) if parent_pl_value.try(:virtual_id_supported?)
    attributes.slice!(*Import::CustomField::HELPDESK_PICKLIST_ACCESSIBLE_KEYS)
    # Build values based on the level
    # shared picklist values
    if parent_pl_value.instance_of?(Account)
      parent = Account.current.category_picklist_values.build(attributes)
    # New choice added in first level
    elsif respond_to?(:id) && parent_pl_value.id == id
      picklist_values.build(attributes)
    # New choice added in Second level
    elsif choice['nested_options'].present?
      parent = parent_pl_value.sub_picklist_values.build(attributes)
    # New choice added in Last level
    else
      parent = parent_pl_value.sub_picklist_values.build(attributes.except(:choices))
    end
    parent.save unless respond_to?(:id)
  end

  def build_picklists(choice, parent_pl_value, position=nil)
    attributes = { value: RailsFullSanitizer.sanitize(choice[0]), position: position + 1 }
    attributes.merge!(:choices => choice[2]) if choice[2]
    if parent_pl_value.instance_of?(Account)
      parent = current_account.category_picklist_values.build(attributes)
    elsif self.respond_to?(:id) && parent_pl_value.id == self.id
      picklist_values.build(attributes)
    elsif choice.size > 2 && choice[2].is_a?(Array)
      parent = parent_pl_value.sub_picklist_values.build(attributes)
    else
      parent = parent_pl_value.sub_picklist_values.build(attributes.except(:choices))
    end
    parent.save unless self.respond_to?(:id)
  end

  def clear_picklists(values, pl_values)
    values.each do |value|
      pl_value = pl_values.detect { |p| p.value == value }
      pl_value.destroy if pl_value
    end
  end

  def clear_picklists_from_hash(values, pl_values)
    values.each do |id|
      pl_value_arr = pl_values.select { |p| p.id == id }
      pl_value = pl_value_arr[0]
      pl_value.destroy if pl_value
    end
  end

  def populate_deleted_choices(deleted_choices)
    return unless deleted_choices.present?
    @model_changes ||= {}
    @model_changes[:deleted_choices] = deleted_choices
  end
end