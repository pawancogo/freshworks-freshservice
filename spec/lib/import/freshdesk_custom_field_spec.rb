# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Import::FreshdeskCustomField do
  include Import::FreshdeskCustomField
  include WorkspaceHelper

  setup :activate_authlogic

  before(:each) do
    @account.clear_ticket_fields_from_cache
  end

  def create_field_spec(type, field_name = nil)
    create_field_fd_fs(field_details(type, field_name), @account)
    @account.ticket_fields.find_by(import_id: 1)
  end

  def field_details(type, field_name = nil)
    {
      type: type,
      field_type: "custom_#{type}",
      name: "#{type}_123",
      label: field_name || "#{type}1",
      label_in_portal: field_name || "#{type}1",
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
  end

  def create_nested_field_spec(level_names)
    field_hash = field_details('dropdown', level_names[0])
    field_hash[:field_type] = 'nested_field'
    field_choices = [
      ['South Africa', '0', [['Jacques Kallis', '0'], ['AB De Villiers', '0'], ['Alan Donald', '0']]],
      ['England', '0', [['Paul Collingwood', '0'], ['Alec Stewart', '0'], ['James Anderson', '0']]]
    ]
    field_hash[:choices] = field_choices
    levels = [
      { name: level_names[1].downcase, label: level_names[1], label_in_portal: level_names[1], description: '', level: 2, id: nil, position: 4, type: 'dropdown', action: 'create' }
    ]
    field_hash[:nested_ticket_field] = levels
    create_field_fd_fs(field_hash, @account)
    @account.ticket_fields.find_by(import_id: 1)
  end

  it 'should create new non filterable field from freshdesk import' do
    text_field = create_field_spec('text')
    expect(text_field.label).to eq('text1')
  end

  it 'should create new non filterable field from freshdesk import with read flag enabled' do
    text_field = create_field_spec('text')
    expect(text_field.label).to eq('text1')
    expect(text_field.field_type).to eq('custom_text')
    expect(text_field.flexifield_def_entry).to eq(nil)
    expect(text_field.prefered_ff_col).to be_present
  end

  it 'should create new dropdown field from freshdesk import with read and new limit flag enabled' do
    dropdown_field = create_field_spec('dropdown')
    expect(dropdown_field.label).to eq('dropdown1')
    expect(dropdown_field.field_type).to eq('custom_dropdown')
  end

  it 'should create new nested field from freshdesk import' do
    Thread.current["zenimport_#{Account.current.id}"] = true
    labels = [Faker::Lorem.characters(number: 7), Faker::Lorem.characters(number: 7)]
    nested_field = create_nested_field_spec(labels)
    expect(nested_field.label).to eq(labels[0])
    expect(nested_field.field_type).to eq('nested_field')
    Thread.current["zenimport_#{Account.current.id}"] = nil
  end

  it 'should create new dropdown field from freshdesk import with read and new limit flag enabled' do

    primary_workspace = Workspace.primary_workspace
    field_name = Faker::Name.name
    dropdown_field = create_field_spec('dropdown', field_name)
    expect(dropdown_field.label).to eq(field_name)
    expect(dropdown_field.workspace_id).to eq(primary_workspace.display_id)
  end

  it 'should create new field from freshdesk import in current workspace' do
    @current_account = @account.make_current
    @current_context = @current_account.workspaces_from_cache.last.make_current
    field_name = Faker::Name.name
    new_field_details = field_details('text', field_name)
    new_field_details[:workspace_id] = @current_context.display_id
    new_field_details[:import_id] = 100
    create_field_fd_fs(new_field_details, @current_account, @current_context)
    created_field = @current_context.ticket_fields.reload.find_by(import_id: new_field_details[:import_id])
    expect(created_field.label).to eq(field_name)
    expect(created_field.name).to eq("text_#{@current_account.id}")
    expect(created_field.workspace_id).to eq(@current_context.display_id)
    expect(created_field.default).to be_falsey

    # creating nested field
    nested_field_details = {
      name: "nested_field_#{@current_account.id}",
      label: "nested_field_#{@current_account.id}",
      label_in_portal: "nested_field_#{@current_account.id}",
      level: 2
    }
    is_nested_field_saved = create_nested_field(created_field, nested_field_details, @current_account)
    expect(is_nested_field_saved).to be_truthy
    nested_field = created_field.nested_fields.reload.find_by(name: nested_field_details[:name])
    expect(nested_field.name).to eq(nested_field_details[:name])
    expect(nested_field.level).to eq(nested_field_details[:level])
    Workspace.reset_current
  end

  it 'should create new field from freshdesk import in primary workspace if no workspace_id is passed' do
    @current_account = @account.make_current
    primary_workspace = Workspace.primary_workspace.make_current
    field_name = Faker::Name.name
    new_field_details = field_details('text', field_name)
    new_field_details[:import_id] = 200
    new_field_details[:name] = "text2_#{@current_account.id}"
    create_field_fd_fs(new_field_details, @current_account)
    created_field = primary_workspace.ticket_fields.reload.find_by(import_id: new_field_details[:import_id])
    expect(created_field.label).to eq(field_name)
    expect(created_field.name).to eq("text2_#{@current_account.id}")
    expect(created_field.workspace_id).to eq(primary_workspace.display_id)
    expect(created_field.default).to be_falsey
  end
end
