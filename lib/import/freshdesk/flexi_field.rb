module Import::Freshdesk::FlexiField
  include Import::FreshdeskCustomField
  include Import::CommonFunctions
  DEFAULT_TICKET_STATUSES = Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.keys

  class SubSubCategories < Import::FdSax
    element :id
    element :value
  end

  class SubCategories < Import::FdSax
    element :id
    element :value
    elements :option, :as => :sub_subcategories, :class => SubSubCategories
  end

  class FieldOption < Import::FdSax
     element :id
     element :value
     elements :option, :as => :subcategories, :class => SubCategories
  end

  class NestedTicketField < Import::FdSax
    element :id
    element :name
    element :label
    element :label_in_portal
    element :level
  end

  
  class FieldProp < Import::FdSax
    element "editable-in-portal" , :as => :editable_in_portal
    element "field-type" , :as => :field_type       
    element :id , :as => :import_id
    element :label
    element "label-in-portal", :as => :label_in_portal
    element :name
    element :required
    element "required-for-closure", :as => :required_for_closure
    element "required-in-portal", :as => :required_in_portal
    element :description
    elements "nested_ticket_field", :as => :nested_fields, :class => NestedTicketField
    elements :option, :as => :choices , :class => FieldOption
  end

 def set_current_account
   @current_account = Account.current
 end

  def create_custom_status
    ticket_field_id = @current_account.ticket_fields.find_by(name: 'status').id
    @custom_props.choices.each do |choice|
      # 2,3,4,5 are default status values in freshdesk
      next if DEFAULT_TICKET_STATUSES.include?(choice.value.to_i) || @current_account.ticket_statuses.find_by(name: choice.id)
      @current_account.ticket_statuses.create({
                                                name: choice.id,
                                                status_id: choice.value,
                                                customer_display_name: choice.id,
                                                ticket_field_id: ticket_field_id
                                              })
    end
  end

  def set_default_ticket_type_field
    @custom_props.label = 'Custom Ticket Type'
    @custom_props.field_type = 'custom_dropdown'
    @custom_props.label_in_portal = 'Custom Ticket Type'
    @custom_props.name = "custom_ticket_type_#{@current_account.id}"
  end

  def get_type_and_field_type
    return 'dropdown', 'nested_field' if @custom_props.field_type == 'nested_field'

    return 'date', 'custom_date' if @custom_props.field_type == 'custom_date_time'

    @custom_props.field_type.slice! 'custom_'
    return @custom_props.field_type, "custom_#{@custom_props.field_type}"
  end

  def get_field_properties(position)
    type, field_type = get_type_and_field_type
    field_prop = @custom_props.to_hash.merge({position: position, type: type, field_type: field_type, workspace_id: @current_context.try(:display_id)})
    field_prop[:picklist_values_attributes] = @custom_props.choices.collect { |c| { value: c.id } } if field_type == 'custom_dropdown'
    unless @custom_props.field_type == 'nested_field'
      field_prop[:choices] = @custom_props.choices.collect { |c| [c.id] }
      return field_prop
    end
    field_prop[:choices] = @custom_props.choices.collect { |c| [c.value, 0, c.subcategories.collect { |c2| [c2.value, 0, c2.sub_subcategories.collect { |c3| [c3.value, 0] }] }] }
    array_of_nested_fields = @custom_props.nested_fields.collect { |c| [c.id, c.name, c.label, c.label_in_portal, c.level] }
    array_of_hashes = []
    array_of_nested_fields.each { |record| array_of_hashes << {'id' => record[0].to_i, 'name' => record[1], 'label' => record[2], 'label_in_portal' => record[3], 'level' => record[4].to_i} }
    field_prop[:nested_ticket_field] = array_of_hashes
    field_prop
  end

  def save_custom_fields(field_xml, position, workspace_name = '')
    # Creating custom status
    @custom_props = FieldProp.parse(field_xml)
    @current_context = set_current_context(workspace_name)

    if @custom_props.name == 'status'
      create_custom_status
      return
    end
    # Creating custom ticket type
    set_default_ticket_type_field if @custom_props.field_type == 'default_ticket_type'

    return if @custom_props.field_type.start_with?("default_") || @current_context.ticket_fields.all_custom_fields.find_by(import_id: @custom_props.import_id)

    @invalid_fields = []
    field_prop = get_field_properties(position)
    BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, 'completed_cust_fields')
    create_field_fd_fs(field_prop, @current_account, @current_context)
  end
end
