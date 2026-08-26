module Ticket::TicketFieldsTestHelper
  include ::Ticket::TicketField::ControllerMethods
  include ::Ticket::TicketField::Memcache
  include ::Ticket::TicketFieldsSpecHelper

  FIELD_MAPPING = { 'number' => 'int', 'checkbox' => 'boolean', 'decimal' => 'decimal', 'date' => 'date' }

  # Cache::Memcache::Workspace.clear_field_caches only resets instance vars on the Workspace in
  # Account.current.workspaces_from_cache_by_display_ids. Filter / show paths resolve current_context
  # via Workspace.current_workspace(ws_id) -> Account.current.all_ws_from_cache_by_display_id,
  # a SEPARATE Hash holding different Workspace instances whose @ticket_flexifields_from_cache
  # and @all_ticket_fields_from_cache stay memoized across tests and surface stale field lookups.
  # Pass GLOBAL_WORKSPACE_DISPLAY_ID to fan out to every workspace (mirrors clear_field_caches).
  def clear_ticket_field_cache_on_all_ws_instance(ws_display_id)
    global = ws_display_id.to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
    target_ids = global ? Account.current.all_ws_from_cache_by_display_id.keys : [ws_display_id.to_i]
    target_ids.each do |id|
      alt_ws = Account.current.all_ws_from_cache_by_display_id[id]
      alt_ws&.clear_cached_fields(Helpdesk::TicketField::WORKSPACE_FIELD_INSTANCE_VARIABLES)
    end
  end

  def create_custom_field(name, type, options = {})
    # validating field label across all workspaces if it's global workspace
    options[:workspace_id] = Workspace.current.try(:display_id) if options[:workspace_id].blank?
    parent_obj = (options[:workspace_id] && options[:workspace_id] != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? Workspace.find_by(display_id: options[:workspace_id]) : @account
    ticket_field_exists = parent_obj.ticket_fields.find_by(name: "#{name}_#{@account.id}")
    return ticket_field_exists if ticket_field_exists
    workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    if %w(text paragraph).exclude?(type)
      flexifield_def_entry = FactoryBot.build(:flexifield_def_entry,
                                              flexifield_def_id: @account.flexi_field_defs.find_by(module: 'Ticket').id,
                                              flexifield_alias: "#{name.downcase}_#{@account.id}",
                                              flexifield_name: "ff_#{FIELD_MAPPING[type]}05",
                                              flexifield_order: 5,
                                              flexifield_coltype: "#{type}",
                                              account_id: @account.id,
                                              workspace_id: workspace_id)
      flexifield_def_entry.save if @account.flexifield_def_entries.find_by(flexifield_def_id: @account.flexi_field_defs.find_by(module: 'Ticket').id, flexifield_alias: "#{name.downcase}_#{@account.id}").blank?
    end

    if %w(text paragraph).include?(type)
      field_count = Account.current.ticket_fields.where(field_type: "custom_#{type}").count
      prefered_ff_col = "#{Import::CustomField::NON_FF_VIR_COL_PREFIX[type.to_sym]}#{field_count + 1}"
    end

    parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                                           name: "#{name.downcase}_#{@account.id}",
                                                           label: name,
                                                           label_in_portal: name,
                                                           field_type: "custom_#{type}",
                                                           description: '',
                                                           flexifield_def_entry_id: flexifield_def_entry&.id,
                                                           field_options: options,
                                                           workspace_id: workspace_id,
                                                          prefered_ff_col: prefered_ff_col)
    max_pos = Account.current.ticket_fields.length + 1
    parent_custom_field.build_field_mapping({position: max_pos})
    parent_custom_field.save if %w(text paragraph).include?(type) or !@account.ticket_fields.exists?(flexifield_def_entry_id: flexifield_def_entry&.id)
    @account.clear_ticket_fields_from_cache
    @account.reload
    ws = parent_custom_field.workspace.make_current
    create_ticket_field_mapping(@account.id, { workspace_id: ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: ws.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    clear_ticket_field_cache_on_all_ws_instance(ws.display_id)
    parent_custom_field
  end

  def create_custom_field_without_check(name, type, options = {})
    if %w(text paragraph).exclude?(type)
      flexifield_def_entry = FactoryBot.build(:flexifield_def_entry,
                                               flexifield_def_id: @account.flexi_field_defs.find_by(module: 'Ticket').id,
                                               flexifield_alias: "#{name.downcase}_#{@account.id}",
                                               flexifield_name: "ff_#{FIELD_MAPPING[type]}05",
                                               flexifield_order: 5,
                                               flexifield_coltype: "#{type}",
                                               account_id: @account.id,
                                               workspace_id: options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace.try(:display_id))
      flexifield_def_entry.save!
  end

    parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                            name: "#{name.downcase}_#{@account.id}",
                                            label: name,
                                            label_in_portal: name,
                                            field_type: "custom_#{type}",
                                            description: '',
                                            flexifield_def_entry_id: flexifield_def_entry&.id,
                                            field_options: options,
                                            workspace_id: options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace.try(:display_id))
    parent_custom_field.save!
    @account.clear_ticket_fields_from_cache
    @account.reload
    parent_custom_field
  end

  def create_custom_status(name = 'custom status', stop_sla_timer = true)
    
    config.before do
  FactoryBot.find_definitions
    end

    status_field = @account.ticket_fields.find_by(name: 'status')
    last_status = Helpdesk::TicketStatus.last
    status_values = FactoryBot.build(:ticket_status,  account_id: @account.id,
                                                       name: name,
                                                       customer_display_name: name,
                                                       stop_sla_timer: stop_sla_timer,
                                                       position: last_status.position + 1,
                                                       status_id: last_status.status_id + 1,
                                                       ticket_field_id: status_field.id)
    status_values.save
    status_values
  end

  def create_section_fields(parent_ticket_field, sections)
    parent_ticket_field.update(field_options: { 'section_present' => true })

    sections.each do |section|
      sections_fields = create_section_fields_for_section(parent_ticket_field, section)
      section_object = create_section_object(parent_ticket_field, section)
      create_section_value_mappings(section, section_object)
      create_section_field_records(sections_fields, section_object)
    end

    Account.current.clear_ticket_fields_from_cache
  end

  def create_section_fields_for_section(parent_ticket_field, section)
    section[:ticket_fields].each_with_object([]) do |type, array|
      ticket_field = (type == 'dropdown') ? create_custom_field_dropdown : create_custom_field(Faker::Lorem.characters(number: 7), type)
      ticket_field.update(field_options: { 'section' => true })
      array << { ticket_field_id: ticket_field.id, parent_ticket_field_id: parent_ticket_field.id, position: array.size + 1 }
    end
  end

  def create_section_object(parent_ticket_field, section)
    section_object = FactoryBot.build(:section, label: section[:title], account_id: Account.current.id, field_id: parent_ticket_field.id)
    section_object.save
    section_object
  end

  def create_section_value_mappings(section, section_object)
    section[:value_mapping].each do |pl_id|
      section_picklist_mapping = FactoryBot.build(:section_picklist_mapping, account_id: Account.current.id,
                                                                            section_id: section_object.id,
                                                                            picklist_id: pl_id)
      section_picklist_mapping.save
    end
  end

  def create_section_field_records(sections_fields, section_object)
    sections_fields.each do |field|
      section_fields_record = FactoryBot.build(:section_field, account_id: Account.current.id,
                                                                 section_id: section_object.id,
                                                                 base_field_id: field[:ticket_field_id],
                                                                 position: field[:position])
      section_fields_record.save
    end
  end

  def create_global_custom_field_dropdown(name = 'global_custom_dropdown', choices = ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], validation = true)
    ticket_field_exists = @account.ticket_fields.find_by(name: "#{name}_#{@account.id}")
    return ticket_field_exists if ticket_field_exists
    used_columns = Account.current.all_ticket_fields.where(["workspace_id = ? AND field_type IN (?)", Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, 'custom_dropdown']).map(&:prefered_ff_col)
    total_columns = Import::CustomField::GLOBAL_FIELD_COLUMNS[:custom_dropdown]
    global_drop_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                                           name: "#{name.downcase}_#{@account.id}",
                                                           label: name,
                                                           label_in_portal: name,
                                                           field_type: 'custom_dropdown',
                                                           description: '',
                                                           prefered_ff_col: (total_columns - used_columns).first,
                                                           workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    global_drop_field.save(validate: validation)
    field_choices = choices.map { |x| [x, '0'] }

    picklist_vals_l1 = []
    field_choices.map(&:first).each_with_index do |l1_val, index1|
      picklist_vals_l1 << FactoryBot.build(:picklist_value, account_id: @account.id,
                                                             pickable_type: 'Helpdesk::TicketField',
                                                             pickable_id: global_drop_field.id,
                                                             position: index1 + 1,
                                                             value: l1_val)
      picklist_vals_l1.last.save(validate: validation)
    end
    @account.clear_ticket_fields_from_cache
    @account.reload
    clear_cache
    # Global field shows up in every workspace's all_ticket_fields_from_cache, so fan out.
    clear_ticket_field_cache_on_all_ws_instance(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    global_drop_field
  end

  def create_custom_field_dropdown(name = 'test_custom_dropdown', choices = ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], validation = true, workspace_id = nil)
    workspace_id = workspace_id || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    ticket_field_exists = @account.ticket_fields.find_by(workspace_id: [workspace_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID], name: "#{name}_#{@account.id}")
    return ticket_field_exists if ticket_field_exists
    # ffs_04 is created here
    existing_entry = @account.flexifield_def_entries.where("flexifield_name LIKE 'ffs_%'").order(:flexifield_name).last
    number = existing_entry ? existing_entry.flexifield_name.split("_")[1].to_i+1 : 1
    flexifield_name = "ffs_" + (number<10 ? "0#{number}" : number.to_s)
    flexifield_def_entry = FactoryBot.build(:flexifield_def_entry,
                                             flexifield_def_id: @account.flexi_field_defs.find_by(module: 'Ticket').id,
                                             flexifield_alias: "#{name.downcase}_#{@account.id}",
                                             flexifield_name: flexifield_name,
                                             flexifield_order: 5,
                                             flexifield_coltype: 'dropdown',
                                             workspace_id: workspace_id,
                                             account_id: @account.id)
    flexifield_def_entry.save(validate: validation)

    parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                                           name: "#{name.downcase}_#{@account.id}",
                                                           label: name,
                                                           label_in_portal: name,
                                                           field_type: 'custom_dropdown',
                                                           description: '',
                                                           workspace_id: workspace_id,
                                                           flexifield_def_entry_id: flexifield_def_entry.id)
    max_pos = Account.current.ticket_fields.length + 1
    parent_custom_field.build_field_mapping({position: max_pos})
    parent_custom_field.save(validate: validation)

    field_choices = choices.map { |x| [x, '0'] }
    pv_attr = choices.map { |x| { 'value' => x } }

    picklist_vals_l1 = []
    field_choices.map(&:first).each_with_index do |l1_val, index1|
      picklist_vals_l1 << FactoryBot.build(:picklist_value, account_id: @account.id,
                                                             pickable_type: 'Helpdesk::TicketField',
                                                             pickable_id: parent_custom_field.id,
                                                             position: index1 + 1,
                                                             value: l1_val)
      picklist_vals_l1.last.save(validate: validation)
    end
    @account.clear_ticket_fields_from_cache
    # Memcache key :all_ticket_custom_fields is not cleared by clear_ticket_fields_from_cache.
    @account.clear_all_ticket_custom_fields
    @account.reload
    parent_custom_field.reload
    clear_cache
    clear_ticket_field_cache_on_all_ws_instance(workspace_id)
    parent_custom_field
  end

  def create_multiselect_dropdown_field(choices = ['India', 'Australia', 'England', 'New Zealand'], workspace_id = nil, field_alias: nil)
    field_alias = random_ticket_field_label(7) if field_alias.nil?
    workspace_id = multiselect_dropdown_workspace_id(workspace_id)
    custom_field = build_multiselect_dropdown_ticket_field(choices, workspace_id, field_alias)
    persist_multiselect_dropdown_ticket_field(custom_field)
    custom_field
  end

  def create_lookup_field(workspace_id = Workspace.primary_workspace_display_id, data_source = LookupFields::Constants::DATA_SOURCES[4][0].to_s, options = {})
    field_alias = options[:field_alias] || random_ticket_field_label(7)
    field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup']}#{field_alias}_#{@account.id}"
    lookup_count = format('%02d', Import::CustomField::NON_FLEXI_LIMITS[:custom_lookup] - Account.current.memoized_ticket_lookup_fields.count)
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id, label: field_alias,
      name: field_name, field_type: 'custom_lookup', required: false, visible_in_portal: true,
      prefered_ff_col: "#{Import::CustomField::LF_VIR_COL_PREFIX}#{lookup_count}", editable_in_portal: true, required_in_portal: false,
      flexifield_def_entry_id: nil)
    custom_field.field_options = {'data_source' => data_source}
    custom_field.workspace_id = workspace_id
    max_pos = Account.current.ticket_fields.length + 1
    custom_field.build_field_mapping({position: max_pos})
    custom_field.field_options['bo_id'] = options[:bo_id] if options[:bo_id]
    custom_field.save
    clear_cache
    custom_field
  end

  def create_multi_lookup_field(workspace_id = Workspace.primary_workspace_display_id, options = {})
    field_alias = options[:field_alias] || random_ticket_field_label(7)
    field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']}#{field_alias}_#{@account.id}"
    ms_count = Account.current.ticket_multi_select_fields_from_cache.merge!(Account.current.memoized_ticket_multi_lookup_fields).count
    account = options[:account] || @account
    custom_field = FactoryBot.build( :ticket_field, account_id: account.id,
      name: field_name, field_type: 'custom_multi_lookup', required: false, visible_in_portal: true,
      prefered_ff_col: "#{Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]}#{ms_count}", editable_in_portal: true, required_in_portal: false,
      flexifield_def_entry_id: nil, label: field_alias)
    data_source = options[:data_source] || 4
    custom_field.field_options = {'data_source' => (data_source.to_s.starts_with?('bo_') ? data_source : LookupFields::Constants::DATA_SOURCES[data_source][0]).to_s, 'bo_id' => options[:bo_id], 'conditions' => options[:condition] }
    custom_field.workspace_id = workspace_id
    max_pos = Account.current.ticket_fields.length + 1
    custom_field.build_field_mapping({position: max_pos})
    custom_field.save
    clear_cache
    Account.current.clear_ticket_fields_from_cache
    custom_field
  end

  def map_ticket_field_to_ws(workspace_id = Workspace.primary_workspace_display_id)
    Helpdesk::TicketField.where(account_id: Account.current.id).each do |field|
      mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: workspace_id)
      Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: workspace_id) unless mapping
    end
  end

  def nested_field_options
    [
      { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
        { 'label' => 'New South Wales',
          'position' => '0',
          'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
        { 'label' => 'Queensland',
          'position' => '0',
          'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
      ] },
      { 'label' => 'USA', 'position' => '0', 'nested_options' => [
        { 'label' => 'California',
          'position' => '0',
          'nested_options' =>
          [
            { 'label' => 'Burlingame', 'position' => '0' },
            { 'label' => 'Los Angeles', 'position' => '0' }
          ] },
        { 'label' => 'Texas',
          'position' => '0',
          'nested_options' =>
          [
            { 'label' => 'Houston', 'position' => '0' },
            { 'label' => 'Dallas', 'position' => '0' }
          ] }
      ] }
    ]
  end

  def create_dependent_custom_field(labels, options = {}, workspace_id = nil)
    workspace_id = workspace_id || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    flexifield_def_entry = []
    # ffs_07, ffs_08 and ffs_09 are created here
    ticket_field_exists = @account.ticket_fields.find_by(name: "#{labels[0].downcase}_#{@account.id}")
    return ticket_field_exists if ticket_field_exists
    flexifield_def_entry[0] = FactoryBot.build(:flexifield_def_entry,
                                                              flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                              flexifield_alias: "#{labels[0].downcase}_#{@account.id}",
                                                              flexifield_name: find_flexifield_name,
                                                              flexifield_order: 6,
                                                              flexifield_coltype: 'dropdown',
                                                              account_id: @account.id,
                                                              workspace_id: workspace_id)
    flexifield_def_entry[0].save
    field_choices = options[:field_choices] || nested_field_options
    parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                                           name: "#{labels[0].downcase}_#{@account.id}",
                                                           label: labels[0],
                                                           label_in_portal: labels[0],
                                                           field_type: 'nested_field',
                                                           description: '',
                                                           flexifield_def_entry_id: flexifield_def_entry[0].id,
                                                           choices: field_choices)

    parent_custom_field.workspace_id = workspace_id
    parent_custom_field.save if @account.ticket_fields.where(flexifield_def_entry_id: flexifield_def_entry[0]&.id).blank?
    Workspace::WsFormFieldHelper.create_workspace_field_mapping(parent_custom_field)
    (1..2).each do |nested_field_id|
      flexifield_def_entry[nested_field_id] = FactoryBot.build(:flexifield_def_entry,
                                                                flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                                flexifield_alias: "#{labels[nested_field_id].downcase}_#{@account.id}",
                                                                flexifield_name: find_flexifield_name,
                                                                flexifield_order: 6,
                                                                flexifield_coltype: 'dropdown',
                                                                account_id: @account.id,
                                                                workspace_id: workspace_id)

      nested_field_params = {name: "#{labels[nested_field_id].downcase}_#{@account.id}", label_in_portal: labels[nested_field_id], label: labels[nested_field_id], level: nested_field_id+1 }
      # create_nested_field(flexifield_def_entry[nested_field_id], parent_custom_field, nested_field_params.merge(type: 'nested_field'), @account, workspace_id)
      #construct_child_levels(flexifield_def_entry[nested_field_id], parent_custom_field, nested_field_params) if is_saved
      flexifield_def_entry[nested_field_id].save
      @account.reload
    end


    nested_field_vals = []
    (1..2).each do |nf|
      nested_field_vals[nf - 1] = FactoryBot.build(:nested_ticket_field, account_id: @account.id,
                                                                          name: "#{labels[nf].downcase}_#{@account.id}",
                                                                          flexifield_def_entry_id: flexifield_def_entry[nf].id,
                                                                          label: labels[nf],
                                                                          label_in_portal: labels[nf],
                                                                          ticket_field_id: parent_custom_field.id,
                                                                          level: nf + 1,
                                                                          workspace_id: workspace_id)
      nested_field_vals[nf - 1].save if @account.nested_ticket_fields.find_by(flexifield_def_entry_id: flexifield_def_entry[nf].id, account_id: @account.id)&.id.blank?
    end
    @account.clear_ticket_fields_from_cache
    parent_custom_field
  end

  def create_two_level_dependent_custom_field(labels, options = {})
    flexifield_def_entry = []
    # ffs_10, ffs_11 are created here
    ticket_field_exists = @account.ticket_fields.find_by(name: "#{labels[0].downcase}_#{@account.id}")
    return ticket_field_exists if ticket_field_exists

    flexifield_def_entry[0] = FactoryBot.build(:flexifield_def_entry,
                                                              flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                              flexifield_alias: "#{labels[0].downcase}_#{@account.id}",
                                                              flexifield_name: "ffs_0#{0 + 9}",
                                                              flexifield_order: 9,
                                                              flexifield_coltype: 'dropdown',
                                                              account_id: @account.id)
    flexifield_def_entry[0].save

    field_choices = options[:field_choices] || [
      { 'label' => 'Apple', 'position' => '0', 'nested_options' => [
        { 'label' => 'iPad', 'position' => '0'},
        { 'label' => 'iPhone', 'position' => '0'}
      ]},
      { 'label' => 'Dell', 'position' => '0', 'nested_options' => [
        { 'label' => 'Monitor', 'position' => '0'},
        { 'label' => 'Mouse', 'position' => '0'}
      ]}
    ]

    parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                                           name: "#{labels[0].downcase}_#{@account.id}",
                                                           label: labels[0],
                                                           label_in_portal: labels[0],
                                                           field_type: 'nested_field',
                                                           description: '',
                                                           flexifield_def_entry_id: flexifield_def_entry[0].id,
                                                           choices: field_choices)
    parent_custom_field.save

    flexifield_def_entry[1] = FactoryBot.build(:flexifield_def_entry,
                                                                flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                                flexifield_alias: "#{labels[1].downcase}_#{@account.id}",
                                                                flexifield_name: "ffs_0#{1 + 10}",
                                                                flexifield_order: 9,
                                                                flexifield_coltype: 'dropdown',
                                                                account_id: @account.id)

    nested_field_params = {name: "#{labels[1].downcase}_#{@account.id}", label_in_portal: labels[1], label: labels[1], level: 1 + 1 }
    create_nested_field(flexifield_def_entry[1], parent_custom_field, nested_field_params.merge(type: 'nested_field'), @account)
    # construct_child_levels(flexifield_def_entry[1], parent_custom_field, nested_field_params) if is_saved

    flexifield_def_entry[1].save

    nested_field_vals = FactoryBot.build(:nested_ticket_field, account_id: @account.id,
                                                                          name: "#{labels[1].downcase}_#{@account.id}",
                                                                          flexifield_def_entry_id: flexifield_def_entry[1].id,
                                                                          label: labels[1],
                                                                          label_in_portal: labels[1],
                                                                          ticket_field_id: parent_custom_field.id,
                                                                          level: 1 + 1)

    nested_field_vals.save
    @account.clear_ticket_fields_from_cache
    @account.reload
    parent_custom_field
  end

  def ticket_field_pattern(tf, hash = {})
    pattern = {
      id: tf.id,
      default: tf.default.to_s.to_bool,
      description: tf.description,
      type: tf.field_type,
      customers_can_edit: tf.editable_in_portal.to_s.to_bool,
      label: tf.label,
      label_for_customers: tf.label_in_portal,
      name: tf.default ? tf.name : tf.name[0..-3],
      position: tf.position,
      required_for_agents: tf.required.to_s.to_bool,
      required_for_closure: tf.required_for_closure.to_s.to_bool,
      required_for_customers: tf.required_in_portal.to_s.to_bool,
      displayed_to_customers: tf.visible_in_portal.to_s.to_bool,
      created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
    }
    pattern.merge!(choices: hash[:choices] || Array) if hash[:choices] || tf.choices.present?
    pattern
  end

  def requester_ticket_field_pattern(tf)
    ticket_field_pattern(tf).merge(
      portal_cc: tf.field_options['portalcc'],
      portal_cc_to: tf.field_options['portalcc_to']
    )
  end

  def ticket_field_nested_pattern(tf, hash = {})
    nested_ticket_field_pattern = []
    tf.nested_ticket_fields.each do |x|
      nested_ticket_field_pattern << nested_ticket_fields_pattern(x)
    end
    ticket_field_pattern(tf, hash).merge(
      nested_ticket_fields: nested_ticket_field_pattern
    )
  end

  def nested_ticket_fields_pattern(ntf)
    {
      description: ntf.description,
      id: ntf.id,
      label: ntf.label,
      label_in_portal: ntf.label_in_portal,
      level: ntf.level,
      name: ntf.name[0..-3],
      ticket_field_id: ntf.ticket_field_id,
      created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
    }
  end

  def section_field_pattern(tf)
    pattern = ticket_field_pattern(tf)
    sections = tf.dynamic_section_fields.includes(:section).map(&:section).uniq
    section_pattern = sections.each_with_object([]) do |field, array_list|
      array_list << { title: field.label, choices: field.section_picklist_mappings.map { |x| x.ticket_picklist_value.value }, participating_fields: field.section_fields.includes(:ticket_field).map { |x| x.ticket_field.name[0..-3] } }
    end
    pattern.merge!(sections: section_pattern)
    pattern
  end

  def make_ticket_field(field_type,required)
    @account.ticket_fields.find_by(field_type: field_type).update(required: required)
  end

  ## Ticket form fields index api pattern

  def all_form_fields_public_api(form_fields)
    fields_list = []
    form_fields.each do |field|
      fields_list.push(all_ticket_fields_public_pattern(field))
    end
    { ticket_fields: fields_list }
  end

  def all_form_fields_private_api(form_fields)
    fields_list = []
    form_fields.each do |field|
      fields_list.push(all_ticket_fields_pattern(field))
    end
    {
      ticket_fields: fields_list,
      meta: {
        max_email_count: TicketConstants.max_email_count,
        visible_type_field: Helpdesk::TicketField.is_type_visible?(@account)
      }
    }
  end

  def all_ticket_fields_public_pattern(field, hash = {})
    pattern = {
      id:                     field.id,
      label:                  field.label,
      description:            field.description,
      field_type:             field.field_type,
      created_at:             field.created_at.iso8601,
      updated_at:             field.updated_at.iso8601,
      position:               field.position,
      required_for_closure:   field.required_for_closure,
      name:                   field.field_display_name,
      default_field:          field.is_default_field?,
      required_for_agents:    field.required,
      customers_can_edit:     field.editable_in_portal,
      label_for_customers:    field.label_in_portal,
      required_for_customers: field.required_in_portal,
      displayed_to_customers: field.visible_in_portal,
      belongs_to_section:     field.section_field?,
      choices:                [],
      nested_fields:          [],
      sections:               []
    }
    if !field.field_options.nil? && field.name == 'requester'
      pattern[:portal_cc] = field.field_options&.dig('portalcc')
      pattern[:portalcc_to] = field.field_options&.dig('portalcc_to')
    end
    pattern[:date_only] = field.date_only? if field.field_type.eql?('custom_date')
    pattern.merge!(choices: ticket_field_choices(field)) if field.choices.present?
    pattern.merge!(nested_fields: all_ticket_nested_fields_public_pattern(field)) if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    pattern.merge!(sections: ticket_field_section_pattern(field.sections)) if field.has_section?
    pattern
  end

  def all_ticket_fields_pattern(field, hash = {})
    pattern = all_ticket_fields_public_pattern(field)
    pattern[:label] = get_field_label(field)
    pattern[:export_label] = pattern[:label]
    pattern[:content] = field.field_options&.dig('content_details')
    pattern[:displayed_to_agents] = field.field_options&.dig('visible_to_agents').nil? ? true : field.field_options&.dig('visible_to_agents')
    pattern.merge!(nested_fields: all_ticket_nested_fields_private_pattern(field)) if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
    pattern.merge!(lookup_config: all_lookup_fields_private_pattern(field))
    pattern
  end

  def get_field_label(field)
    Current.api_translate? ? I18n.t("ticket_fields.form_fields.#{field.name}", default: CGI.unescapeHTML(field.label)) : CGI.unescapeHTML(field.label)
  end

  def ticket_field_choices(tf)
    return TicketFieldChoiceExtractor.extract(:choices, tf, 'ticket_fields.form_fields') if Current.private_api?
    Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(tf.field_type) ? tf.api_nested_choice_values : tf.api_choices
  end

  def all_ticket_nested_fields_public_pattern(tf, hash = {})
    nested_ticket_field_pattern = []
    tf.nested_ticket_fields.each do |x|
      nested_ticket_field_pattern.push(index_nested_field_pattern(x))
    end
    nested_ticket_field_pattern
  end

  def all_ticket_nested_fields_private_pattern(tf, hash = {})
    nested_ticket_field_pattern = []
    tf.nested_ticket_fields.each do |x|
      pattern = index_nested_field_pattern(x)
      pattern[:export_label] = pattern[:label]
      nested_ticket_field_pattern.push(pattern)
    end
    nested_ticket_field_pattern
  end

  def all_lookup_fields_private_pattern(field)
    return unless field.all_lookup_field?
    {
      data_source: field.data_source,
      link: "/lookup_choices?field_name=#{field.name}&module=ticket"
    }
  end

  def index_nested_field_pattern(ntf)
    {
      description: ntf.description,
      id: ntf.id,
      label: I18n.t("ticket_fields.form_fields.#{ntf.label.downcase}", default: ntf.label),
      label_in_portal: ntf.label_in_portal,
      level: ntf.level,
      name: ntf.field_display_name,
      created_at: ntf.created_at.in_time_zone(@agent.time_zone),
      updated_at: ntf.updated_at.in_time_zone(@agent.time_zone),
      field_id: ntf.ticket_field_id
    }
  end

  def ticket_field_section_pattern(sections)
    sections_res = []
    sections.each do |section|
      sections_res << {
        id: section.id,
        created_at: section.created_at.in_time_zone(@agent.time_zone),
        updated_at: section.updated_at.in_time_zone(@agent.time_zone),
        label: section.label,
        choice_ids: section.section_picklist_mappings.map(&:picklist_id),
        ticket_field_ids: section.section_fields.map(&:base_field_id)
      }
    end
    sections_res
  end

  def find_flexifield_name
    existing_entry = @account.flexifield_def_entries.where("flexifield_name LIKE 'ffs_%'").order(:flexifield_name).last
    number = existing_entry ? existing_entry.flexifield_name.split("_")[1].to_i + 1 : 1
    flexifield_name = "ffs_" + ((number < 10) ? "0#{number}" : number.to_s)
    flexifield_name
  end

  private

  def multiselect_dropdown_workspace_id(workspace_id)
    workspace_id || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
  end

  def build_multiselect_dropdown_ticket_field(choices, workspace_id, field_alias)
    field_name = "#{Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown']}#{field_alias}_#{@account.id}"
    ms_count = Account.current.ticket_multi_select_fields_from_cache.count
    field_choices = choices.map { |x| { 'value' => x } }
    FactoryBot.build(:ticket_field, account_id: @account.id, label: field_alias,
      name: field_name, field_type: 'custom_multi_select_dropdown', required: false, visible_in_portal: true, workspace_id: workspace_id,
      prefered_ff_col: "#{Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]}#{ms_count}",
      editable_in_portal: true, required_in_portal: false, flexifield_def_entry_id: nil, picklist_values_attributes: field_choices)
  end

  def persist_multiselect_dropdown_ticket_field(custom_field)
    max_pos = Account.current.ticket_fields.length + 1
    custom_field.build_field_mapping({ position: max_pos })
    custom_field.save
    Account.current.clear_ticket_fields_from_cache
    Account.current.reload
    clear_cache
  end
end
