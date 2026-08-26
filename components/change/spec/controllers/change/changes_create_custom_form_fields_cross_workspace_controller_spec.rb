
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
  it("private change create with required custom text field present across workspaces") do
    begin
      (stub_private_api
      workspace_setup("change")
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_text", :type => "change")
      new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_text", :type => "change")
      custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, Faker::Lorem.characters(number: 30))
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      new_workspace_custom_field&.destroy
      primary_workspace_custom_field&.destroy
      new_workspace&.destroy)
    end
  end
  it("private change create with required custom paragraph field present across workspaces") do
    begin
      (stub_private_api
      workspace_setup("change")
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_paragraph", :type => "change")
      new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_text", :type => "change")
      custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, Faker::Lorem.characters(number: 30))
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      new_workspace_custom_field&.destroy
      primary_workspace_custom_field&.destroy
      new_workspace&.destroy)
    end
  end
  it("private change create with required custom number field present across workspaces") do
    begin
      (stub_private_api
      workspace_setup("change")
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_number", :type => "change")
      new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_number", :type => "change")
      custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, Faker::Number.number(digits: 5).to_i)
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      new_workspace_custom_field&.destroy
      primary_workspace_custom_field&.destroy
      new_workspace&.destroy)
    end
  end
  it("private change create with required custom decimal field present across workspaces") do
    begin
      (stub_private_api
      workspace_setup("change")
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_decimal", :type => "change")
      new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_decimal", :type => "change")
      custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, "57322.53")
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      new_workspace_custom_field&.destroy
      primary_workspace_custom_field&.destroy
      new_workspace&.destroy)
    end
  end
  it("private change create with required custom checkbox field present across workspaces") do
    begin
      (stub_private_api
      workspace_setup("change")
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_checkbox", :type => "change")
      new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_checkbox", :type => "change")
      custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, true)
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      new_workspace_custom_field&.destroy
      primary_workspace_custom_field&.destroy
      new_workspace&.destroy)
    end
  end
  it("private change create with required custom date field present across workspaces") do
    begin
      stub_private_api
      workspace_setup('change')
      new_workspace = create_workspace(name: 'IT Equivalent', template_type: :it)
      primary_workspace_custom_field = custom_field_builder(primary_workspace, required: true, field_type: 'custom_date', type: 'change')
      new_workspace_custom_field = custom_field_builder(new_workspace, required: true, field_type: 'custom_date', type: 'change')
      custom_field_name = primary_workspace_custom_field.name.split('_')[0...-1].join('_')
      params = custom_field_params(primary_workspace, custom_field_name, Time.zone.now)
      post(:create, construct_params({ type: 'CHANGE' }, params))
      custom_field_assert(params, custom_field_name, true)
    ensure
      stub_public_api
      new_workspace_custom_field&.destroy
      primary_workspace_custom_field&.destroy
      new_workspace&.destroy
    end
  end
  it("private change create with required custom dropdown field present across workspaces") do
    begin
      (stub_private_api
      workspace_setup("change")
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_dropdown", :type => "change")
      new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_dropdown", :type => "change")
      custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, primary_workspace_custom_field.reload.choices.first[0])
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      new_workspace_custom_field&.destroy
      primary_workspace_custom_field&.destroy
      new_workspace&.destroy)
    end
  end
  it("private change create with required custom multiselect field present across workspaces") do
    begin
      stub_private_api
      workspace_setup("change")
      primary_workspace_custom_field = custom_multiselect_field_builder(primary_workspace, :required => true, :type => "change")
      custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
      params = custom_field_params(primary_workspace, custom_field_name, primary_workspace_custom_field.picklist_values.pluck(:value))
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_field_assert(params, custom_field_name)
    ensure
      stub_public_api
      primary_workspace_custom_field&.destroy
    end
  end
  it("private change create with required nested field field present across workspaces") do
    begin
      (stub_private_api
      workspace_setup("change")
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "nested_field", :type => "change")
      new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "nested_field", :type => "change")
      custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
      params = nested_field_params(primary_workspace, custom_field_name, primary_workspace_custom_field)
      post(:create, construct_params({ :type => "CHANGE" }, params))
      nested_field_assert(params, custom_field_name, primary_workspace_custom_field))
    ensure
      (stub_public_api
      new_workspace_custom_field&.destroy
      primary_workspace_custom_field&.destroy
      new_workspace&.destroy)
    end
  end
  it("private change create with custom planning field present across workspace") do
    begin
      (stub_private_api
      workspace_setup("change")
      new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
      primary_workspace_custom_field = custom_planning_field_builder(primary_workspace)
      new_workspace_custom_field = custom_planning_field_builder(new_workspace)
      custom_field_name = primary_workspace_custom_field.name
      params = custom_planning_field_params(primary_workspace, custom_field_name, :description => Faker::Lorem.paragraph)
      post(:create, construct_params({ :type => "CHANGE" }, params))
      custom_planning_field_assert(params, custom_field_name))
    ensure
      (stub_public_api
      new_workspace&.destroy
      primary_workspace_custom_field&.destroy
      new_workspace_custom_field&.destroy)
    end
  end
end
