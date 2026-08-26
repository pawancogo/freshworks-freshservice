# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Rails/HttpPositionalArguments
require 'spec_helper'
module Itil
  RSpec.describe ChangeBusinessRulesController, type: :controller, v2_controller: true do
    include ::BusinessRules::Constants
    def wrap_cname(params = {})
      { change_business_rule: params }
    end
    before do
      setup
      stub_private_api
      @account.make_current
    end
    before_all do
      @account.reload.features.business_rules.create unless @account.reload.features_included?(:business_rules)
    end

    def request_params
      super.merge(type: :change)
    end
    it "list change br" do
      business_rule
      get(:index, controller_params)
      result = parse_response(@response.body)
      assert_response(200)
      expect((result.size >= 1)).to be_truthy
    end
    it "create change br in draft" do
      params = business_rule_params
      post(:create, construct_params(params))
      expect(business_rule.name).to(eq(params[:name]))
      expect(::BusinessRules::Constants::STATE.key(business_rule.state)).to(eq(params[:state].to_sym))
      assert_response(200)
    end
    it "show change br" do
      br = create_br
      get(:show, params: controller_params(id: br.id)[:params])
      assert_includes(response.body, br.name)
      assert_response(200)
    end
    it "show change br with invalid id" do
      get(:show, controller_params(id: -1))
      assert_response(404)
    end
    it "update change br" do
      br = create_br
      params = business_rule_params
      params[:name] = "Change_br_test"
      params[:is_validation] = true
      put(:update, params: construct_params({ id: br.id }, params)[:params])
      expect(br.reload.name).to(eq(params[:name]))
      assert_response(200)
    end
    it "reorder" do
      5.times { create_br }
      business_rules = @account.business_rules.by_module(:change).order_by_position
      position_hash = {}
      br_ids = business_rules.ids.shuffle
      i = 1
      br_ids.each do |br|
        position_hash[br] = i
        i = (i + 1)
      end
      put(:reorder, controller_params(reorderlist: position_hash.to_json))
      after_reorder_br = @account.business_rules.by_module(:change).order_by_position.ids
      assert_response(200)
    end
    it "filtered index" do
      get(:filtered_index, controller_params(status: 1, user_type: 1))
      assert_response(403)
    end
    it "filtered index success" do
      begin
        (allow_any_instance_of(Itil::ChangeBusinessRulesController).to receive(:is_native_mobile?).and_return(true)
        get(:filtered_index, controller_params(status: 1, user_type: 1))
        assert_response(200))
      ensure

      end
    end
    it "update state error" do
      br = create_br
      allow_any_instance_of(ApplicationRecord).to(receive(:save).and_return(false))
      post(:update_state, controller_params(id: br.id, state: true))
      assert_response(500)
      assert_includes(response.body, "something went wrong")
    end
    it "create with error" do
      allow_any_instance_of(ApplicationRecord).to(receive(:save).and_return(false))
      post(:create, construct_params(business_rule_params))
      assert_response(500)
      assert_includes(response.body, "something went wrong")
    end
    it "featureless account" do
      begin
        (allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:business_rules_enabled?).once
        post(:create, construct_params(business_rule_params))
        assert_response(403))
      ensure

      end
    end
    it "business rules for business agent" do
      begin
        (allow_any_instance_of(Account).to receive(:business_agent_type_addon?).and_return(true)
        allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
        allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(true)
        post(:create, construct_params(business_rule_params))
        assert_response(403))
      ensure

      end
    end
    it "filtered index empty" do
      begin
        (allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(false)
        expect_any_instance_of(Account).to receive(:business_rules_enabled?).once
        allow_any_instance_of(Itil::ChangeBusinessRulesController).to receive(:is_native_mobile?).and_return(true)
        get(:filtered_index, controller_params(status: 1, user_type: 1))
        assert_response(200))
      ensure

      end
    end
    it "filter comp" do
      get(:filter_component_source_data, controller_params(modules: (%w[change current_user current_entity])))
      assert_includes(response.body, "current_user")
      assert_response(200)
    end
    it "br change with feature disable" do
      begin
        (allow_any_instance_of(Account).to receive(:itil_enabled?).and_return(false)
        expect_any_instance_of(Account).to receive(:itil_enabled?).once
        post(:create, construct_params(business_rule_params))
        assert_response(403))
      ensure

      end
    end

    it 'filter comp with business_agent_restriction' do
      begin
        allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
        parameters = controller_params(modules: (%w[change current_user current_entity]))
        get :filter_component_source_data, params: parameters[:params]
        assert_response(200)
            end
    end

    private

    def business_rule
      (BusinessRule.last or create_br)
    end
    def create_br(params = {})
      business_rule = Account.current.business_rules.new
      business_rule.name = Faker::Lorem.words(number: 10).join(" ")
      business_rule.description = Faker::Lorem.paragraph
      business_rule.module_type = ::BusinessRules::Constants::MODULE_TYPE[:change]
      business_rule.user_type = ::BusinessRules::Constants::USER_TYPE[:agent]
      business_rule.form_type = ::BusinessRules::Constants::FORM_TYPE[:new_form]
      business_rule.rule_data = { condition_data: ({ any: nil }), action_data: ({ action: nil }) }
      business_rule.state = ::BusinessRules::Constants::STATE[:draft]
      business_rule.flags = 1
      business_rule.rule_type = ::BusinessRules::Constants::RULE_TYPE[:client_side]
      business_rule.position = (Account.current.business_rules.maximum(:position).to_i + 1)
      business_rule.save
      business_rule
    end
    def business_rule_params(options = {})
      { name: options.fetch(:name, Faker::Lorem.words(number: 10).join(" ")), description: options.fetch(:description, Faker::Lorem.paragraph), module_type: "change", user_type: options.fetch(:user_type, "agent"), form_type: options.fetch(:form_type, "new_form"), is_reversible: options.fetch(:is_reversible, true), is_validation: options.fetch(:is_validation, false), condition_data: options.fetch(:condition_data, any: nil), action_data: options.fetch(:action_data, action: nil), state: options.fetch(:state, "draft"), rule_type: options.fetch(:rule_type, "client_side") }
    end
  end
end
