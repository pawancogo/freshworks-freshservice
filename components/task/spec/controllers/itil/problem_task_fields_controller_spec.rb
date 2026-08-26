# frozen_string_literal: true
require_relative '../../spec_helper'
module Itil
  RSpec.describe ProblemTaskFieldsController, type: :controller, v2_controller: true do
    include FormFieldTestHelper
    include WorkspaceHelper

    routes { Task::Engine.routes }

    before do
      setup
      problem_task_form_setup
      @account.features.itil_modules.create
    end
    def field_class
      Itil::ItTaskFormField
    end
    def mod
      :problem
    end
    def field_class_name
      :problem_task_field
    end
    def problem_task_form_setup
      form.destroy if form
      it_task_form = @account.send("build_#{mod}_task_form", name: "#{mod.to_s.titleize} Task Form".freeze, fields: FormService::ItTaskFields.get_default_fields)
      it_task_form.save!
    end
    it "index problem task default fields without feature" do
      @account.features.itil_modules.destroy
      get(:index, controller_params)
      assert_response(403)
      response = JSON.parse(@response.body)
      expect("require_feature").to(eq(response["code"]))
      @account.features.itil_modules.create
    end
    it "index problem task default fields" do
      get(:index, controller_params)
      assert_response(200)
      response = JSON.parse(@response.body)
      additional_fields = %w[planned_start_date planned_end_date planned_effort]
      expect(FormService::ItTaskFields.get_default_fields.map { |x| x[:name] } - additional_fields).to(eq(response[root_key].map { |x| x['name'] }))
    end
    it "update problem task default fields" do
      all_fields = task_fields
      all_fields.detect { |x| (x[:name] == "description") }.merge!(field_options: ({ required_for_create: true, required_for_closure: false }))
      put(:update, construct_params(problem_task_field: all_fields.to_json))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      updated_field = updated_response[root_key].detect { |x| (x["name"] == "description") }
      expect("true").to(eq(updated_field["field_options"]["required_for_create"]))
    end
    it "create custom field" do
      create_opts = { label: Faker::Name.name, position: task_fields.length, type: 1004, field_options: ({ required_for_create: false, required_for_closure: false }) }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      new_field = updated_response[root_key].detect { |x| (x["label"] == create_opts[:label]) }
      expect(true).to(eq(new_field.present?))
      expect(create_opts[:type]).to(eq(new_field["type"]))
      expect(create_opts[:field_options][:required_for_create].to_s).to(eq(new_field["field_options"]["required_for_create"]))
      expect(create_opts[:field_options][:required_for_closure].to_s).to(eq(new_field["field_options"]["required_for_closure"]))
    end
    it "custom default name" do
      create_opts = { label: "\u0645\u0631\u062D\u0628\u0627", position: task_fields.length, type: 1004, field_options: ({ required_for_create: true, required_for_closure: false }) }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      new_field = updated_response[root_key].detect { |x| (x["label"] == create_opts[:label]) }
      cf_field = updated_response[root_key].detect { |x| (x["name"] == "cf_") }
      expect(false).to(eq(cf_field.present?))
      expect(true).to(eq(new_field.present?))
      expect(create_opts[:type]).to(eq(new_field["type"]))
      expect(create_opts[:field_options][:required_for_create].to_s).to(eq(new_field["field_options"]["required_for_create"]))
      expect(create_opts[:field_options][:required_for_closure].to_s).to(eq(new_field["field_options"]["required_for_closure"]))
    end
    it "update custom field" do
      create_opts = { label: Faker::Name.name, position: task_fields.length, type: 1004 }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      @account.reload
      all_fields = task_fields
      update_opts = { label: Faker::Name.name, position: 1, field_options: ({ required_for_create: true, required_for_closure: false }) }
      all_fields.detect { |x| (x[:label] == create_opts[:label]) }.merge!(update_opts)
      put(:update, construct_params(problem_task_field: all_fields.to_json))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      updated_field = updated_response[root_key].detect { |x| (x["label"] == update_opts[:label]) }
      expect(update_opts[:field_options][:required_for_create].to_s).to(eq(updated_field["field_options"]["required_for_create"]))
      expect(1).to(eq(updated_field["position"]))
    end
    it "delete custom field" do
      create_opts = { label: Faker::Name.name, position: task_fields.length, type: 1004, dom_type: "number" }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      @account.reload
      all_fields = task_fields
      all_fields.detect { |x| (x[:label] == create_opts[:label]) }.merge!(deleted: true)
      put(:update, construct_params(problem_task_field: all_fields.to_json))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      deleted_field = updated_response[root_key].detect { |x| (x["label"] == create_opts[:label]) }
      expect(false).to(eq(deleted_field.present?))
    end
    it "default field deletion" do
      all_fields = task_fields
      all_fields.detect { |x| x[:name].eql?("description") }.merge!(action: "delete")
      put(:update, construct_params(problem_task_field: all_fields.to_json))
      assert_response(200)
      form.reload
      all_fields = task_fields
      note_field = all_fields.detect { |x| x[:name].eql?("description") }
      expect(true).to(eq(note_field.present?))
      expect(false).to(eq(note_field[:deleted]))
    end
    it "field limit check" do
      new_fields = []
      construct_field_limits(:it_task).each do|field|
        field[:field_limit].times do |_limit|
          (new_fields << construct_field_opts(label: Faker::Name.name, type: field[:type]))
        end
      end
      put(:update, construct_params(problem_task_field: new_fields.to_json))
      assert_response(400)
      error_msg = JSON.parse(@response.body)["message"]["error_msg"]
      expect(error_msg.join.include?("Max custom fields reached")).to(eq(true))
    end
    it "duplicate choice check" do
      choice_value = Faker::Name.name
      choice_opts = [{ id: "1", value: choice_value, position: 1 }]
      create_opts = { label: Faker::Name.name, position: task_fields.length, type: 1003, choices: choice_opts }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      @account.reload
      all_fields = task_fields
      dropdown = all_fields.detect { |x| (x[:label] == create_opts[:label]) }
      dropdown[:choices] = dropdown[:choices].dup.push(id: "2", value: choice_value)
      put(:update, construct_params(problem_task_field: all_fields.to_json))
      assert_response(400)
      error_msg = JSON.parse(@response.body)["message"]["error_msg"]
      expect(error_msg.join.include?("Duplicate choices are not allowed")).to(eq(true))
    end

    it 'should get field name with proper escaping script tags' do
      @account.features.custom_translations.create
      create_opts = { label: CGI.escapeHTML('<img src=x onerror=confirm()>'), placeholder: CGI.escapeHTML('<img src=x onerror=confirm()>'), position: task_fields.length, type: 1004, field_options: ({ required_for_create: false, required_for_closure: false }) }
      custom_field_hash = get_a_custom_field(create_opts)
      put(:update, construct_params(custom_field_hash))
      assert_response(200)
      updated_response = JSON.parse(@response.body)
      new_field = updated_response[root_key].detect { |x| (x['label'] == create_opts[:label]) }
      expect(true).to(eq(new_field.present?))
      expect(create_opts[:placeholder]).to(eq(new_field['placeholder']))
      @account.features.custom_translations.destroy
    end

    def task_fields
      Itil::ItTaskFormFieldBlueprint.render_as_hash(form.active_fields, view: :private_api)
    end
    def root_key
      "problem_task_fields".freeze
    end
    after do
      delete_custom_fields
    end
    def form
      @account.send("#{mod}_task_form")
    end

    describe '#index' do
      context '#ESM privilege verification' do
        before(:each) do
          @account = Account.current
          @account.reload
          @primary_ws = Workspace.primary_workspace
        end

        def workspace_info(role)
          {
            workspace_info: [
              { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: role.id }] }
            ]
          }
        end

        it 'should load problem task fields if user has view problem access' do
          test_role = create_role(privilege_list: %w[view_problems])
          user = add_test_esm_agent(@account, workspace_info(test_role))
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
          get :index, params: controller_params(version: 'private')[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        end

        it 'should load problem task fields if user has edit problem access' do
          test_role = create_role(privilege_list: %w[edit_problems])
          user = add_test_esm_agent(@account, workspace_info(test_role))
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
          get :index, params: controller_params(version: 'private')[:params]
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        end

      end
    end
  end
end
