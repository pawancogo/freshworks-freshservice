# frozen_string_literal: false

require 'spec_helper'

RSpec.describe Itil::BusinessRulesController do
  include TicketHelper
  include Admin::BusinessRulesHelper
  include BusinessRules::FilterComponentHelper
  include SupportHelper
  include BusinessRules::Helper::TicketParamsHelper
  include Ticket::TicketFieldsSpecHelper
  include Itil::BoLegoHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include Catalog::ItemHelper

  setup :activate_authlogic

  describe 'BusinessRule Creation' do
    before_all do
      @account.make_current
      @account.features.business_rules.create
      @account.business_rules.destroy_all
      rule1_data = {'action_data': {'action': [{'name': ['status'], 'property': 'enable'}]}, 'condition_data': {'any': [{'name': 'priority', 'value': '2', 'operator': 'is', 'evaluate_on': 'ticket'}]}}
      rule2_data = {'action_data': {'action': nil}, 'condition_data': {'any': [{'name': 'priority', 'value': '2', 'operator': 'is', 'evaluate_on': 'ticket'}]}}
      business_rule1 = FactoryBot.build(:business_rule, rule_data: rule1_data, flags: 1)
      business_rule2 = FactoryBot.build(:business_rule, rule_data: rule2_data, flags: 2)
      business_rule3 = FactoryBot.build(:business_rule, rule_data: rule2_data, flags: 3)
      business_rule1.save(validate: false)
      business_rule2.save(validate: false)
      business_rule3.save(validate: false)
    end

    before(:each) do
      login_admin
    end

    it 'should return contact fields and values' do
      user_details = contact_details(User.current)
      expect(user_details['email']).to be_truthy
      expect(user_details['department_ids']).to be_an_instance_of(Array)
      expect(user_details['role_ids']).to be_an_instance_of(Array)
      expect(user_details['group_ids']).to be_an_instance_of(Array)
    end

    it 'should fetch form & user specific business rules' do
      rules_filters = {form_type: :new, user_type: :new, module_type: :ticket, rule_type: :client_side}
      business_rules = fetch_rules(rules_filters)
      br_show_hide_fields = show_hide_fields(business_rules)
      expect(business_rules).to be_an_instance_of(Array)
      expect(br_show_hide_fields).to be_an_instance_of(Set)
    end

    it 'should initialize business rules' do
      form_type = :edit_form
      user_type = :agent
      init_business_rules(form_type, user_type)
      expect([true, false, nil]).to include(@has_business_rules)
    end

    it 'should fetch business rules for initializing ui validator' do
      rules_filters = {form_type: :new_form, user_type: :requester}
      @current_entity = @account.tickets.first
      ticket_fields = @account.ticket_fields
      validator_options = fetch_business_rules_options(ticket_fields, rules_filters)
      expect(validator_options.key?(:currentUserData)).to be_truthy
      expect(validator_options.key?(:fieldStates)).to be_truthy
      expect(validator_options.key?(:currentTicket)).to be_truthy
    end

    it 'should fetch change business rules for initializing UI Validator' do
      rules_filters = { form_type: :new_form, user_type: :requester }
      @current_entity = @account.itil_changes.first
      ticket_fields = @account.change_fields
      validator_options = fetch_business_rules_options(ticket_fields, rules_filters)
      expect(validator_options.key?(:currentUserData)).to be_truthy
      expect(validator_options.key?(:fieldStates)).to be_truthy
      expect(validator_options.key?(:currentTicket)).to be_truthy
    end

    it 'should show a business rules' do
      lookup_field = create_ticket_lookup_field
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      bs_name = Faker::Lorem.words(number: 10).join(' ')
      rule_data = {'action_data': {'action': [{'name': ['source'], 'property': 'show'}]}, 'condition_data': {'all': [{'name': "#{lookup_field.prefered_ff_col}", 'value': [@agent.id.to_s], 'getter': 'lookup_field', 'operator': 'includes', 'evaluate_on': 'ticket'}]}}
      create_ticket_business_rule({rule_data: rule_data, position: Account.current.business_rules.where(state: 3, module_type: 1).count + 1, name: bs_name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
      business_rule = Account.current.business_rules.where(name: bs_name)
      @item = business_rule.first
      result = load_meta_data
      expect(result[:workspace_id]).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      @item.destroy
    end

    it 'should show a business rules in ESM' do
      lookup_field = create_ticket_lookup_field
      bs_name = Faker::Lorem.words(number: 10).join(' ')
      workspace_id = rand(1..10)
      rule_data = {'action_data': {'action': [{'name': ['source'], 'property': 'show'}]}, 'condition_data': {'all': [{'name': "#{lookup_field.prefered_ff_col}", 'value': [@agent.id.to_s], 'getter': 'lookup_field', 'operator': 'includes', 'evaluate_on': 'ticket'}]}}
      create_ticket_business_rule({rule_data: rule_data, position: Account.current.business_rules.where(state: 3, module_type: 1).count + 1, name: bs_name, workspace_id: workspace_id})
      business_rule = Account.current.business_rules.where(name: bs_name)
      @item = business_rule.first

      result = load_meta_data
      expect(result[:workspace_id]).to eq(workspace_id)
      @item.destroy
    end

    it 'should fetch business rules for initializing ui validator for edit form' do
      rules_filters = {form_type: :edit_form, user_type: :requester}
      @current_entity = @account.tickets.first
      ticket_fields = @account.ticket_fields
      validator_options = fetch_business_rules_options(ticket_fields, rules_filters)
      expect(validator_options.key?(:currentUserData)).to be_truthy
      expect(validator_options.key?(:fieldStates)).to be_truthy
      expect(validator_options.key?(:currentTicket)).to be_truthy
    end

    it 'should initialize business rules - with required while closing field' do
      form_type = :edit_form
      user_type = :agent
      Account.current.ticket_fields.custom_fields.destroy_all
      cus_tkt_field = create_custom_field_ticket('custom_text', :text)
      cus_tkt_field.required_for_closure = true
      cus_tkt_field.save!
      Account.current.clear_ticket_fields_from_cache
      init_business_rules(form_type, user_type)
      expect([true, false, nil]).to include(@has_business_rules)
      Account.current.ticket_fields.custom_fields.destroy_all
    end

    it 'should return the tag values from API/Form' do
      tag_param = Faker::Lorem.sentence(word_count: 4)
      ticket = Helpdesk::Ticket.last
      tags_value = BusinessRules::Executor::Base.new(ticket, {}, {}, 'helpdesk_ticket', false, false).send(:tags_value, tag_param)
      expect(tags_value).to be_eql(tag_param)
    end

    it 'should return the tag values from API/Form - ESM Enabled' do
      primary_workspace = Account.current.workspaces.primary_workspace

      allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(primary_workspace)
      tag_param = Faker::Lorem.sentence(word_count: 4)
      ticket = Helpdesk::Ticket.last

      tags_value = BusinessRules::Executor::Base.new(ticket, {}, {}, 'helpdesk_ticket', false, false).send(:tags_value, tag_param)
      expect(tags_value).to be_eql(tag_param)
    ensure

    end

    it 'should return compute_disabled_values' do
      ticket = Helpdesk::Ticket.last
      tags = ticket.tags.new({name: 'test_br_#{Time.now.utc.to_i}'})
      tags.save
      saved_value_case = BusinessRules::Executor::Ticket.new(ticket, {}, {}, 'helpdesk_ticket', false, false).send(:compute_disabled_values, ticket.tags, [Faker::Lorem.sentence(word_count: 3)], 'tags')
      expect(saved_value_case.class).to be_eql(Array)
      assoc_case = BusinessRules::Executor::Ticket.new(ticket, {}, {}, 'helpdesk_ticket', false, false).send(:compute_disabled_values, ticket.tags, ticket.tags, 'tags')
      expect(assoc_case.class).to be_eql(Array)
      compute_tags_value = BusinessRules::Executor::Ticket.new(ticket, {}, {}, 'helpdesk_ticket', false, false).send(:compute_disabled_values, [Faker::Lorem.sentence(word_count: 3)], ticket.tags, 'tags')
      expect(compute_tags_value.class).to be_eql(Array)
      compute_asset_values = BusinessRules::Executor::Ticket.new(ticket, {}, {}, 'helpdesk_ticket', false, false).send(:compute_disabled_values, Random.rand(999), Random.rand(999), 'config_item_ids')
      expect(compute_asset_values.class).to be_eql(Array)
    end

    it 'should return blank_value? case' do
      ticket = Helpdesk::Ticket.last
      Account.current.features.cmdb.destroy
      empty_asset_value = BusinessRules::Executor::Ticket.new(ticket, {}, {}, 'helpdesk_ticket', false, false).send(:blank_value?, {}, 'config_item_ids', 'test')
      expect(empty_asset_value).to be_eql(true)
      Account.current.features.cmdb.create
      # support portal case for tags
      tag_support_portal = BusinessRules::Executor::Ticket.new(ticket, {}, {'controller' => 'support/tickets'}, 'helpdesk_ticket', false, false).send(:blank_value?, {}, 'tags', 'test')
      expect(tag_support_portal).to be_eql(true)
      tag_empty_value = BusinessRules::Executor::Ticket.new(ticket, {}, {}, 'helpdesk_ticket', false, false).send(:blank_value?, {}, 'tags', [])
      expect(tag_empty_value).to be_eql(true)
    end

    it 'BusinessRulesMethods#business_rules_scoper should filter by workspace' do

      test_instance = Object.new.extend(Support::Tickets::BusinessRulesMethods)
      allow(test_instance).to receive(:current_account).and_return(@account)
      res = test_instance.safe_send(:business_rules_scoper, :ticket, 'edit_form', workspace_id: 2)

      expect(res).to be_truthy
    end
  end

  context 'BR with ticket custom object field' do

    before do
      @test_bo = create_test_bo.first
      @account.enable_ticket_custom_lookup!
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
    end

    after do
      @test_bo.destroy
      @account.clear_ticket_custom_lookup!
    end

    it 'should create br with v2 ticket custom object lookup condition' do
      lookup_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      lookup_value = record_stub.data[0].data[:bo_display_id]
      condtion_data = {'any': [{'name': lookup_field.prefered_ff_col, 'value': lookup_value, 'getter': 'lookup_field', 'operator': 'includes', 'field_type': 'custom_lookup_bigint', 'data_source': "bo_#{@test_bo.id}", 'evaluate_on': 'ticket'}]}
      bs_name = Faker::Lorem.words(number: 10).join(' ')
      rule_data = {'action_data': {'action': [{'name': ['source'], 'property': 'show'}]}, 'condition_data': condtion_data }
      create_ticket_business_rule({rule_data: rule_data, position: Account.current.business_rules.where(state: 3, module_type: 1).count + 1, name: bs_name, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
      business_rule = Account.current.business_rules.where(name: bs_name)
      @item = business_rule.first
      result = load_meta_data
      expect(result[:workspace_id]).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      @item.destroy
    end

  end

  describe 'BusinessRule Sanitize' do
    before_all do
      @account = @account.make_current
      ActsAsTenant.current_tenant = @account
      @html_txt = '<button onclick="myFunction()">BOM</button>'\
        '<script>'\
        'function myFunction() {'\
        '  alert("Hello! I am an alert box!");'\
        '}'\
        '</script>'
    end

    it 'BusinessRuleCreation should sanitize the name and description' do
      business_rule = create_ticket_business_rule({
        name: @html_txt,
        description: @html_txt,
        rule_data: {
          condition_data: {
            any: [
              {
                name: 'priority',
                value: '2',
                operator: 'is',
                evaluate_on: 'ticket'
              }
            ]
          },
          action_data: {
            action: [{
              name: ['status'],
              property: 'show'
            }]
          }
        }
      });
      business_rule.reload
      expect(business_rule.name).not_to include('script')
      expect(business_rule.description).not_to include('script')
      business_rule.destroy!
    end
  end

  context 'Business rules Limit' do
    before_all do
      @global_ws =  Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      @primary_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      @new_workspace = create_workspace({})
      BusinessRule.delete_all
    end

    it 'should validate the limit when the limit is reached in local only' do
      BusinessRule.delete_all

      allow_any_instance_of(BusinessRule).to receive(:max_limit).and_return(10)
      allow(Workspace).to receive(:current).and_return(@primary_ws)
      10.times { create_ticket_business_rule({ workspace_id: @primary_ws.display_id }) }
      expect { create_ticket_business_rule({ workspace_id: @primary_ws.display_id }) }.to raise_error(ActiveRecord::RecordInvalid)
      allow(Workspace).to receive(:current).and_return(@global_ws)
      expect { create_ticket_business_rule({ workspace_id: @global_ws.display_id }) }.to raise_error(ActiveRecord::RecordInvalid)
    ensure
      BusinessRule.delete_all
    end

    it 'should validate the limit when the limit is reached in service item' do
      BusinessRule.delete_all
      category = create_service_category
      service_item = create_service_item(category.id)
      BaseRedis.set_key(Redis::RedisKeys::BUSINESS_RULES_MAX_SR_LIMIT % {account_id: Account.current.id, item_id: service_item.id}, 2)
      2.times { create_sr_business_rule({ workspace_id: service_item.workspace_id, item_id: service_item.id }) }
      expect { create_sr_business_rule({ workspace_id: service_item.workspace_id, item_id: service_item.id }) }.to raise_error(ActiveRecord::RecordInvalid)
    ensure
      BusinessRule.delete_all
    end

    it 'should validate the limit when the limit is reached in global only' do
      BusinessRule.delete_all

      allow_any_instance_of(BusinessRule).to receive(:max_limit).and_return(10)
      allow(Workspace).to receive(:current).and_return(@global_ws)
      10.times { create_ticket_business_rule({ workspace_id: @global_ws.display_id }) }
      expect { create_ticket_business_rule({ workspace_id: @global_ws.display_id }) }.to raise_error(ActiveRecord::RecordInvalid)
      allow(Workspace).to receive(:current).and_return(@primary_ws)
      expect { create_ticket_business_rule({ workspace_id: @primary_ws.display_id }) }.to raise_error(ActiveRecord::RecordInvalid)
    ensure
      BusinessRule.delete_all
    end

    it 'should validate the limit when the limit is reached in global + local only' do
      BusinessRule.delete_all

      allow_any_instance_of(BusinessRule).to receive(:max_limit).and_return(10)
      allow(Workspace).to receive(:current).and_return(@global_ws)
      5.times { create_ticket_business_rule({ workspace_id: @global_ws.display_id }) }
      allow(Workspace).to receive(:current).and_return(@primary_ws)
      5.times { create_ticket_business_rule({ workspace_id: @primary_ws.display_id }) }
      expect { create_ticket_business_rule({ workspace_id: @primary_ws.display_id }) }.to raise_error(ActiveRecord::RecordInvalid)
      allow(Workspace).to receive(:current).and_return(@global_ws)
      expect { create_ticket_business_rule({ workspace_id: @global_ws.display_id }) }.to raise_error(ActiveRecord::RecordInvalid)
    ensure
      BusinessRule.delete_all
    end

    it 'should validate the limit when the limit is reached in global + local only with 3rd workspace' do
      BusinessRule.delete_all

      allow_any_instance_of(BusinessRule).to receive(:max_limit).and_return(10)
      allow(Workspace).to receive(:current).and_return(@primary_ws)
      9.times { create_ticket_business_rule({ workspace_id: @primary_ws.display_id }) }
      allow(Workspace).to receive(:current).and_return(@new_workspace)
      1.times { create_ticket_business_rule({ workspace_id: @new_workspace.display_id }) }
      allow(Workspace).to receive(:current).and_return(@global_ws)
      create_ticket_business_rule({ workspace_id: @global_ws.display_id })
      expect { create_ticket_business_rule({ workspace_id: @global_ws.display_id }) }.to raise_error(ActiveRecord::RecordInvalid)
    ensure
      BusinessRule.delete_all
    end
  end

  private

  def create_ticket_business_rule(option_params = {})
    business_rule = @account.business_rules.build(
      name: option_params[:name] || Faker::Lorem.words(number: 10).join(' '),
      description: option_params[:name] || Faker::Lorem.paragraph,
      module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
      user_type: BusinessRules::Constants::USER_TYPE[:both],
      form_type: BusinessRules::Constants::FORM_TYPE[:both],
      state: BusinessRules::Constants::STATE[:active],
      rule_type: BusinessRules::Constants::RULE_TYPE[:client_side],
      flags: BusinessRules::Constants::FLAGS[:is_reversible],
      rule_data: option_params[:rule_data] || { action_data: { action: [{ name: ['impact'], property: 'mandate' }] }, condition_data: { all: nil } },
    )
    business_rule.position = option_params[:position] || 1
    business_rule.workspace_id = option_params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    business_rule.save!
    business_rule.reload
    business_rule
  end

  def create_sr_business_rule(option_params = {})
    business_rule = @account.business_rules.build(
      name: option_params[:name] || Faker::Lorem.words(number: 10).join(' '),
      description: option_params[:name] || Faker::Lorem.paragraph,
      module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
      user_type: BusinessRules::Constants::USER_TYPE[:both],
      form_type: BusinessRules::Constants::FORM_TYPE[:both],
      state: BusinessRules::Constants::STATE[:active],
      rule_type: BusinessRules::Constants::RULE_TYPE[:client_side],
      flags: BusinessRules::Constants::FLAGS[:is_reversible],
      rule_data: option_params[:rule_data] || { action_data: { action: [{ name: ['impact'], property: 'mandate' }] }, condition_data: { all: nil } },
    )
    business_rule.item_id = option_params[:item_id] || nil
    business_rule.position = option_params[:position] || 1
    business_rule.workspace_id = option_params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    business_rule.save!
    business_rule.reload
    business_rule
  end
end
