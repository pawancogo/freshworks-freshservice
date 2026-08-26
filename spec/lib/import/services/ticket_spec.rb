# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Import::Services::Ticket do
  include Import::Freshdesk::FlexiField
  include ParserUtil

  setup :activate_authlogic

  before_all do
    @account.make_current
  end

  before(:each) do
    @account.clear_ticket_fields_from_cache
  end

  it 'should save ticket with non filterable field data' do
    label = "new_tf_#{Faker::Name.name.parameterize('_')}"
    field_details = { type: 'text',
                       field_type: 'custom_text',
                       label: label,
                       label_in_portal: label,
                       name: label,
                       description: '',
                       active: true,
                       required: false,
                       required_for_closure: false,
                       visible_in_portal: true,
                       editable_in_portal: true,
                       required_in_portal: false,
                       visible_in_approvals_page: true,
                       id: 1,
                       action: 'create',
                       import_id: 1
    }
    set_current_account
    save_custom_fields(field_details.to_xml, 100)
    text_field = @account.ticket_fields.find_by(import_id: 1)
    expect(text_field.label).to eq(label)

    ticket_params = {
      subject: 'import test ticket',
      status: Ticket::TicketField::TicketStatus::OPEN,
      import_id: 111,
      email: Faker::Internet.email
    }

    Account.current.clear_all_ticket_custom_fields
    custom_hash = {}
    custom_hash[text_field.name] = 'import testing'
    Import::Services::Ticket.new({ticket_params: ticket_params, custom_fields_params: custom_hash, account: @account}).create_ticket
    ticket = @account.tickets.find_by(subject: "import test ticket")
    ticket.should be_an_instance_of(Helpdesk::Ticket)
    ticket.destroy
  end

  it 'should save ticket with non filterable field data and truncate string fields which has more than 255 characters' do
    label = "new_tf_#{Faker::Name.name.parameterize('_')}"
    field_details = { type: 'text',
                      field_type: 'custom_text',
                      label: label,
                      label_in_portal: label,
                      name: label,
                      description: '',
                      active: true,
                      required: false,
                      required_for_closure: false,
                      visible_in_portal: true,
                      editable_in_portal: true,
                      required_in_portal: false,
                      visible_in_approvals_page: true,
                      id: 1,
                      action: 'create',
                      import_id: 1
    }
    set_current_account
    save_custom_fields(field_details.to_xml, 100)
    text_field = @account.ticket_fields.find_by(import_id: 1)
    expect(text_field.label).to eq(label)

    ticket_params = {
      subject: 'import test ticket',
      status: Ticket::TicketField::TicketStatus::OPEN,
      import_id: 111,
      email: Faker::Internet.email
    }

    Account.current.clear_all_ticket_custom_fields
    custom_hash = {}
    custom_hash[text_field.name] = 'updating the field with more than 255 characters. It should truncate and save the data. updating the field with more than 255 characters. It should truncate and save the data.updating the field with more than 255 characters. It should truncate and save the data. updating the field with more than 255 characters. It should truncate and save the data'
    Import::Services::Ticket.new({ticket_params: ticket_params, custom_fields_params: custom_hash, account: @account}).create_ticket
    ticket = @account.tickets.find_by(subject: "import test ticket")
    ticket.should be_an_instance_of(Helpdesk::Ticket)
    ticket.destroy
  end

  it 'should not create date fields more than the special limit' do
    (Import::CustomField::NEW_FLEXIFIELD_LIMITS[:date] + 5).times do |count|
      label = "new_date_#{Faker::Name.name.parameterize('_')}"
      field_details = { type: 'date',
                        field_type: 'custom_date',
                        label: label,
                        label_in_portal: label,
                        name: "label_#{count}",
                        description: '',
                        active: true,
                        required: false,
                        required_for_closure: false,
                        visible_in_portal: true,
                        editable_in_portal: true,
                        required_in_portal: false,
                        visible_in_approvals_page: true,
                        id: count + 1,
                        action: 'create',
                        import_id: count + 1
      }
      set_current_account
      save_custom_fields(field_details.to_xml, 100)
    end
  end
end
