# frozen_string_literal: true
require 'spec_helper'

RSpec.describe BusinessRules::ExecControllerMethods do
  include TicketHelper
  include AccountHelper
  include Catalog::ItemHelper

  let(:mock_executor_instance) { Object.new.extend(BusinessRules::ExecControllerMethods) }
  let(:current_account) { Account.current }

  context ':validate business rules checks' do
    it 'instance variable @br_valid_ticket if set to false should not execute BR rules' do
      rule_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'any': [{'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket'}]}}
      business_rule = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule_data, flags: 0)
      business_rule.save(validate: false)
      user_type = :agent
      form_type = :edit_form
      ticket = create_ticket({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN})
      ticket.save(validate: false)
      parameters = ActionController::Parameters.new(
        {
          "status" => 5,
          "version" => "private",
          "format" => "json",
          "controller" => "ticket/tickets",
          "action" => "update",
          "id" => "#{ticket.id}",
          "ticket" => ActionController::Parameters.new({ "status" => 5 }).permit!,
          "br_validation_excludes" => nil
        }
      )
      mock_executor_instance.instance_variable_set(:@br_valid_ticket, false)
      mock_executor_instance.validate_business_rules(user_type, form_type, parameters, "ticket", ticket)
      expect(mock_executor_instance.instance_variable_get(:@br_valid_ticket)).to eq(false)
    ensure
      business_rule.destroy
      ticket.destroy
    end

    it 'instance variable @br_valid_ticket should be set to true for enterprise plan accounts' do
      Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
      allow_any_instance_of(Helpdesk::Ticket).to receive(:destroy).and_return(true)
      rule_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'any': [{'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket'}]}}
      business_rule = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule_data, flags: 0)
      business_rule.save(validate: false)
      user_type = :agent
      form_type = :edit_form
      ticket = create_ticket({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN})
      ticket.save(validate: false)
      parameters = ActionController::Parameters.new(
        {
          "status" => 5,
          "version" => "private",
          "format" => "json",
          "controller" => "ticket/tickets",
          "action" => "update",
          "id" => "#{ticket.id}",
          "ticket" => ActionController::Parameters.new({ "status" => 5 }).permit!,
          "br_validation_excludes" => nil
        }
      )
      mock_executor_instance.validate_business_rules(user_type, form_type, parameters, "ticket", ticket)
      expect(mock_executor_instance.instance_variable_get(:@br_valid_ticket)).to eq(true)
    ensure
      business_rule.destroy if business_rule&.persisted?
      ticket.destroy
    end

    it 'instance variable @br_valid_ticket should be set to false for starter plan accounts' do
      rule_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'any': [{'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket'}]}}
      business_rule = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule_data, flags: 0)
      business_rule.save(validate: false)
      user_type = :agent
      form_type = :edit_form
      ticket = create_ticket({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN})
      ticket.save(validate: false)
      parameters = ActionController::Parameters.new(
        {
          "status" => 5,
          "version" => "private",
          "format" => "json",
          "controller" => "ticket/tickets",
          "action" => "update",
          "id" => "#{ticket.id}",
          "ticket" => ActionController::Parameters.new({ "status" => 5 }).permit!,
          "br_validation_excludes" => nil
        }
      )
      starter_subscription = Subscription.where(subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter]).first_or_create
      Features::Feature.where(account_id: current_account.id, type: 'BusinessRulesFeature')&.first&.delete
      current_account.subscription.delete
      current_account.subscription = starter_subscription
      current_account.subscription.sneaky_save_and_clear_cache
      current_account.save(validate: false)
      current_account.reset_feature_from_cache_variable
      current_account.instance_variable_set(:@business_rules_enabled, nil)
      mock_executor_instance.validate_business_rules(user_type, form_type, parameters, "ticket", ticket)
      expect(mock_executor_instance.instance_variable_get(:@br_valid_ticket)).to eq(false)
    ensure
      current_account.subscription.delete
      enterprise_subscription = Subscription.where(subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]).first_or_create
      current_account.subscription = enterprise_subscription
      Features::Feature.upsert_all([{ account_id: current_account.id, type: 'BusinessRulesFeature' }])
      current_account.subscription.sneaky_save_and_clear_cache
      current_account.save(validate: false)
      current_account.reset_feature_from_cache_variable
      business_rule.destroy
      ticket.destroy
    end

    it 'bundle service request @br_valid_service_request evaluate to true when business rules are present for atleast one item' do
      Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
      allow_any_instance_of(Object).to receive(:destroy).and_return(true)
      category = create_service_category
      service_item = create_multi_select_bundle_item(category.id)
      business_rule = Account.current.business_rules.new
      business_rule.item_id = service_item.id
      business_rule.name = Faker::Lorem.words(number: 10).join(" ")
      business_rule.description = Faker::Lorem.paragraph
      business_rule.module_type = ::BusinessRules::Constants::MODULE_TYPE[:service_request]
      business_rule.user_type = ::BusinessRules::Constants::USER_TYPE[:agent]
      business_rule.form_type = ::BusinessRules::Constants::FORM_TYPE[:new_form]
      business_rule.rule_data = { condition_data: ({ any: nil }), action_data: ({ action: nil }) }
      business_rule.state = ::BusinessRules::Constants::STATE[:active]
      business_rule.flags = 1
      business_rule.rule_type = ::BusinessRules::Constants::RULE_TYPE[:both]
      business_rule.position = (current_account.business_rules.maximum(:position).to_i + 1)
      business_rule.tap(&:save)
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, service_item.id, 1)
      user_type = :agent
      form_type = :new_form
      parameters = ActionController::Parameters.new()
      mock_executor_instance.validate_business_rules(user_type, form_type, parameters, "service_request", service_request, false, nil, { context: :catalog_item })
      expect(mock_executor_instance.instance_variable_get(:@br_valid_service_request)).to eq(true)
    ensure
      business_rule.destroy if business_rule&.persisted?
      category.destroy if category&.persisted?
      service_item.destroy if service_item&.persisted?
      service_request.destroy if service_request&.persisted?
      requested_item.destroy if requested_item&.persisted?
    end

    it 'bundle service request @br_valid_service_request evaluate to false when no business rules are available' do
      category = create_service_category
      service_item = create_multi_select_bundle_item(category.id)
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, service_item.id, 1)
      user_type = :agent
      form_type = :new_form
      parameters = ActionController::Parameters.new()
      mock_executor_instance.validate_business_rules(user_type, form_type, parameters, "service_request", service_request, false, nil, { context: :catalog_item })
      expect(mock_executor_instance.instance_variable_get(:@br_valid_service_request)).to eq(false)
    ensure
      category.destroy
      service_item.destroy
      service_request.destroy
      requested_item.destroy
    end

    describe 'business rules execution in bulk APIs' do
      before do
        @ticket = create_ticket({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN})
        @ticket.save(validate: false)
        @parameters = ActionController::Parameters.new(
          {
            "status" => 5,
            "version" => "private",
            "format" => "json",
            "controller" => "ticket/tickets",
            "action" => "update",
            "id" => "#{@ticket.id}",
            "ticket" => ActionController::Parameters.new({ "status" => 5 }).permit!,
            "br_validation_excludes" => nil
          }
        )
      end
      after do
        @ticket.destroy
      end
      it 'skips business rules when partner_migration flag is set' do
        Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
        rule_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'any': [{'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket'}]}}
        business_rule = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule_data, flags: 0)
        business_rule.save(validate: false)
        user_type = :agent
        form_type = :edit_form
        ::Current::PartnerMigration.enable_partner_migration!

        mock_executor_instance.validate_business_rules(user_type, form_type, @parameters, "ticket", @ticket)
        expect(mock_executor_instance.instance_variable_get(:@executor)).to be_nil
      ensure
        business_rule.destroy if business_rule&.persisted?
      end

      it 'processes business rules when partner_migration flag is not set' do
        Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
        rule_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'any': [{'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket'}]}}
        business_rule = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule_data, flags: 0)
        business_rule.save(validate: false)
        user_type = :agent
        form_type = :edit_form
        ::Current::PartnerMigration.disable_partner_migration!

        mock_executor_instance.validate_business_rules(user_type, form_type, @parameters, "ticket", @ticket)
        expect(mock_executor_instance.instance_variable_get(:@executor)).to be_present
      ensure
        business_rule.destroy if business_rule&.persisted?
      end
    end
  end
end
