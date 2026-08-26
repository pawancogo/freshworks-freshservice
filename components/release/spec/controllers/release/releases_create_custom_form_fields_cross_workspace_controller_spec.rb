require_relative '../../spec_helper'
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
require(Rails.root.join("spec/support/workspaces_helper.rb"))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_form_fields_helper.rb'))
module Release
  RSpec.describe ReleasesController, type: :controller, v2_controller: true do
    routes { Release::Engine.routes }
    include(::Itil::ReleaseHelper)
    include(::JsonPattern)
    include(::AttachmentHelper)
    include(::Ticket::TicketsTestHelper)
    include(::Itil::AdminHelper)
    include(::WorkspacesHelper)
    include(::Itil::WorkspaceHelper)
    include(::Itil::WorkspaceFormFieldsHelper)
    include(::Release::WorkspaceHelper)
    include(::Release::WorkspaceCreateAssertHelper)
    before do
      setup
      Sidekiq::Worker.clear_all
      @account.release_fields.custom_fields.destroy_all
    end
    it("private release create with required custom text field present across workspaces") do
      begin
        (stub_private_api
        workspace_setup("release")
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_text", :type => "release")
        new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_text", :type => "release")
        custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, Faker::Lorem.characters(number: 30))
        post(:create, construct_params({ :type => "RELEASE" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        new_workspace_custom_field&.destroy
        primary_workspace_custom_field&.destroy
        new_workspace&.destroy)
      end
    end
    it("private release create with required custom paragraph field present across workspaces") do
      begin
        (stub_private_api
        workspace_setup("release")
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_paragraph", :type => "release")
        new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_text", :type => "release")
        custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, Faker::Lorem.characters(number: 30))
        post(:create, construct_params({ :type => "RELEASE" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        new_workspace_custom_field&.destroy
        primary_workspace_custom_field&.destroy
        new_workspace&.destroy)
      end
    end
    it("private release create with required custom number field present across workspaces") do
      begin
        (stub_private_api
        workspace_setup("release")
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_number", :type => "release")
        new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_number", :type => "release")
        custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, Faker::Number.number(digits: 5).to_i)
        post(:create, construct_params({ :type => "RELEASE" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        new_workspace_custom_field&.destroy
        primary_workspace_custom_field&.destroy
        new_workspace&.destroy)
      end
    end
    it("private release create with required custom decimal field present across workspaces") do
      begin
        (stub_private_api
        workspace_setup("release")
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_decimal", :type => "release")
        new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_decimal", :type => "release")
        custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, "57322.53")
        post(:create, construct_params({ :type => "RELEASE" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        new_workspace_custom_field&.destroy
        primary_workspace_custom_field&.destroy
        new_workspace&.destroy)
      end
    end
    it("private release create with required custom checkbox field present across workspaces") do
      begin
        (stub_private_api
        workspace_setup("release")
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_checkbox", :type => "release")
        new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_checkbox", :type => "release")
        custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, true)
        post(:create, construct_params({ :type => "RELEASE" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        new_workspace_custom_field&.destroy
        primary_workspace_custom_field&.destroy
        new_workspace&.destroy)
      end
    end
    it("private release create with required custom date field present across workspaces") do
      begin
        stub_private_api
        workspace_setup('release')
        new_workspace = create_workspace(name: 'IT Equivalent', template_type: :it)
        primary_workspace_custom_field = custom_field_builder(primary_workspace, required: true, field_type: 'custom_date', type: 'release')
        new_workspace_custom_field = custom_field_builder(new_workspace, required: true, field_type: 'custom_date', type: 'release')
        custom_field_name = primary_workspace_custom_field.name.split('_')[0...-1].join('_')
        params = custom_field_params(primary_workspace, custom_field_name, Time.zone.now)
        post(:create, construct_params({ type: 'RELEASE' }, params))
        custom_field_assert(params, custom_field_name, true)
      ensure
        stub_public_api
        new_workspace_custom_field&.destroy
        primary_workspace_custom_field&.destroy
        new_workspace&.destroy
      end
    end
    it("private release create with required custom dropdown field present across workspaces") do
      begin
        (stub_private_api
        workspace_setup("release")
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "custom_dropdown", :type => "release")
        new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "custom_dropdown", :type => "release")
        custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, primary_workspace_custom_field.reload.choices.first[0])
        post(:create, construct_params({ :type => "RELEASE" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        new_workspace_custom_field&.destroy
        primary_workspace_custom_field&.destroy
        new_workspace&.destroy)
      end
    end
    it("private release create with required nested field field present across workspaces") do
      begin
        (stub_private_api
        workspace_setup("release")
        new_workspace = create_workspace(:name => "IT Equivalent", :template_type => :it)
        primary_workspace_custom_field = custom_field_builder(primary_workspace, :required => true, :field_type => "nested_field", :type => "release")
        new_workspace_custom_field = custom_field_builder(new_workspace, :required => true, :field_type => "nested_field", :type => "release")
        custom_field_name = primary_workspace_custom_field.name.split("_")[(0...-1)].join("_")
        params = nested_field_params(primary_workspace, custom_field_name, primary_workspace_custom_field)
        post(:create, construct_params({ :type => "RELEASE" }, params))
        nested_field_assert(params, custom_field_name, primary_workspace_custom_field))
      ensure
        (stub_public_api

        new_workspace_custom_field&.destroy
        primary_workspace_custom_field&.destroy
        new_workspace&.destroy)
      end
    end
  end
end
