# frozen_string_literal: true
require 'spec_helper'
module EmployeeOnboarding
  RSpec.describe BaseController, type: :controller, v2_controller: true do
    include JsonPattern
    include OnboardingFormsHelper
    include GroupHelper
    include Itil::RequesterGroupHelper
    include Catalog::ItemHelper
    def wrap_cname(params)
      { base: params }
    end
    before do
      setup
    end
    before_all do
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      build_form if @account.employee_onboarding_form.nil?
    end
    def ensure_v2_onboarding_fields
      actor_form = @account.employee_onboarding_form.actor_form(1)
      return if actor_form.present? && actor_form.fields.present?

      create_v2_fields_and_actors
    end
    it "approvals update without fields" do
      put(:approvals, params: ({ approvals: ({}) }), format: :json)
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["errors"].first, bad_request_error_pattern(:approvals, :invalid_field, code: :invalid_field))
    end
    it "approvals update with incorrect trigger" do
      ensure_v2_onboarding_fields
      dept_field = @account.reload.employee_onboarding_form.actor_form(1).fields[0].id
      rm_field = @account.employee_onboarding_form.actor_form(1).fields[1].id
      put(:approvals, params: ({ fields: ({ department: dept_field, reporting_manager: rm_field }), auto_approve: ({ field1: true }) }), format: :json)
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["errors"].first, bad_request_error_pattern(:field1, :invalid_field, code: :invalid_field))
    end
    it "approvals update" do
      ensure_v2_onboarding_fields
      dept_field = @account.employee_onboarding_form.actor_form(1).fields[0].id
      rm_field = @account.employee_onboarding_form.actor_form(1).fields[1].id
      put(:approvals, params: ({ fields: ({ department: dept_field, reporting_manager: rm_field }), auto_approve: ({ department: true, reporting_manager: true }) }), format: :json)
      assert_response(200)
      actual_response = parse_response(response.body)
      match_json(approvals: ({ fields: ({ department: dept_field, reporting_manager: rm_field }), auto_approve: ({ department: true, reporting_manager: true }) }))
    end
    it "approvals update without trigger" do
      ensure_v2_onboarding_fields
      dept_field = @account.employee_onboarding_form.actor_form(1).fields[0].id
      rm_field = @account.employee_onboarding_form.actor_form(1).fields[1].id
      put(:approvals, params: ({ fields: ({ department: dept_field, reporting_manager: rm_field }) }), format: :json)
      assert_response(200)
      actual_response = parse_response(response.body)
      match_json(approvals: ({ fields: ({ department: dept_field, reporting_manager: rm_field }) }))
    end
    it "initiator group update without params" do
      put(:initiator_groups, construct_params({}))
      assert_response(201)
      actual_response = parse_response(response.body)
      match_json(groups: [], requester_groups: [])
    end
    it "initiator group update with incorrect agent grp id" do
      incorrect_agent_group_id = (Group.last.id + 100)
      expect { Group.find(incorrect_agent_group_id) }.to(raise_error(ActiveRecord::RecordNotFound))
      put(:initiator_groups, construct_params(agent: ([incorrect_agent_group_id]), requester: ([])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["errors"], [bad_request_error_pattern(:agent, I18n.t("js_translations.employee_onboarding.errors.group_not_present"))])
    end
    it "initiator group update with incorrect requester grp id" do
      incorrect_requester_group_id = (Itil::RequesterGroup.last.id + 100)
      expect { Group.find(incorrect_requester_group_id) }.to(raise_error(ActiveRecord::RecordNotFound))
      put(:initiator_groups, construct_params(agent: ([]), requester: ([incorrect_requester_group_id])))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["errors"], [bad_request_error_pattern(:requester, I18n.t("js_translations.employee_onboarding.errors.group_not_present"))])
    end
    it "initiator group update" do
      @onb_form = @account.employee_onboarding_form
      @requester_group_1 = add_manual_requester_group(@account)
      @requester_group_2 = add_manual_requester_group(@account)
      @agent_group_1 = create_group(@account)
      @agent_group_2 = create_group(@account)
      put(:initiator_groups, construct_params(agent: ([@agent_group_1.id, @agent_group_2.id]), requester: ([@requester_group_1.id, @requester_group_2.id])))
      assert_response(201)
      @requester_group_1.destroy
      @requester_group_2.destroy
      @agent_group_1.destroy
      @agent_group_2.destroy
      @onb_form.form_data[:groups] = []
      @onb_form.save(validate: false)
    end
    it "toggle without params" do
      put(:toggle, construct_params({}))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["errors"], [bad_request_error_pattern(:active, :datatype_mismatch, expected_data_type: "Boolean", code: :missing_field)])
    end
    it "toggle with incorrect params" do
      put(:toggle, construct_params(active: ""))
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response["errors"], [bad_request_error_pattern(:active, :datatype_mismatch, code: :datatype_mismatch, expected_data_type: "Boolean", given_data_type: "String", prepend_msg: :input_received)])
    end
    it "toggle" do
      @onb_form = @account.employee_onboarding_form
      put(:toggle, construct_params(active: true))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_json(active: @onb_form.reload.active)
      put(:toggle, construct_params(active: false))
      assert_response(200)
      actual_response = parse_response(response.body)
      match_json(active: @onb_form.reload.active)
    end
    it "about" do
      @onb_form = @account.employee_onboarding_form
      onb_request = @account.employee_onboardings
      get(:about, construct_params({}))
      assert_response(200)
      match_json(active: @onb_form.reload.active, actors: @onb_form.actors_from_cache(true), groups: { groups: [], requester_groups: [] }, waiting_requests: onb_request.all_waiting.any?)
    end
    it "catalog items" do
      get(:catalog_items, construct_params({}))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect((actual_response["items"].count >= 1)).to be_truthy
    end
  end
end
