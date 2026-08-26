
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
require(Rails.root.join("spec/support/workspaces_helper.rb"))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_form_fields_helper.rb'))
require_relative '../../spec_helper'

RSpec.describe Change::ChangesController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include(Itil::ChangeHelper)
  include(JsonPattern)
  include(AttachmentHelper)
  include(Ticket::TicketsTestHelper)
  include(Itil::AdminHelper)
  include(WorkspacesHelper)
  include(Itil::WorkspaceHelper)
  include(Itil::WorkspaceFormFieldsHelper)
  include(Change::WorkspaceHelper)
  include(Change::WorkspaceCreateAssertHelper)
  include WorkspaceHelper
  before do
    setup
    Sidekiq::Worker.clear_all
    @account.change_fields.custom_fields.destroy_all
  end
  after { nil }
  it("private change create with custom text field with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      custom_field = custom_field_builder(primary_workspace, :field_type => "custom_text", :type => "change")
      custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, Faker::Lorem.characters(number: 30))
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      custom_field&.destroy)
    end
  end
  it("private change create with custom paragraph field with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      custom_field = custom_field_builder(primary_workspace, :field_type => "custom_paragraph", :type => "change")
      custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, Faker::Lorem.characters(number: 30))
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      custom_field&.destroy)
    end
  end
  it("private change create with custom number field with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      custom_field = custom_field_builder(primary_workspace, :field_type => "custom_number", :type => "change")
      custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, Faker::Number.number(digits: 5).to_i)
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      custom_field&.destroy)
    end
  end
  it("private change create with custom decimal field with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      custom_field = custom_field_builder(primary_workspace, :field_type => "custom_decimal", :type => "change")
      custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, "57322.53")
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      custom_field&.destroy)
    end
  end
  it("private change create with custom checkbox field with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      custom_field = custom_field_builder(primary_workspace, :field_type => "custom_checkbox", :type => "change")
      custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, true)
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      custom_field&.destroy)
    end
  end
  it("private change create with custom date field with workspace") do
    begin
      stub_private_api
      workspace_setup('change')
      custom_field = custom_field_builder(primary_workspace, field_type: 'custom_date', type: 'change')
      custom_field_name = custom_field.name.split('_')[0...-1].join('_')
      params = custom_field_params(primary_workspace, custom_field_name, Time.zone.now)
      post(:create, construct_params({ type: 'CHANGE' }, params))
      custom_field_assert(params, custom_field_name, true)
    ensure
      stub_public_api
      custom_field&.destroy
    end
  end
  it("private change create with custom dropdown field with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      custom_field = custom_field_builder(primary_workspace, :field_type => "custom_dropdown", :type => "change")
      custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, custom_field.reload.choices.first[0])
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      custom_field&.destroy)
    end
  end
  it("private change create with custom multiselect field with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      custom_field = custom_multiselect_field_builder(primary_workspace, :required => true, :type => "change")
      custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, custom_field.picklist_values.pluck(:value))
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      custom_field&.destroy)
    end
  end
  it("private change create with nested field field with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      custom_field = custom_field_builder(primary_workspace, :field_type => "nested_field", :type => "change")
      custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
      params = nested_field_params(primary_workspace, custom_field_name, custom_field)
      post(:create, construct_params({ :type => "CHANGE" }, params))
      nested_field_assert(params, custom_field_name, custom_field))
    ensure
      (stub_public_api
      custom_field&.destroy)
    end
  end
  it("private change create with custom planning field with workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      custom_field = custom_planning_field_builder(primary_workspace)
      custom_field_name = custom_field.name
      params = custom_planning_field_params(primary_workspace, custom_field_name, :description => Faker::Lorem.paragraph)
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_planning_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      custom_field&.destroy)
    end
  end
end
