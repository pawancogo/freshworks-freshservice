# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Import::Freshdesk::FlexiField do
  include Import::Freshdesk::FlexiField

  setup :activate_authlogic

  before_all do
    @current_account = @account.make_current
  end

  before(:each) do
    @account.clear_ticket_fields_from_cache
  end

  def create_field_spec
    field_details = { type: 'text',
                      field_type: 'custom_text',
                      name: 'cf_text1_123',
                      label: 'text1',
                      label_in_portal: 'text1',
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
    @account.ticket_fields.find_by(import_id: 1)
  end

  def create_ticket_type_field_spec(workspace_name = Workspace.global_workspace_name)
    field_details = {
      id: 2,
      name: "ticket_type",
      label: "Type",
      label_in_portal: "Type",
      description: "Ticket type",
      active: true,
      type: 'default_ticket_type',
      field_type: "default_ticket_type",
      position: 101,
      required: false,
      visible_in_portal: true,
      editable_in_portal: false,
      required_in_portal: false,
      required_for_closure: false,
      flexifield_def_entry_id: nil,
      created_at: "2018-05-01T15:25:07+02:00",
      updated_at: "2022-07-01T16:13:12+02:00",
      default: true,
      deleted: false,
      filterable_in_portal: false,
      import_id: 2,
      action: "create",
      option: {
        id: "Informatie",
        value: "Informatie"
      }
    }
    set_current_account
    save_custom_fields(field_details.to_xml(root: 'field'), 101, workspace_name)
    @account.ticket_fields.find_by(import_id: 2)
  end

  it 'should save non filterable custom fields' do
    text_field = create_field_spec
    expect(text_field.label).to eq('text1')
  end

  it 'should save non filterable custom fields with read flag enabled' do
    text_field = create_field_spec
    expect(text_field.label).to eq('text1')
    expect(text_field.field_type).to eq('custom_text')
    expect(text_field.flexifield_def_entry).to eq(nil)
    expect(text_field.prefered_ff_col).to be_present
  end

  it 'should migrate ticket type custom fields' do
    @current_account = @account.make_current
    global_workspace = @current_account.global_workspace_from_cache.make_current
    ticket_type_field = create_ticket_type_field_spec(global_workspace.name)
    expect(ticket_type_field.label).to eq('Custom Ticket Type')
    expect(ticket_type_field.field_type).to eq('custom_dropdown')
    expect(ticket_type_field.flexifield_def_entry).to be_nil
    expect(ticket_type_field.choices).to eq([%w(Informatie Informatie)])
  end
end
