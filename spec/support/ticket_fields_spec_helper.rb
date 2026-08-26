# frozen_string_literal: true
module Ticket::TicketFieldsSpecHelper
  include ::Ticket::TicketField::ControllerMethods
  include WorkspaceHelper

  FIELD_MAPPING = {number: 'int', checkbox: 'boolean', decimal: 'decimal', date: 'date'}

  # Argument ignored; kept for backward compatibility with random_ticket_field_label(10) call sites.
  def random_ticket_field_label(_char_count = nil)
    SafeCustomFieldLabel.generate
  end

  def create_custom_field_ticket(name, type, options = {})
    field_name = "#{name.downcase}_#{@account.id}"
    query = %i(text paragraph).exclude?(type) ? "flexifield_name LIKE 'ff_#{FIELD_MAPPING[type]}%'" : "flexifield_name LIKE 'ffs_%'"
    if type == :checkbox && options[:new_custom_field].present? && Workspace.current.present?
      ticket_field_exists = Workspace.current.ticket_fields.find_by(name: "#{name}_#{@account.id}")
      return ticket_field_exists if ticket_field_exists
      existing_entry = Workspace.current.flexifield_def_entries.where(query).order(:flexifield_name).last
      number = existing_entry ? existing_entry.flexifield_name.split('_')[1][-2, 2].to_i + 1 : 1
    else
      ticket_field_exists = @account.ticket_fields.find_by(name: "#{name}_#{@account.id}")
      return ticket_field_exists if ticket_field_exists
      existing_entry = @account.flexifield_def_entries.where(query).order(:flexifield_name).last
      number = existing_entry ? existing_entry.flexifield_name.split('_')[1].to_i + 1 : 1
    end
    flexifield_name = %i(text paragraph).exclude?(type) ? "ff_#{FIELD_MAPPING[type]}" + ((number < 10) ? "0#{number}" : number.to_s) : 'ffs_' + ((number < 10) ? "0#{number}" : number.to_s)
    flexifield_def_entry = FactoryBot.build(
      :flexifield_def_entry,
      flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
      flexifield_alias: field_name,
      flexifield_name: flexifield_name,
      flexifield_coltype: type,
      account_id: @account.id
    )
    flexifield_def_entry.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    flexifield_def_entry.save
    parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                            name: field_name,
                                            label: name,
                                            label_in_portal: name,
                                            field_type: "custom_#{type}",
                                            description: '',
                                            required_for_closure: options[:required_for_closure] || false,
                                            required: options[:required] || false,
                                            required_in_portal: options[:required_in_portal] || false,
                                            field_options: { "section": options[:section] || false , "date_only": options[:date_only] || false},
                                            flexifield_def_entry_id: flexifield_def_entry&.id)
    parent_custom_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    parent_custom_field.save
    clear_ticket_field_cache
    field_ws = parent_custom_field.workspace.make_current
    create_ticket_field_mapping(@account.id, { workspace_id: field_ws.display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: field_ws.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    parent_custom_field
  end

  def create_nested_field_ticket(options = {})
    flexifield_def_entry = options[:labels] ? create_flexifield_def_entry(options[:labels][0], 'ffs_02', 'dropdown') : create_flexifield_def_entry('nested_f', "ff_#{Faker::Lorem.characters(number: 10)}", 'dropdown')
    labels = options[:labels] || Faker::Lorem.words(number: 2).join
    parent_custom_field = build_factory_bot_for_ticket_fields({label: labels[0], flexifield_def_entry_id: flexifield_def_entry.id})
    flexifield_def_entry = create_flexifield_def_entry(options[:labels][1], 'ffs_03', 'dropdown') if options[:labels]
    nested_field = build_factory_bot_for_nested_ticket_fields({label: labels[1], flexifield_def_entry_id: flexifield_def_entry.id, parent_custom_field_id: parent_custom_field.id})
    if labels[2].present?
      flexifield_def_entry = create_flexifield_def_entry(options[:labels][2], 'ffs_04', 'dropdown') if options[:labels]
      build_factory_bot_for_nested_ticket_fields({label: labels[2], flexifield_def_entry_id: flexifield_def_entry.id, parent_custom_field_id: parent_custom_field.id, level: 3})
    end
    clear_ticket_field_cache
    nested_field
  end

  def create_ticket_nested_field(options = {})
    flexifield_def_entry = options[:labels] ? create_flexifield_def_entry(options[:labels][0], 'ffs_02', 'dropdown', {workspace_id: options[:workspace_id]}) : create_flexifield_def_entry('nested_f', "ff_#{Faker::Lorem.characters(number: 10)}", 'dropdown', {workspace_id: options[:workspace_id]})
    labels = options[:labels] || Faker::Lorem.words(number: 2).join
    parent_custom_field = build_factory_bot_for_ticket_fields({label: labels[0], flexifield_def_entry_id: flexifield_def_entry.id, workspace_id: options[:workspace_id], field_choices: options[:field_choices]})
    flexifield_def_entry = create_flexifield_def_entry(options[:labels][1], 'ffs_03', 'dropdown', {workspace_id: options[:workspace_id]}) if options[:labels]
    nested_field = build_factory_bot_for_nested_ticket_fields({label: labels[1], flexifield_def_entry_id: flexifield_def_entry.id, parent_custom_field_id: parent_custom_field.id, workspace_id: options[:workspace_id]})
    [parent_custom_field, nested_field]
  end

  def build_factory_bot_for_ticket_fields(options = {})
    field_choices = options[:field_choices] || [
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
            { 'label' => 'Los Angeles', 'position' => '0' },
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
    flexifield_def_entry = FactoryBot.build(:ticket_field, account_id: @account.id,
                                              name: "#{options[:label].downcase}_#{@account.id}",
                                              label: options[:label],
                                              label_in_portal: options[:label],
                                              field_type: 'nested_field',
                                              flexifield_def_entry_id: options[:flexifield_def_entry_id],
                                              choices: field_choices)
    flexifield_def_entry.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    flexifield_def_entry.save
    clear_ticket_field_cache
    flexifield_def_entry
  end

  def build_factory_bot_for_nested_ticket_fields(options = {})
    flexifield_def_entry = FactoryBot.build(:nested_ticket_field, account_id: @account.id,
                                              name: "#{options[:label].downcase}_#{@account.id}",
                                              flexifield_def_entry_id: options[:flexifield_def_entry_id],
                                              label: options[:label],
                                              label_in_portal: options[:label],
                                              ticket_field_id: options[:parent_custom_field_id],
                                              level: options[:level] || 2)
    flexifield_def_entry.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    flexifield_def_entry.save
    clear_ticket_field_cache
    flexifield_def_entry
  end

  def create_flexifield_def_entry(name, flexifield_name, type, options = {})
    flexifield_name = new_flexifield_def_entry(flexifield_name) if @account.flexifield_def_entries.where(flexifield_name: flexifield_name).present?
    flexifield_def_entry = FactoryBot.build(:flexifield_def_entry,
                                             flexifield_def_id: @account.flexi_field_defs.find_by(module: 'Ticket').id,
                                             flexifield_alias: "#{name.downcase}_#{@account.id}",
                                             flexifield_name: flexifield_name,
                                             flexifield_order: 5,
                                             flexifield_coltype: "#{type}",
                                             account_id: @account.id)
    flexifield_def_entry.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    flexifield_def_entry.save
    clear_ticket_field_cache
    flexifield_def_entry
  end

  def new_flexifield_def_entry(type)
    existing_entry_id = @account.flexifield_def_entries.where("flexifield_name LIKE 'ffs_#{FIELD_MAPPING[type]}%'").order(:flexifield_name).last.flexifield_name.gsub('ffs_', '').to_i + 1
    (0..9).cover?(existing_entry_id) ? "ffs_0#{existing_entry_id}" : "ffs_#{existing_entry_id}"
  end

  def fetch_default_value_for_field(params)
    {
        type: params[:type] || 'dropdown',
        field_type: params[:field_type] || 'custom_dropdown',
        label: params[:label] || 'Freshproducts',
        label_in_portal: params[:label_in_portal] || 'Freshproducts',
        description: params[:description] || '',
        active: true,
        required: false,
        required_for_closure: false,
        visible_in_portal: true,
        editable_in_portal: true,
        required_in_portal: false,
        id: nil,
        choices: params[:choices] || get_field_ticket_choices,
        picklist_values_attributes: params[:picklist_values_attributes] || get_picklist_values_attributes,
        levels: params[:levels] || nil,
        action: params[:action] || 'create'
    }
  end

  # rubocop:disable Metrics/AbcSize
  # rubocop:disable Metrics/MethodLength
  def create_custom_dropdown_field_and_add_section(options = {})
    unless options[:skip_delete_section_field]
      @account.ticket_fields.where.not(flexifield_def_entry_id: nil).destroy_all
      @account.ticket_sections.destroy_all
    end
    existing_entry = @account.flexifield_def_entries.where("flexifield_name LIKE 'ffs_%'").order(:flexifield_name).last
    number = existing_entry ? existing_entry.flexifield_name.split('_')[1].to_i + 1 : 1
    flexifield_name = 'ffs_' + '%02d' % number
    pos = @account.ticket_fields.last.position
    field_name = options[:name] || random_ticket_field_label(10)
    flexifield_def_id = @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id

    flexifield_def_entry = FactoryBot.create(:flexifield_def_entry,
                                              flexifield_def_id: flexifield_def_id,
                                              flexifield_alias: "#{field_name}_#{@account.id}",
                                              flexifield_name: flexifield_name,
                                              account_id: @account.id,
                                              flexifield_coltype: 'dropdown')

    ticket_field = FactoryBot.create(:ticket_field, account_id: @account.id,
                                     name: "#{field_name}_#{@account.id}",
                                     label: field_name,
                                     label_in_portal: field_name,
                                     required: true,
                                     required_in_portal: options[:required_in_portal] || false,
                                     flexifield_def_entry_id: flexifield_def_entry.id,
                                     field_type: 'custom_dropdown',
                                     position: pos + 1,
                                     field_options: { section_present: true }.with_indifferent_access)

    FactoryBot.create(:picklist_value, account_id: @account.id,
                                        value: options[:first_choice] || 'First Choice',
                                        pickable_id: ticket_field.id,
                                        pickable_type: ticket_field.class,
                                        position: 1 )

    FactoryBot.create(:picklist_value, account_id: @account.id,
                                    value: options[:second_choice] || 'Second Choice',
                                    pickable_id: ticket_field.id,
                                    pickable_type: ticket_field.class,
                                    position: 2 )

    FactoryBot.create(:section, account_id: @account.id,
                                 field_id: ticket_field.id,
                                 field_type: 1,
                                 label:  random_ticket_field_label(10))
    ticket_field.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    clear_ticket_field_cache
    ticket_field.reload
  end
  # rubocop:disable Metrics/MethodLength
  # rubocop:disable Metrics/AbcSize

  def create_section_field(options = {})
    ticket_field = create_custom_dropdown_field_and_add_section(options)
    section = ticket_field.sections.first
    section.section_picklist_mappings.build(picklist_id: ticket_field.picklist_values.map(&:id).first, picklist_type: 1)
    base_field = options[:field_type] ? create_custom_field_ticket("custom_section_base_field_#{Time.now.to_i}", options[:field_type], {section: true}) : create_content_field
    section.section_fields.build(base_field_id: base_field.id,
                                 base_field_type: 'Helpdesk::TicketField',
                                 position: 1)
    section.save
    clear_ticket_field_cache
    ticket_field.reload
  end

  def link_custom_field_to_section_field(ticket_section_field, ticket_custom_field)
    section = ticket_section_field.sections.first
    section.section_picklist_mappings.build(picklist_id: ticket_section_field.picklist_values.map(&:id).first, picklist_type: 1)
    section.section_fields.build(base_field_id: ticket_custom_field.id,
                               base_field_type: 'Helpdesk::TicketField',
                               position: 1)
    section.save
    clear_ticket_field_cache
  end

  def create_content_field
    field_alias = "#{random_ticket_field_label(7)}_#{@account.id}"
    content_field = FactoryBot.build( :ticket_field, account_id: @account.id, label: random_ticket_field_label(10),
                                      name: field_alias, field_type: 'custom_content', required: false, visible_in_portal: true,
                                      flexifield_def_entry_id: nil, editable_in_portal: true, required_in_portal: false,
                                      field_options: { content_details: "This is a content field #{field_alias}" })
    content_field.save
    content_field
  end

  def ticket_field_label(field)
    return CustomTranslate.label(field.label) unless field.is_default_field?
    i18n_key = field.custom_label? ? field.label.downcase : field.name
    I18n.t("ticket_fields.fields.#{i18n_key}", default: RailsSanitizer.full_sanitizer.sanitize(field.label).html_safe)
  end

  private

  def get_ticket_field_choices
    [%w(Freshdesk 0), %w(Freshservice 0), %w(Freshchat 0)]
  end

  def get_picklist_values_attributes
    [{'value' => 'Freshdesk'},
     {'value' => 'Freshservice'},
     {'value' => 'Freshchat'}
    ]
  end

  def clear_ticket_field_cache
    Account.current.clear_ticket_fields_from_cache
    Account.current.clear_workspaces_from_cache
    Account.current.remove_instance_variable("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}") if Account.current.instance_variable_defined?("@current_workspace_#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}")
    Account.current.reload
  end
end
