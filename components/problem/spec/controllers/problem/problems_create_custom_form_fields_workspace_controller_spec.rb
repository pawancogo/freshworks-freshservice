require Rails.root.join('components/problem/spec/spec_helper.rb')
require(Rails.root.join("spec/support/itil/admin_helper.rb"))
require(Rails.root.join("spec/support/workspaces_helper.rb"))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_form_fields_helper.rb'))
require(Rails.root.join('components/itil/spec/helpers/itil/workspace_helper.rb'))
module Problem
  RSpec.describe ProblemsController, type: :controller, v2_controller: true do
    routes { Problem::Engine.routes }
    include(::JsonPattern)
    include(::Itil::ProblemHelper)
    include(::ProblemTestHelper)
    include(::Ticket::TicketsTestHelper)
    include(::WorkspacesHelper)
    include(::Itil::AdminHelper)
    include(::Itil::WorkspaceFormFieldsHelper)
    include(::Problem::WorkspaceHelper)
    include(::Itil::WorkspaceHelper)
    include(::Problem::WorkspaceCreateAssertHelper)
    before do
      setup
      Sidekiq::Worker.clear_all
      @account.problem_fields.custom_fields.destroy_all
    end
    it("private problem create with custom text field with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        custom_field = custom_field_builder(primary_workspace, :field_type => "custom_text", :type => "problem")
        custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, Faker::Lorem.characters(number: 30))
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        custom_field&.destroy)
      end
    end
    it("private problem create with custom paragraph field with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        custom_field = custom_field_builder(primary_workspace, :field_type => "custom_paragraph", :type => "problem")
        custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, Faker::Lorem.characters(number: 30))
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        custom_field&.destroy)
      end
    end
    it("private problem create with custom number field with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        custom_field = custom_field_builder(primary_workspace, :field_type => "custom_number", :type => "problem")
        custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, Faker::Number.number(digits: 5).to_i)
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        custom_field&.destroy)
      end
    end
    it("private problem create with custom decimal field with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        custom_field = custom_field_builder(primary_workspace, :field_type => "custom_decimal", :type => "problem")
        custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, "57322.53")
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        custom_field&.destroy)
      end
    end
    it("private problem create with custom checkbox field with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        custom_field = custom_field_builder(primary_workspace, :field_type => "custom_checkbox", :type => "problem")
        custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, true)
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        custom_field&.destroy)
      end
    end
    it("private problem create with custom date field with workspace") do
      begin
        stub_private_api
        workspace_setup('problem')
        custom_field = custom_field_builder(primary_workspace, field_type: 'custom_date', type: 'problem')
        custom_field_name = custom_field.name.split('_')[0...-1].join('_')
        params = custom_field_params(primary_workspace, custom_field_name, Time.zone.now)
        post(:create, construct_params({ type: 'PROBLEM' }, params))
        custom_field_assert(params, custom_field_name, true)
      ensure
        stub_public_api
        custom_field&.destroy
      end
    end
    it("private problem create with custom dropdown field with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        custom_field = custom_field_builder(primary_workspace, :field_type => "custom_dropdown", :type => "problem")
        custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
        params = custom_field_params(primary_workspace, custom_field_name, custom_field.reload.choices.first[0])
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        custom_field_assert(params, custom_field_name))
      ensure
        (stub_public_api

        custom_field&.destroy)
      end
    end
    it("private problem create with nested field field with workspace") do
      begin
        (stub_private_api
        workspace_setup("problem")
        custom_field = custom_field_builder(primary_workspace, :field_type => "nested_field", :type => "problem")
        custom_field_name = custom_field.name.split("_")[(0...-1)].join("_")
        params = nested_field_params(primary_workspace, custom_field_name, custom_field)
        post(:create, construct_params({ :type => "PROBLEM" }, params))
        nested_field_assert(params, custom_field_name, custom_field))
      ensure
        (stub_public_api

        custom_field&.destroy)
      end
    end
  end
end
