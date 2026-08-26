module TicketFieldsSandboxHelper
 ACTIONS = [:deleted, :modified, :added]

  def ticketfield_data
    ticketfield_data = {"helpdesk/ticket_field": {deleted: {}, modified: {}, added: {}}}
     ACTIONS.each do |action|
      data = send("#{action}_ticketfield_data")
      if data.empty?
        ticketfield_data[:"helpdesk/ticket_field"].delete(action)
      else
        ticketfield_data[:"helpdesk/ticket_field"][action] = data
      end
    end
    ticketfield_data
  end

  def ticketsource_data
    ticketsource_data = {'helpdesk/ticket_source': {deleted: {}, modified: {}, added: {}}}
    ACTIONS.each do |action|
      data = send("#{action}_ticketsource_data")
      if data.empty?
        ticketsource_data[:'helpdesk/ticket_source'].delete(action)
      else
        ticketsource_data[:'helpdesk/ticket_source'][action] = data
      end
    end
    ticketsource_data
  end

  def added_ticketfield_data
    added_ticketfield_data = {}
    flexifield_name = nil
    i = Account.current.flexifield_def_entries.last.flexifield_name.split('_').last.split('text').last.to_i if Account.current.flexifield_def_entries.present?
    i ||= 0
    if i < 9
      flexifield_name = "ff_text0#{i + 1}"
    else
      flexifield_name = "ff_text#{i + 1}"
    end

    # "ff_text0#{i}" where i = 1 to 6 already exists in the db after a clean bootstrap
    custom_label = Faker::Name.name
    custom_name = "#{custom_label.split(' ').first}_#{Account.current.id}"
    flexifield_def_entry = FactoryBot.build(:flexifield_def_entry,
                                             flexifield_def_id: Account.current.flexi_field_defs.find_by(name: "Ticket_#{Account.current.id}").id,
                                             flexifield_alias: custom_label, flexifield_name: flexifield_name, account_id: Account.current.id)
    flexifield_def_entry.save
    custom_field = FactoryBot.build( :ticket_field, account_id: Account.current.id,
      name: custom_name, position: 1, flexifield_def_entry_id: flexifield_def_entry.id)
    custom_field.save
    added_ticketfield_data.merge!({"#{custom_field.id}.txt": Hash[custom_field.attributes.except("account_id", "created_at", "updated_at")]})
    added_ticketfield_data
  end

  def modified_ticketfield_data
    ticket_fields = Account.current.ticket_fields.find_by(name: 'impact')
    return {} unless ticket_fields.field_type.eql?("default_impact")
    old_label = ticket_fields.label
    old_field_options = ticket_fields.field_options
    ticket_fields.label = Faker::Name.name
    ticket_fields.field_options = {agent_choices: [{option_id: 1, value: Faker::Name.name}], requester_choices: [{option_id: 1, value: Faker::Name.name}]}
    ticket_fields.save ? [{"#{ticket_fields.id}.txt": { label: [old_label, ticket_fields.label], field_options: [old_field_options, ticket_fields.field_options] }}] : []
  end

  def deleted_ticketfield_data
    ticket_fields = Account.current.ticket_fields.find_by(field_type: "custom_paragraph")
    deleted_data = {"#{ticket_fields.id}.txt": Hash[ticket_fields.attributes.except("account_id", "created_at", "updated_at")]}
    ticket_fields.destroy ? deleted_data : {}
  end

  def modified_ticketsource_data
    ticket_source = Account.current.ticket_sources.last
    old_value = ticket_source.value
    ticket_source.value = Faker::Name.name
    ticket_source.save ? [{"#{ticket_source.id}.txt": {value: [old_value, ticket_source.value]}}] : []
  end

  def added_ticketsource_data
    added_ticketsource_data = {}
    ticket_source = Account.current.ticket_sources.last
    source_field = Account.current.ticket_sources.build(value: Faker::Name.name, choice_id: ticket_source.choice_id + 1 , account_id: Account.current.id,
      position: ticket_source.position + 1, visible: true, field_type: 1)
    source_field.save
    added_ticketsource_data.merge!({"#{source_field.id}.txt": Hash[source_field.attributes.except('account_id', 'created_at', 'updated_at')]})
    added_ticketsource_data
  end

  def deleted_ticketsource_data
    ticket_source = Account.current.ticket_sources.last
    return {} unless ticket_source.default.eql?('false')
    deleted_data = {"#{ticket_source.id}.txt": Hash[ticket_source.attributes.except('account_id', 'created_at', 'updated_at')]}
    ticket_source.destroy ? deleted_data : {}
  end
end
