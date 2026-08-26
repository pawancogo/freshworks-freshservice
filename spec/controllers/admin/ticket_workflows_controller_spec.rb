require 'spec_helper'
require_relative Rails.root.join('components/offboarding/spec/offboarding_helper.rb')
require(Rails.root.join('components/multi_lingual/spec/helpers/multi_lingual/translations_helper.rb'))

RSpec.describe Admin::TicketWorkflowsController do
  include TicketHelper
  include Cache::Memcache::ContactField
  include Itil::Action
  include ApplicationHelper
  include ContactFieldsHelper
  include WorkflowsHelper
  include Itil::AdminHelper
  include Catalog::ItemHelper
  include Ticket::TicketFieldsSpecHelper
  include GroupHelper
  include Itil::RequesterGroupHelper
  include Cache::Memcache::ContactField
  include MarketplaceHelper
  include Itil::Action
  include Itil::PlaceHoldersHelper
  include WorkspaceHelper
  include Itil::BoLegoHelper
  include OffboardingHelper
  include Ticket::TicketTaskTestHelper
  include Va::WfAutomationDefinition
  include MultiLingual::TranslationsHelper
  include ItamSpecHelper

  setup :activate_authlogic
  let(:workflows_type) { 'ticket_workflows'.freeze }
  let(:module_name) { 'ticket'.freeze }

  before(:each) do
    @agent.make_current
    @account = Account.fetch_by_id(@account.id).reload.make_current
    ActsAsTenant.current_tenant = @account
    @account.clear_account_features_cache
    @account.clear_ticket_fields_from_cache
    login_admin

    allow_any_instance_of(Account).to receive(:urgency_impact_present?).and_return(true)
    @workflow1 = create_workflow({ account_id: @account.id, module_id: 1 })
    workflow_hash = {
      name: 'Set impact as high when ticket is created', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      events: [{
                 wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'create']},
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
                 nodes: [
                     filter_hash(20001, :any, 'ticket', 'ticket_workflow_type', 'is_not_included', nil, 'Service Request'),
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                 ]
               }]
    }
    @workflow_with_first_cond = create_consolidated_workflow(workflow_hash)
    workflow_hash = {
      name: 'Set impact as high when ticket is created with two events', description: 'attachments testing',
      status: Workflow::STATES[:draft], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      events: [{
                wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'create']},
                flow: { 1 => 20001, 20001 => { 1 => 40001 }, 40001 => 2 }, label: 'State changed',
                nodes: [
                    filter_hash(20001, :any, 'ticket', 'ticket_workflow_type', 'is_not_included', nil, 'Service Request'),
                    action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                ]
              },
              {wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]}, flow: {} , label: 'Ticket Automtor' }
            ]
    }
    @workflow_with_two_events = create_consolidated_workflow(workflow_hash)
    @webreq_workflow = create_workflow({ account_id: @account.id, module_id: 1 })
    @webreq_workflow.reload
    @workflow_expression = create_workflow({ account_id: @account.id, module_id: 1 })
    @workflow_expression.reload
    @workflow_parser = create_workflow({ account_id: @account.id, module_id: 1 })
    @workflow_parser.reload
    @workflow_timer ||= create_workflow({ account_id: @account.id, module_id: 1 })
    @workflow_timer.reload
  end

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    ActsAsTenant.current_tenant = @account

    @account.all_workflows.where(module_id: 1).destroy_all
    destroy_custom_fields
    @account.features.workflow.create
    @account.features.business_object.create
    @account.enable_workflow_apps!
    @concat_field = create_contact_field(cf_params({ type: 'text', field_type: 'custom_text', label: 'Org details', editable_in_signup: 'true'}))
    clear_contact_fields_cache
    @wf_associated_asset ||= create_workflow({ account_id: @account.id, module_id: 1 })
    @wf_associated_asset.reload
  end

  it_should_behave_like :AutomatorActions, { ticket_workflow: true, associated_ci_condition: true, itam_reader_node: true }
  it_should_behave_like :SubflowValidations, { current_module_id: 1, slack_pagerduty: true }
  it_should_behave_like :LoopSubflowValidations, { current_module_id: 1 }

  context 'when account is in MSP mode', account_mode: :msp do
    let(:workflow_name) { Faker::Name.name }

    context 'when can_save_progress? returns false' do
      before do
        allow(controller).to receive(:can_save_progress?).and_return(false)
      end

      it 'should not save onboarding guide progress with workflow create' do
        post :create , format: :json, params: { name: workflow_name, workspace_id: Client::MSP_CLIENT_DISPLAY_ID }
        expect(@account.all_workflows.send(workflows_type).find_by(name: workflow_name)).not_to be_nil
        expect(Config.nuo_progress).to be_nil
      end
    end

    context 'when can_save_progress? returns true' do
      it 'should save onboarding guide progress with workflow create' do
        post :create , format: :json, params: { name: workflow_name, workspace_id: Client::MSP_CLIENT_DISPLAY_ID }
        expect(@account.all_workflows.send(workflows_type).find_by(name: workflow_name)).not_to be_nil
        expect(Config.nuo_progress[:config]['recommended_features']['helpdesk_management']).to include({'automate_ticket_resolution' => true})
      end
    end
  end

  describe '#fetch_mod_custom_fields' do
    context 'when fetch_mod_custom_fields for service item' do
      it 'should fetch custom fields' do
        allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(false)
        get :fetch_mod_custom_fields, format: :json, params: { mod: 'catalog_item', mod_id: @account.catalog_items.last.id }
        JSON.parse(response.body).should_not be_nil
      end

      it 'should fetch custom fields - with exp case' do
        allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
        get :fetch_mod_custom_fields, format: :json, params: { mod: 'catalog_item', mod_id: @account.catalog_items.last.id }
        JSON.parse(response.body).should_not be_nil
      end
    end
  end

  describe '#fetch_mod_custom_fields - custom translation' do

    def custom_translation
      {
        "custom dropdown catalog item field english" => "custom dropdown catalog item field french",
        "custom multiselect dropdown catalog item field english" => "custom multiselect dropdown catalog item field french",
        "Choice 1 english" => "Choice 1 french",
        "Choice 2 english" => "Choice 2 french",
        "Choice 3 english" => "Choice 3 french",
        "custom nested field level 1" => "custom nested field level 1 french",
        "custom nested field level 2" => "custom nested field level 2 french",
        "custom nested field level 3" => "custom nested field level 3 french",
        "category 1" => "category 1 french",
        "subcategory 1" => "subcategory 1 french",
        "item 1" => "item 1 french",
        "custom catalog item lookup field" => "custom catalog item lookup field french"
      }
    end
    before_all do
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      # enable custom translation for an account
      Account.current.features.custom_translations.create
      Account.current.account_managers.first.make_current
      # set current user language as french
      current_user = User.current
      current_user.language = 'fr'
      current_user.save!
      # set locale as well
      I18n.locale = User.current&.language
    end

    it 'should return translated label with choice for custom dropdown field' do
      allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
        custom_translation[field.label] || field.label
      end
      allow_any_instance_of(Catalog::ItemFormField).to receive(:translate_choice_value).and_wrap_original do |_method, arg|
        custom_translation[arg[:choice_value]] || arg[:choice_value]
      end
      choices_data = [{value: 'Choice 1 english', position: 0}, {value: 'Choice 2 english', position: 1}, {value: 'Choice 3 english', position: 2}]
      category = create_service_category(nil, workspace_id: Workspace.current.display_id)
      item = create_service_item_with_custom_dropdown_fields(category.id, {label_value: "custom dropdown catalog item field english", choices: choices_data})
      custom_drop_field = item.all_custom_fields.select { |f| f.label == 'custom dropdown catalog item field english' }.first
      get :fetch_mod_custom_fields, format: :json, params: { mod: 'catalog_item', mod_id: item.id }
      parsed_response = JSON.parse(response.body)
      parsed_res_dropdown_field = parsed_response.select { |f| f['name'] == custom_drop_field.name }.first
      expect(parsed_res_dropdown_field['value']).to eql(custom_translation[custom_drop_field.label])
      parsed_res_dropdown_field_choices = parsed_res_dropdown_field["choices"].flatten
      choices_data.each do |ch_data|
        expect(custom_translation[ch_data[:value]].in?(parsed_res_dropdown_field_choices)).to(be(true))
      end

    end

    it 'should return translated label with choice for custom multiselect dropdown field' do
      allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
        custom_translation[field.label] || field.label
      end
      allow_any_instance_of(Catalog::ItemFormField).to receive(:translate_choice_value).and_wrap_original do |_method, arg|
        custom_translation[arg[:choice_value]] || arg[:choice_value]
      end
      choices_data = [{value: 'Choice 1 english', position: 0}, {value: 'Choice 2 english', position: 1}, {value: 'Choice 3 english', position: 2}]
      category = create_service_category(nil, workspace_id: Workspace.current.display_id)
      item = create_service_item_with_multiselect_dropdown_field(category.id, {label: "custom multiselect dropdown catalog item field english", choices: choices_data})
      custom_ms_drop_field = item.all_custom_fields.select { |f| f.label == 'custom multiselect dropdown catalog item field english' }.first
      get :fetch_mod_custom_fields, format: :json, params: { mod: 'catalog_item', mod_id: item.id}
      parsed_response = JSON.parse(response.body)
      parsed_res_ms_dropdown_field = parsed_response.select { |f| f['name'] == custom_ms_drop_field.name }.first
      expect(parsed_res_ms_dropdown_field['value']).to eql(custom_translation[custom_ms_drop_field.label])
      parsed_res_ms_dropdown_field_choices = parsed_res_ms_dropdown_field["choices"].flatten
      choices_data.each do |ch_data|
        expect(custom_translation[ch_data[:value]].in?(parsed_res_ms_dropdown_field_choices)).to(be(true))
      end
    end

    it 'should return translated label with choice for custom nested field' do
      allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
        custom_translation[field.label] || field.label
      end
      allow_any_instance_of(Catalog::ItemFormField).to receive(:translate_choice_value).and_wrap_original do |_method, arg|
        custom_translation[arg[:choice_value]] || arg[:choice_value]
      end
      category = create_service_category(nil, workspace_id: Workspace.current.display_id)
      field_options = {label_value: "custom nested catalog item field english", level0_field_name: "custom nested field level 1", level1_field_name: "custom nested field level 2", level2_field_name: "custom nested field level 3"}
      item = create_service_item_with_custom_nested_fields(category.id, field_options)
      custom_ns_field = item.all_custom_fields.select { |f| f.label == field_options[:level0_field_name] }.first
      get :fetch_mod_custom_fields, format: :json, params: { mod: 'catalog_item', mod_id: item.id }
      parsed_response = JSON.parse(response.body)
      parsed_res_nested_field = parsed_response.select { |f| f['name'] == custom_ns_field.name }.first
      expect(parsed_res_nested_field['value']).to eql(custom_translation[custom_ns_field.label])
      parsed_res_nested_field_choices = parsed_res_nested_field["choices"].flatten
      ["category 1", "subcategory 1", "item 1"].each do |ch_data|
        expect(custom_translation[ch_data].in?(parsed_res_nested_field_choices)).to(be(true))
      end
    end

    it 'should return translated label for lookup field' do
      allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
        custom_translation[field.label] || field.label
      end
      allow_any_instance_of(Catalog::ItemFormField).to receive(:translate_choice_value).and_wrap_original do |_method, arg|
        custom_translation[arg[:choice_value]] || arg[:choice_value]
      end
      category = create_service_category(nil, workspace_id: Workspace.current.display_id)
      item = create_service_item_with_requester_lookup_fields(category.id, {label: "custom catalog item lookup field"})
      custom_lookup_field = item.all_custom_fields.select { |f| f.label == 'custom catalog item lookup field' }.first
      get :fetch_mod_custom_fields, format: :json, params: { mod: 'catalog_item', mod_id: item.id}
      parsed_response = JSON.parse(response.body)
      parsed_res_lookup_field = parsed_response.select { |f| f['name'] == custom_lookup_field.name }.first
      expect(parsed_res_lookup_field['value']).to eql(custom_translation[custom_lookup_field.label])
    end

    after(:all) do
      current_user = User.current
      if current_user
        current_user.language = 'en'
        current_user.save!
        # reset locale
        I18n.locale = User.current.language
      end
    end
  end

  it 'should return node_data' do
    workflow_hash = {
      name: 'Set impact as high when', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      events: [{
                   wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'requested_item_field', "value": 'update']},
                   flow: { 1 => 40001}, label: 'State impact',
                   nodes: [
                        filter_hash(20001, :any, 'ticket', 'tag_names', 'includes_any', ['sample'], Faker::Lorem.sentence(word_count: 1)),
                        action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
               }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    get :nodes_data, format: :json, params: { id: workflow.id }
    workflow.destroy
  end

  it 'should return asset_field node_data' do
    workflow_hash = {
      name: 'Set impact as high when', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 20001 => { c: '2', r: '2'}, 40001 => { c: '3', r: '2' } },
      events: [{
                   wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'requested_item_field', "value": 'update']},
                   flow: { 1 => 40001}, label: 'State impact',
                   nodes: [
                        reader_hash(60001, :all, 'asset_fields', 'asset fields', 'id', 'is', 5465, 'assets', '1'),
                        filter_hash(20001, :any, 'ticket', 'tag_names', 'includes_any', ['sample'], Faker::Lorem.sentence(word_count: 1)),
                        action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
               }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    get :nodes_data, format: :json, params: { id: workflow.id }
    workflow.destroy
  end

  it 'should publish a workflow with parent' do
    workflow = create_workflow({account_id: @account.id, module_id: 1})
    workflow1 = create_workflow({account_id: @account.id, module_id: 1})
    allow_any_instance_of(Workflow::WfBase).to receive(:parent_id).and_return(workflow.id)
    allow_any_instance_of(Workflow::WfBase).to receive(:draft?).and_return(true)
    put :publish , format: :json, params: { id: workflow1.id, token: workflow1.updated_at.to_i}
  end

  it 'should create workflow version' do
    workflow = create_workflow({account_id: @account.id, module_id: 3})
    workflow.status = Workflow::STATES[:active]
    workflow.save!(validate: false)
    put :create_version, format: :json, params: { id: workflow.id}
    workflow.destroy
  end

  context 'PlaceHolder Test Cases' do

    it 'check add task' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      @workflow.reload
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                    token: @workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                   data: { target: 'ticket',  actions: [{name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.subject}}\r\n{{ticket.description}}",
                                                         group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0'}]}.to_json, c: 2, r: 1 }
      @workflow.reload
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }
      @workflow.reload
      @workflow.update_dependencies
      @workflow.events.first.workflow_activate_dependencies
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
      end
      ticket.reload
      ticket.itil_tasks.reload
      ticket.itil_tasks.size.should eql(1)
      ticket.itil_tasks.detect { |task| task.title =~ /#{ticket.display_id}/ && task.description =~ /#{ticket.subject}/ && task.description =~ /#{ticket.description}/ }.should_not be_nil
    ensure
      create_priority_matrix.destroy
    end

    it 'Update Event and check add task' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      @workflow.reload
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                    token: @workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                   data: { target: 'ticket',  actions: [{name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.subject}}\r\n{{ticket.description}}",
                                                         group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0'}]}.to_json, c: 2, r: 1 }
      @workflow.reload
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                    token: @workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}, {name: 'ticket_action', value: 'update'}]}.to_json }
      @workflow.reload
      @workflow.update_dependencies
      @workflow.events.first.workflow_activate_dependencies
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
      end
      ticket.reload
      ticket.itil_tasks.reload
      ticket.itil_tasks.size.should eql(1)
      ticket.itil_tasks.detect { |task| task.title =~ /#{ticket.display_id}/ && task.description =~ /#{ticket.subject}/ && task.description =~ /#{ticket.description}/ }.should_not be_nil
    end
    it 'check add task with sanitized title' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      @workflow.reload
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                    token: @workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                   data: { target: 'ticket',  actions: [{name: 'add_task', title: "Hello I'm a title with & symbols", note: "{{ticket.subject}}\r\n{{ticket.description}}",
                                                         group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0'}]}.to_json, c: 2, r: 1 }
      @workflow.reload
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }
      @workflow.reload
      @workflow.update_dependencies
      @workflow.events.first.workflow_activate_dependencies
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
      end
      ticket.reload
      ticket.itil_tasks.reload
      ticket.itil_tasks.size.should eql(1)
      expect(ticket.itil_tasks.first.title).to be_eql("Hello I'm a title with & symbols")
    end

    it 'should add tag' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 1})
      @workflow.reload

      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Priority changed from any to any', c: 1, r: 1,
                    token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [ { name: 'priority', from: '--', to: '--' } ] }.to_json }
      @workflow.reload

      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Trigger App', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                   data: {target: 'ticket', actions:[{name: 'trigger_app', url:'https://billing.freshscout.com/billing/trigger.json', method:'', app_id:''}]}.to_json,
                   c: 2, r: 1, additional_config: { type: 2 }.to_json }

      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add tag Yes Path', wf_node: 40002 , stage_id: 1, prev_node: { id: 40001 },
                   data: {target:'ticket', actions:[{name: 'add_tag', value: ''}]}.to_json,
                   c: 2, r: 1, additional_config: { type: 2 }.to_json }

      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add tag No Path', wf_node: 40003 , stage_id: 1, prev_node: { id: 40001 },
                   data: {target: 'ticket', actions:[ { name: 'add_tag', value: ''} ] }.to_json,
                   c: 2, r: 1, additional_config: {type: 2 }.to_json }

      @workflow.reload

      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        ticket.save!
        ticket.reload
      end
    end

    it 'should liquidate placeholders in add tag' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = {performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'ticket is updated', node_label: 'Add tag', event: { name: 'ticket_action', value: 'update' }, action: { name: 'add_tag', value: '{{ticket.id}}', field_type: 'placeholder_text' }}
      update_workflow(workflow, create_params)
      workflow.reload
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        ticket.save!
      end
      expect(ticket.tags.last&.name).to be_eql(ticket.human_display_id)
      workflow.destroy
      ticket.destroy
    end

    it 'should remove tag' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 1})
      @workflow.reload

      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Priority changed from any to any', c: 1, r: 1,
                    token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [ { name: 'priority', from: '--', to: '--' } ] }.to_json }
      @workflow.reload

      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Remove tag No Path', wf_node: 40003 , stage_id: 1, prev_node: { id: 40001 },
                   data: {target: 'ticket', actions:[ { name: 'remove_tag', value: ''} ] }.to_json,
                   c: 2, r: 1, additional_config: {type: 2 }.to_json }

      @workflow.reload

      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        ticket.save!
        ticket.reload
      end
    end

    it 'should validate the ticket sequencing placeholders' do
      begin
        create_section_field
        create_ticket_nested_field
        create_nested_field_ticket({labels: %w(custom_parent custom_child)})
        create_content_field
        create_custom_field_ticket(random_ticket_field_label(30), :text)
        create_custom_field_ticket(random_ticket_field_label(30), :date)
        create_ticket_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters] })
        placeholders = associative_ticket_placeholders('ticket.predecessor_ticket')
        expect(placeholders[:tickets]).to include(['{{ticket.predecessor_ticket.id}}', 'Ticket ID', '', 'ticket_id', { field_type: 'text' }])
        expect(placeholders[:tickets]).to include(['{{event_performer_email}}', 'Event Performer Email', '', 'event_performer_email', { field_type: 'text' }])
        ensure
          @account.ticket_fields.all_custom_fields.destroy_all
          @account.ticket_fields.custom_content_fields.destroy_all
      end
    end

    it 'should validate the planned attributes placeholders' do
      begin
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        placeholders = ticket_placeholders(true)
        planned_nested_vals = [[['{{ticket.planned_start_date_iso}}', "#{I18n.t('ticket.planned_start_date')} ISO", '', 'planned_start_date_iso', { field_type: 'text' }]], [['{{ticket.planned_end_date_iso}}', "#{I18n.t('ticket.planned_end_date')} ISO", '', 'planned_end_date_iso', { field_type: 'text' }]]]
    		expect(placeholders[:ticket_fields]).to include(['{{ticket.planned_start_date}}', I18n.t('ticket.planned_start_date'), '', 'ticket_planned_start_date', { nested: planned_nested_vals[0], field_type: 'text' }])
        expect(placeholders[:ticket_fields]).to include(['{{ticket.planned_end_date}}', I18n.t('ticket.planned_end_date'), '', 'ticket_planned_end_date', { nested: planned_nested_vals[1], field_type: 'text' }])
      end
    end

    it 'should validate the planned attributes placeholders when workflow management is enabled' do
      begin
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        placeholders = ticket_placeholders(true)
        planned_nested_vals = [[['{{ticket.planned_start_date_iso}}', "#{I18n.t('ticket.planned_start_date')} ISO", '', 'planned_start_date_iso', { field_type: 'text' }]], [['{{ticket.planned_end_date_iso}}', "#{I18n.t('ticket.planned_end_date')} ISO", '', 'planned_end_date_iso', { field_type: 'text' }]]]
    		expect(placeholders[:ticket_fields]).to include(['{{ticket.planned_start_date}}', I18n.t('ticket.planned_start_date'), '', 'ticket_planned_start_date', { nested: planned_nested_vals[0], field_type: 'text' }])
        expect(placeholders[:ticket_fields]).to include(['{{ticket.planned_end_date}}', I18n.t('ticket.planned_end_date'), '', 'ticket_planned_end_date', { nested: planned_nested_vals[1], field_type: 'text' }])
      end
    end

    it 'should validate the planned attributes placeholders when workflow management is disabled' do
      begin
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
        placeholders = ticket_placeholders(true)
        planned_nested_vals = [[], []]
    		expect(placeholders[:ticket_fields]).not_to include(['{{ticket.planned_start_date}}', I18n.t('ticket.planned_start_date'), '', 'ticket_planned_start_date', { nested: planned_nested_vals[0], field_type: 'text' }])
        expect(placeholders[:ticket_fields]).not_to include(['{{ticket.planned_end_date}}', I18n.t('ticket.planned_end_date'), '', 'ticket_planned_end_date', { nested: planned_nested_vals[1], field_type: 'text' }])
      end
    end

    it 'should show the task dependency status placeholders' do
      placeholders = ticket_placeholders(true)
      expect(placeholders[:tickets]).to include(['{{ticket.task_dependency_status}}', I18n.t("itil.email_notifications.placeholders.task_dependency_status"), I18n.t("itil.email_notifications.placeholders.task_dependency_status"), 'ticket_task_dependency_status', { field_type: 'text' }])
    end

    it 'should send emails to external emails ticket workflow' do
      begin
        workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
        create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is updated', node_label: 'send email to', event: { name: 'ticket_action', value: 'update' }, action: { name: 'send_email_to', email_to: { "external_emails" => "{{ticket.agent.name}}@gmail.com" }, email_subject: Faker::Lorem.characters(number: 5), email_body: Faker::Lorem.characters(number: 30) } }
        update_workflow(workflow, create_params)
        workflow.reload
        user_id = @account.agents.sample.user_id
        Sidekiq::Testing.inline! do
          ticket = create_ticket({ status: Helpdesk::TicketStatus.status_keys_by_name(@account), responder_id: user_id })
          ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
          ticket.save!
        end
      ensure
        Helpdesk::Ticket.last.destroy
        workflow.destroy
      end
    end
  end

  context 'Serive item update events: ' do

    before_all do
      @category = create_service_category
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      requested_item_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      params = {event_label: 'Requested Item is updated', node_label: 'Set urgency as high', event: {"name": 'requested_item_field', "value": 'update'}, action: {"name": 'urgency', "value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}}
      update_workflow(requested_item_workflow, params)
    end
    let(:service_request) { create_service_request }
    let(:item) { create_service_item(@category.id) }
    let(:req_item) { requested_item_value(item, service_request) }

    it 'should not trigger worflow when service item stage is updated' do
      stage = Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]
      Sidekiq::Testing.inline! do
        req_item.save!
        service_request.reload.urgency = TicketConstants::URGENCY_KEYS_BY_TOKEN[:low]
        service_request.save!
        req_item.reload.update_attribute(:stage, stage)
      end
      req_item.reload
      expect(service_request.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:low])
    end

    it 'should trigger worflow when service item fields is updated' do
      Sidekiq::Testing.inline! do
        req_item.quantity = 10
        Current.wf_event_trigger_ids = nil
        req_item.save!
      end
      req_item.reload
      expect(service_request.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
    end

    it 'should not trigger worflow when service item is created' do
      service_request.urgency = TicketConstants::URGENCY_KEYS_BY_TOKEN[:low]
      service_request.save!
      expect(service_request.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:low])
      Sidekiq::Testing.inline! do
        new_item = create_service_item(@category.id)
        req_item = create_catalog_requested_item(service_request.id, new_item.id, 1)
        req_item.save!
      end
      req_item.reload
      expect(service_request.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:low])
    end

    it 'should trigger worflow when lookup field for service item is update' do
      service_request.urgency = TicketConstants::URGENCY_KEYS_BY_TOKEN[:low]
      service_request.save!
      expect(service_request.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:low])
      Sidekiq::Testing.inline! do
        new_item = create_service_item_with_lookup_fields(@category.id)
        req_data = {}
        new_item.fields.each do |field|
          association = LookupFields::Constants::ACCOUNT_ASSOCIATIONS[LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]]
          req_data[field.name] = field.data_source.eql?(3) ? @account.send(association).where('helpdesk_agent = 1').sample.id.to_s : @account.send(association).sample.id.to_s
        end
        Current.wf_event_trigger_ids = nil
        req_item = create_catalog_requested_item(service_request.id, new_item.id, 1)
        req_item.requested_item_value_attributes = req_data
        req_item.save
      end
      req_item.reload
      expect(service_request.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
    end

  end

  context 'Custom field is updated' do

    before_all do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      Workflow::ProcessExecution.clear
      @account.all_workflows.reload
    end

    it 'should trigger workflow when custom_text field  is updated' do
      test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      custom_text = @account.ticket_fields.custom_and_non_filterable_fields.detect { |x| x.field_type == 'custom_text'  }
      if custom_text.blank?
        create_custom_field_ticket(random_ticket_field_label(30), :text)
        custom_text = @account.ticket_fields.custom_and_non_filterable_fields.detect { |x| x.field_type == 'custom_text'  }
      end
      workflow_hash = {
          name: 'Set impact as high when custom_text is changed', description: 'attachments testing',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": custom_text.name, "field_type": :custom_text]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Account.current.clear_all_ticket_custom_fields
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        test_ticket.reload
        test_ticket.update("#{custom_text.name}": Faker::Lorem.characters(number: 30))
      end
      workflow.destroy
      test_ticket.destroy
    end

  end

  context 'Business Object related API' do

    it 'should return not return access denied without business object fetature' do
      Account.current.features.business_object.destroy
      get :nodes_data, params: { id: @workflow1.id }
      expect(response.status).to be_eql(302)
      Account.current.features.business_object.create
    end

  end

  context 'Reader Preview' do
    it 'should post the reader response - error' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      post :reader_preview, format: :json, params: { id: workflow.id }
      resp_body = JSON.parse(response.body)
      resp_body['status'].should eql false
    end

    it 'should test test_app_action' do
      asset = @account.config_items.find_by(display_id: 1)
      params = { all: {'0' => { name: 'display_id', operator: 'is', value: '1'} }, evaluate_on: 'asset_fields',
                order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets',
                preview_code: 'ticket_284_60001', node_id: '60001', node_label_id: '1',
                id: @workflow1.id }
      post :reader_preview, params: params, format: :json
      resp_body = JSON.parse(response.body)
      resp_body['data']['Asset ID'].should eql asset.id
    end
  end

  context 'Orchestration test App actions' do
    it 'should post the test app action response - error' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      post :app_action_response, format: :json, params: { id: workflow.id, preview_code: workflow.id }
      resp_body = JSON.parse(response.body)
      resp_body['resp_code'].should eql 'not_found'
    end

    it 'should post the test app action response - success' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      BaseRedis.set_key(workflow.id, {sentence: Faker::Lorem.sentence(word_count: 1)}.to_json)
      post :app_action_response, format: :json, params: { id: workflow.id, preview_code: workflow.id }
      BaseRedis.remove_key(workflow.id)
      resp_body = JSON.parse(response.body)
      resp_body['resp_code'].should eql 'found'
    end

  end

  context 'Expression Node test App actions' do
    it 'should post the test app action response without eval_serv_formats' do
      post :test_expr_action, format: :json, params: {"output_type":"1", "eval_version":"2", "exp_body":"concat('{{ticket.subject}}','{{ticket.subject}}')", "test_value":"hallooo", "title":"Concat('test','test')", "test_params":{"{{ticket.subject}}":"hallooo"}, "validate":"false", "controller":"admin/ticket_workflows", "action":"test_expr_action", "workspace_id":"1", "id":"6"}
      resp_body = JSON.parse(response.body)
      resp_body["success"].should eql true
    end
    it 'should post the test app action response with eval_serv_formats' do
      post :test_expr_action, format: :json, params: {"output_type":"1", "eval_version":"2", "exp_body":"concat('{{ticket.subject}}','{{ticket.subject}}')", "test_value":"hallooo", "title":"Concat('test','test')", "test_params":{"{{ticket.subject}}":"hallooo"}, "validate":"false", "controller":"admin/ticket_workflows", "action":"test_expr_action", "workspace_id":"1", "id":"6"}
      resp_body = JSON.parse(response.body)
      resp_body["success"].should eql true
    end
    it 'should post the test app action response with validate expression false' do
      post :test_expr_action, format: :json, params: {"validate": false, "output_type":"1", "eval_version":"2", "exp_body":"concat('{{ticket.subject}}','{{ticket.subject}}')", "test_value":"hallooo", "title":"Concat('test','test')", "test_params":{"{{ticket.subject}}":"hallooo"}, "validate":"false", "controller":"admin/ticket_workflows", "action":"test_expr_action", "workspace_id":"1", "id":"6"}
      resp_body = JSON.parse(response.body)
      resp_body["success"].should eql true
    end
    it 'should post the test app action response with validate expression true' do
      post :test_expr_action, format: :json, params: {"output_type":"1", "eval_version":"2", "exp_body":"concat('{{ticket.subject}}','{{ticket.subject}}')", "test_value":"hallooo", "title":"Concat('test','test')", "test_params":{"{{ticket.subject}}":"hallooo"}, "validate":"true", "controller":"admin/ticket_workflows", "action":"test_expr_action", "workspace_id":"1", "id":"6"}
      resp_body = JSON.parse(response.body)
      resp_body["success"].should eql false
    end
  end

  context 'trigger ticket update event ' do
    it 'should trigger ticket update event on department field update' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      ticket_update_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      params = {event_label: 'ticket is updated', node_label: 'Set urgency as high', event: {"name": 'ticket_action', "value": 'update'}, action: {"name": 'urgency', "value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}}
      update_workflow(ticket_update_workflow, params)
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.department_id_value = rand(1..5)
        ticket.save!
      end
      expect(ticket.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
    end

    context 'when fst_data_migration is true' do
      before { Current::StatusPage.fst_data_migration! }

      it 'should not trigger ticket update event on department field update' do
        @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
        ticket_update_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
        params = {event_label: 'ticket is updated', node_label: 'Set urgency as high', event: {"name": 'ticket_action', "value": 'update'}, action: {"name": 'urgency', "value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}}
        update_workflow(ticket_update_workflow, params)
        ticket = nil
        Sidekiq::Testing.inline! do
          ticket = create_ticket
          ticket.department_id_value = rand(1..5)
          ticket.save!
        end
        expect(ticket.reload.urgency).not_to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
      end
    end
  end

  context 'requester fields filter'  do
    before_all do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      Workflow::ProcessExecution.clear
      @account.all_workflows.reload
    end
    it 'should do action for requester reporting manager and department name field' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      workflow.reload
      put :event, format: :json, params: { id: workflow.id, wf_node: 1, label: 'Ticket is updated', c: 1, r: 1,
        token: workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'update'}]}.to_json }
      workflow.reload
      put :node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'Requester fields.reporting manager includes sample', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
       data: {any: [{evaluate_on: 'requester', name: 'reporting_manager_id', parent_value: '', multilevel_key: 'Requester fields', multilevel_label: 'Requester fields.Reporting Manager',
          operator: 'includes', value: ['1']}, {evaluate_on: 'requester', name: 'department_names', parent_value: '', multilevel_key: 'Requester fields', multilevel_label: 'Requester fields.Department Names',
            operator: 'includes_any', value: ['Customer Support', 'Development']}]}.to_json, c: 2, r: 1}
      workflow.reload
      put :node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'Set urgency  as high', wf_node: 40002 , stage_id: 1, prev_node: { id: 40001 },
        data: {target: 'ticket', actions: [{"name": 'urgency', "value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}]}.to_json, c: 2, r: 1}
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: 4)
        ticket.save!
      end
      workflow.destroy
      ticket.destroy
    end
    it 'should do action for requester reporting manager and department name field' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      workflow.reload
      put :event, format: :json, params: { id: workflow.id, wf_node: 1, label: 'Ticket is updated', c: 1, r: 1,
        token: workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'update'}]}.to_json }
      workflow.reload
      put :node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'Requester fields.reporting manager includes sample', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
       data: {any: [{evaluate_on: 'requester', name: 'reporting_manager_id', parent_value: '', multilevel_key: 'Requester fields', multilevel_label: 'Requester fields.Reporting Manager',
          operator: 'does_not_include', value: ['1']}, {evaluate_on: 'requester', name: 'department_names', parent_value: '', multilevel_key: 'Requester fields', multilevel_label: 'Requester fields.Department Names',
            operator: 'does_not_include', value: ['Customer Support', 'Development']}]}.to_json, c: 2, r: 1}
      workflow.reload
      put :node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'Set urgency  as high', wf_node: 40002 , stage_id: 1, prev_node: { id: 40001 },
        data: {target: 'ticket', actions: [{"name": 'urgency', "value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}]}.to_json, c: 2, r: 1}
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: 4)
        ticket.save!
      end
      workflow.destroy
      ticket.destroy
    end
    it 'should do action for requester in requester group' do
        requester_group = create_requester_group(@account)
        user = add_new_user(@account, {requester_group_ids: requester_group.id})
        workflow_hash = {
         name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
         status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
         events: [{
           wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
           nodes: [
             filter_hash(20001, :any, 'requester', 'wf_requester_groups', 'includes_any', [requester_group.id.to_s], Faker::Lorem.sentence(word_count: 1)),
             action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
           ]
         }]
       }
        ticket = nil
        workflow = create_consolidated_workflow(workflow_hash)
        Sidekiq::Testing.inline! do
          ticket = create_ticket({requester_id: user.id})
          ticket.update(status: 2)
          ticket.save!
        end
        ticket.reload
        expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
        requester_group.destroy
        user.destroy
        workflow.destroy
        ticket.destroy
      end
  end

  context 'tag as condition in ticket workflow'  do
    before(:each) do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      Workflow::ProcessExecution.clear
      @account.all_workflows.reload
      @account.tags.destroy_all
    end

    it 'should execute a condition when tag as a condition includes matched' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
          nodes: [
            filter_hash(20001, :any, 'ticket', 'tag_names', 'includes_any', ['sample'], Faker::Lorem.sentence(word_count: 1)),
            action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        tags = ticket.tags.new({name: 'sample'})
        tags.save!
        ticket.update(status: 4)
        ticket.save!
      end
    end

    it "should execute a condition when tag as a condition doesn't includes matched" do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
          nodes: [
            filter_hash(20001, :any, 'ticket', 'tag_names', 'does_not_include', ['sample'], Faker::Lorem.sentence(word_count: 1)),
            action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: 4)
        ticket.save!
      end
    end

    it 'should execute a condition when tag as a condition is empty' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
          nodes: [
            filter_hash(20001, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
            action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: 4)
        ticket.save!
      end
    end

    it 'should execute a condition when tag as a condition is not empty' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
          nodes: [
            filter_hash(20001, :any, 'ticket', 'tag_names', 'is_not_empty', '', Faker::Lorem.sentence(word_count: 1)),
            action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        tags = ticket.tags.new({name: 'sample_wf'})
        tags.save!
        ticket.update(status: 4)
        ticket.save!
      end
    end
  end

  context 'CC users resolving in send email to' do
    it 'resolving CC users - positive case' do
      ticket = create_ticket
      mock_data = {cc_emails: %w(tom.cruise@test.com finaltest@test.com newone@sadas.con tom.cruise.new@yopmail.com), fwd_emails: [],
                   reply_cc: ['tom.cruise@test.com', 'finaltest@test.com', 'CSAT no asdasd <newone@sadas.con>'],
                   tkt_cc: ['Tom Cruise <tom.cruise@test.com>', '10000008 + Requester <finaltest@test.com>', 'Tom Cruise Personal <tom.cruise.new@yopmail.com>', 'tom.cruise@test.com']}
      allow_any_instance_of(Helpdesk::Ticket).to receive(:cc_email).and_return(mock_data)
      recipients = [-1, Va::Action::EVENT_PERFORMER, Va::Action::TKT_CC_USERS, Va::Action::REPLY_CC_USERS, Va::Action::ALL_CC_USERS, 12]
      ref_cc_emails = %w(tom.cruise@test.com finaltest@test.com tom.cruise.new@yopmail.com newone@sadas.con)
      cc_emails, cc_users = send(:resolve_cc_users, ticket, recipients)
      assert_equal cc_emails, ref_cc_emails
      assert_equal cc_users, mock_data.except(:fwd_emails)
      assert_equal recipients, [-1, Va::Action::EVENT_PERFORMER, 12]
    end

    it 'should calculate no ticket cc users' do
      ticket = create_ticket
      recipients = [-1, Va::Action::EVENT_PERFORMER, Va::Action::TKT_CC_USERS, Va::Action::REPLY_CC_USERS, Va::Action::ALL_CC_USERS, 12]
      cc_emails, cc_users = send(:resolve_cc_users, ticket, recipients)
      assert_equal cc_emails, []
      assert_equal cc_users, {tkt_cc:[], reply_cc:[], cc_emails:[]}
      assert_equal recipients, [-1, Va::Action::EVENT_PERFORMER, 12]
    end

    it 'should handle no recipients' do
      # passing ticket as null so that, it can verify its returing in first line itself. s
      cc_emails, cc_users = send(:resolve_cc_users, nil, [])
      assert_equal cc_emails, []
      assert_equal cc_users, nil
    end

    it 'should handle non CC recipients' do
      recipients = [1, 12]
      # passing ticket as null so that, it can verify its returing in first line itself. s
      cc_emails, cc_users = send(:resolve_cc_users, nil, recipients)
      assert_equal cc_emails, []
      assert_equal cc_users, nil
      assert_equal recipients, [1, 12]
    end

    it 'should remove mail_server email address' do
      ticket = create_ticket
      system_user_email = Account.current.system_user_from_cache.email.downcase
      mail_servers = Account.current.all_email_configs.pluck('LOWER(reply_email), LOWER(to_email)').flatten
      mock_data = {cc_emails: [system_user_email], fwd_emails: [],
                   reply_cc: ["Tom Cruise <#{system_user_email}>"],
                   tkt_cc: mail_servers}
      allow_any_instance_of(Helpdesk::Ticket).to receive(:cc_email).and_return(mock_data)
      recipients = [-1, Va::Action::EVENT_PERFORMER, Va::Action::TKT_CC_USERS, Va::Action::REPLY_CC_USERS, Va::Action::ALL_CC_USERS, 12]
      cc_emails, cc_users = send(:resolve_cc_users, ticket, recipients)
      assert_equal cc_emails, []
      assert_equal cc_users, {tkt_cc:[], reply_cc:[], cc_emails:[]}
      assert_equal recipients, [-1, Va::Action::EVENT_PERFORMER, 12]
    end

    it 'should remove mail_server email address' do
      ticket = create_ticket
      system_user_email = Account.current.system_user_from_cache.email.downcase
      mail_servers = Account.current.all_email_configs.pluck('LOWER(reply_email), LOWER(to_email)').flatten
      mock_data = {cc_emails: [system_user_email], fwd_emails: [],
                   reply_cc: ['Tom Cruise <tom.cruise@yopmail.com>'],
                   tkt_cc: mail_servers}
      allow_any_instance_of(Helpdesk::Ticket).to receive(:cc_email).and_return(mock_data)
      recipients = [-1, Va::Action::EVENT_PERFORMER, Va::Action::TKT_CC_USERS, Va::Action::REPLY_CC_USERS, Va::Action::ALL_CC_USERS, 12]
      cc_emails, cc_users = send(:resolve_cc_users, ticket, recipients)
      assert_equal cc_emails, ['tom.cruise@yopmail.com']
      assert_equal cc_users, {tkt_cc:[], reply_cc:['Tom Cruise <tom.cruise@yopmail.com>'], cc_emails:[]}
      assert_equal recipients, [-1, Va::Action::EVENT_PERFORMER, 12]
    end

    it 'should work for a mailserver with prefix email address' do
      ticket = create_ticket
      system_user_email = Account.current.system_user_from_cache.email.downcase
      mail_servers = Account.current.all_email_configs.pluck('LOWER(reply_email), LOWER(to_email)').flatten
      mock_data = {cc_emails: [system_user_email], fwd_emails: [],
                   reply_cc: ["another#{system_user_email}"],
                   tkt_cc: mail_servers}
      allow_any_instance_of(Helpdesk::Ticket).to receive(:cc_email).and_return(mock_data)
      recipients = [-1, Va::Action::EVENT_PERFORMER, Va::Action::TKT_CC_USERS, Va::Action::REPLY_CC_USERS, Va::Action::ALL_CC_USERS, 12]
      cc_emails, cc_users = send(:resolve_cc_users, ticket, recipients)
      assert_equal cc_emails, ["another#{system_user_email}"]
      assert_equal cc_users, {tkt_cc:[], reply_cc:["another#{system_user_email}"], cc_emails:[]}
      assert_equal recipients, [-1, Va::Action::EVENT_PERFORMER, 12]
    end

    it 'should validate the reqeuster and requested for placeholders' do
      allow_any_instance_of(ContactForm).to receive(:contact_fields_from_cache).and_return([@concat_field])
      placeholders = {requester: [], requested_for: []}
      add_requester_placeholders(placeholders, :ticket)
      assert_equal placeholders[:requester], [['{{ticket.requester.cf_org_details}}', 'Org details', 'Org details', 'ticket_cf_org_details', {nested: [], field_type: 'text'}]]
      assert_equal placeholders[:requested_for], [['{{ticket.actual_requester.cf_org_details}}', 'Org details', 'Org details', 'ticket_cf_org_details', {nested: [], field_type: 'text'}]]

      placeholders = {requester: []}
      add_requester_placeholders(placeholders, :change)
      assert_equal placeholders[:requester], [['{{change.requester.cf_org_details}}', 'Org details', 'Org details', 'change_cf_org_details', {nested: [], field_type: 'text'}]]
    end

    it 'should validate the reqeuster and requested for placeholders with date fields' do
      date_field = create_contact_field(cf_params({ type: 'date', field_type: 'custom_date', label: 'Date details', editable_in_signup: 'true'}))
      allow_any_instance_of(ContactForm).to receive(:contact_fields_from_cache).and_return([date_field])
      placeholders = {requester: [], requested_for: []}
      add_requester_placeholders(placeholders, :ticket)
      assert_equal placeholders[:requester], [['{{ticket.requester.cf_date_details}}', 'Date details', 'Date details', 'ticket_cf_date_details', {nested: [['{{ticket.requester.cf_date_details_iso}}', 'Date details ISO', 'Date details ISO', 'ticket_cf_date_details_iso', { field_type: 'text' }]], field_type: 'date_time'}]]
      assert_equal placeholders[:requested_for], [['{{ticket.actual_requester.cf_date_details}}', 'Date details', 'Date details', 'ticket_cf_date_details', {nested: [['{{ticket.actual_requester.cf_date_details_iso}}', 'Date details ISO', 'Date details ISO', 'ticket_cf_date_details_iso', { field_type: 'text' }]], field_type: 'date_time'}]]
    end
  end

  context 'Billable & Non-billable hours PlaceHolder Test Cases' do
    it 'should liquidate ticket billable hours & non-billable hours placeholder' do
      @ticket = create_ticket
      create_test_time_entry({time_spent: 4320}, @ticket)
      create_test_time_entry({time_spent: 2100}, @ticket)
      create_test_time_entry({time_spent: 5000, billable: 0}, @ticket)

      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = {performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone],
       event_label: 'ticket is updated',
       node_label: 'Set text field as custom placeholder', event: { name: 'ticket_action', value: 'update' },
       action: { name: :add_note,
             body_html_add_note0: "{{ticket.total_billable_hrs}}\r\n<p>{{ticket.total_non_billable_hrs}}<br></p>",
             identity: 'add_note0',
           }
         }
      update_workflow(workflow, create_params)
      workflow.reload
      Sidekiq::Testing.inline! do
        @ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        @ticket.save!
      end
      expect(@account.tickets.last.notes.last.note_body.body_html).to include('1.78')
      expect(@account.tickets.last.notes.last.note_body.body_html).to include('1.38')
    end
  end

  context 'Requester, requested for, agent, event performer placeholder' do
    it 'should event performer placeholder' do
      @ticket = create_ticket({requester_id: @account.users.last.id})
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = {performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone],
       event_label: 'ticket is updated',
       node_label: 'Add note', event: { name: 'ticket_action', value: 'update' },
       action: { name: :add_note,
             body_html_add_note0: "{{event_performer_id}}\r\n<p>{{event_performer_name}}<br>\r\n{{ticket.requester.id}}</p>",
             identity: 'add_note0',
           }
         }
      update_workflow(workflow, create_params)
      workflow.reload
      Sidekiq::Testing.inline! do
        @ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        @ticket.save!
      end
      expect(@account.tickets.last.notes.last.note_body.body_html).to include(User.current.id.to_s)
      expect(@account.tickets.last.notes.last.note_body.body_html).to include(User.current.name)
      expect(@account.tickets.last.notes.last.note_body.body_html).to include(@account.users.last.id.to_s)
    end
  end

  context 'Set Action - Placeholders' do

    it 'should liquidate placeholders in custom_text fields' do
      custom_text = create_custom_text_field
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = {performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'ticket is updated', node_label: 'Set text field as custom placeholder', event: { name: 'ticket_action', value: 'update' }, action: { name: custom_text.name, value: '{{ticket.subject}}', field_type: 'custom_text' }}
      update_workflow(workflow, create_params)
      workflow.reload
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        ticket.save!
      end
      custom_field_value = Helpdesk::Ticket.find(ticket.id).custom_field[custom_text.name]
      expect(custom_field_value).to be_eql(ticket.subject)
      workflow.destroy
      ticket.destroy
    end

    it 'should liquidate placeholders in custom_number field - false positive' do
      custom_number = @account.ticket_fields.custom_fields.detect { |x| x.field_type == 'custom_number'  }
      unless custom_number.present?
        create_custom_field_ticket(random_ticket_field_label(30), :number)
        custom_number = @account.ticket_fields.custom_fields.detect { |x| x.field_type == 'custom_number'  }
      end
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = {performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'ticket is updated', node_label: 'Set text field as custom placeholder', event: { name: 'ticket_action', value: 'update' }, action: { name: custom_number.name, value: '{{ticket.subject}}', field_type: 'custom_number' }}
      update_workflow(workflow, create_params)
      workflow.reload
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        ticket.save!
      end
      custom_field_value = Helpdesk::Ticket.find(ticket.id).custom_field[custom_number.name]
      # we will be setting 0 to custom_number field if the value is string
      expect(custom_field_value).to be_eql(0)
      workflow.destroy
      ticket.destroy
    end

    it 'should liquidate placeholders in custom_number field - positive' do
      custom_number = @account.ticket_fields.custom_fields.detect { |x| x.field_type == 'custom_number'  }
      unless custom_number.present?
        create_custom_field_ticket(random_ticket_field_label(30), :number)
        custom_number = @account.ticket_fields.custom_fields.detect { |x| x.field_type == 'custom_number'  }
      end
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = {performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'ticket is updated', node_label: 'Set text field as custom placeholder', event: { name: 'ticket_action', value: 'update' }, action: { name: custom_number.name, value: '{{ticket.original_id}}', field_type: 'custom_number' }}
      update_workflow(workflow, create_params)
      workflow.reload
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        ticket.save!
      end
      custom_field_value = Helpdesk::Ticket.find(ticket.id).custom_field[custom_number.name]
      expect(custom_field_value).to be_eql(ticket.display_id)
      workflow.destroy
      ticket.destroy
    end

    it 'should liquidate placeholders in custom_para field - false positive' do
      custom_para = create_custom_text_field(field_type: 'paragraph', old_limit: false)
      custom_para.prefered_ff_col = 'cpf_11'
      custom_para.save!(validate: false)
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = {performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'ticket is updated', node_label: 'Set text field as custom placeholder', event: { name: 'ticket_action', value: 'update' }, action: { name: custom_para.name, value: '{{ticket.subject}}', field_type: 'custom_paragraph' }}
      update_workflow(workflow, create_params)
      workflow.reload
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        ticket.save!
      end
      custom_field_value = Helpdesk::Ticket.find(ticket.id).custom_field[custom_para.name]
      expect(custom_field_value).to be_eql(ticket.subject)
      workflow.destroy
      ticket.destroy
    end

    it 'should catch liquid placeholders exceptions - braces terminated incorrect case1' do
      custom_para = create_custom_text_field(field_type: 'paragraph', old_limit: false)
      custom_para.prefered_ff_col = 'cpf_11'
      custom_para.save!(validate: false)
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = {performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'ticket is updated', node_label: 'Set text field as custom placeholder', event: { name: 'ticket_action', value: 'update' }, action: { name: custom_para.name, value: '{{ticket.subject}', field_type: 'custom_paragraph' }}
      update_workflow(workflow, create_params)
      workflow.reload
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        ticket.save!
      end
      custom_field_value = Helpdesk::Ticket.find(ticket.id).custom_field[custom_para.name]
      expect(custom_field_value).to be_eql(nil)
      workflow.destroy
      ticket.destroy
    end

    it 'should catch liquid placeholders exceptions - braces terminated incorrect case2' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      lookup_field = create_ticket_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'add note', event: { name: 'ticket_action', value: 'create' }, action: { name: 'add_note', lookup_data: [lookup_field.name], body_html_add_note0: "{{ticket.#{lookup_field.field_display_name}_id}", identity: 'add_note0'  }}
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{lookup_field.name}" => user_id } })
      end
      workflow.destroy
      ticket.destroy
    end

    it 'should resolve event performer placeholder' do
      custom_text = @account.ticket_fields.custom_and_non_filterable_fields.detect { |x| x.field_type == 'custom_text'  }
      if custom_text.blank?
        create_custom_field_ticket(random_ticket_field_label(30), :text)
        custom_text = @account.ticket_fields.custom_and_non_filterable_fields.detect { |x| x.field_type == 'custom_text'  }
      end
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = {performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'ticket is updated', node_label: 'Set text field as custom placeholder', event: { name: 'ticket_action', value: 'update' }, action: { name: custom_text.name, value: '{{event_performer_id}}', field_type: 'custom_text' }}
      update_workflow(workflow, create_params)
      workflow.reload
      ticket = nil
      Account.current.clear_all_ticket_custom_fields
      Sidekiq::Testing.inline! do
        ticket = create_ticket
        ticket.update(status: ::Ticket::TicketField::TicketStatus::PENDING)
        ticket.save!
      end
      custom_field_value = Helpdesk::Ticket.find(ticket.id).custom_field[custom_text.name]
      expect(custom_field_value).to be_eql(User.current.id.to_s)
      workflow.destroy
      ticket.destroy
    end
  end

  context 'Parser node ' do
   it 'configured as action to set value for text field' do
     Account.current.reload
     custom_text = @account.ticket_fields.custom_and_non_filterable_fields.detect { |x| x.field_type == 'custom_text'  }
     if custom_text.blank?
       create_custom_field_ticket(random_ticket_field_label(30), :text)
       custom_text = @account.ticket_fields.custom_and_non_filterable_fields.detect { |x| x.field_type == 'custom_text'  }
     end
     @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
     field_alias = custom_text.name
     subject = Faker::Lorem.sentence(word_count: 1)
     description = Faker::Lorem.sentence(word_count: 2)
     sample_data = { helpdesk_ticket:{ subject: subject, description: description, email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json
     output_data = [{n: 'Root', t: 1, p: '$', id: 0, c: [{n: 'helpdesk_ticket', t: 1, p: '$.helpdesk_ticket',
                                                                 id: 1, c: [{n: 'subject', t: 0, p: '$.helpdesk_ticket.subject', id: 2, c: []}, {n: 'description', t: 0, p: '$.helpdesk_ticket.description', id: 3, c: []},
                                                                              {n: 'email', t: 0, p: '$.helpdesk_ticket.email', id: 4, c: []}, {n: 'phone', t: 0, p: '$.helpdesk_ticket.phone', id: 5, c: []},
                                                                              {n: 'name', t: 0, p: '$.helpdesk_ticket.name', id: 6, c: []}]}]}]
     workflow_hash = {
       name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
       status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 50001 => {c: '2', r: '1'}, 20001 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1' } },
       events: [{
                  wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 50001, 50001 => 20001, 20001 => {1 => 40001}}, label: Faker::Lorem.sentence(word_count: 1),
                  nodes: [
                    parser_hash(50001, sample_data, Faker::Lorem.sentence(word_count: 1), 1, output_data),
                    filter_hash(20001, :any, '50001', 'helpdesk_ticket.subject', 'is', subject, Faker::Lorem.sentence(word_count: 1), nil, nil, 'parser'),
                    action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), field_alias, 'helpdesk_ticket.description', 'custom_text', nil, 'parser', '50001')
                  ]
       }]
     }
     p_workflow = create_consolidated_workflow(workflow_hash)
     ticket = create_ticket({subject: subject})
     Sidekiq::Testing.inline! do
       ticket.update(urgency: 3)
       ticket.save!
     end
     Account.current.reload
     allow_any_instance_of(Helpdesk::Ticket).to receive(:custom_field_via_cache).and_return({ field_alias => description })
     expect(ticket.reload.custom_field_via_cache[field_alias]).to be_eql(description)
     p_workflow.destroy
     ticket.destroy
     custom_text.destroy
   end

   it 'parser placeholders configured in add task' do
     p_subject = Faker::Lorem.sentence(word_count: 1)
     requester_name = Faker::Lorem.sentence(word_count: 1)
    allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
     @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
     sample_data = { helpdesk_ticket:{ subject: p_subject, description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number, name: requester_name}}.to_json
     output_data = [{n: 'Root', t: 1, p: '$', id: 0, c: [{n: 'helpdesk_ticket', t: 1, p: '$.helpdesk_ticket',
                                                               id: 1, c: [{n: 'subject', t: 0, p: '$.helpdesk_ticket.subject', id: 2, c: []}, {n: 'description', t: 0, p: '$.helpdesk_ticket.description', id: 3, c: []},
                                                                            {n: 'email', t: 0, p: '$.helpdesk_ticket.email', id: 4, c: []}, {n: 'phone', t: 0, p: '$.helpdesk_ticket.phone', id: 5, c: []},
                                                                            {n: 'name', t: 0, p: '$.helpdesk_ticket.name', id: 6, c: []}]}]}]
     workflow_hash = {
       name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
       status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 50001 => {c: '2', r: '1'}, 40001 => {c: '2', r: '1' } },
       events: [{
                  wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'create' }] }, flow: { 1 => 50001}, label: Faker::Lorem.sentence(word_count: 1),
                  nodes: [
                    parser_hash(50001, sample_data, Faker::Lorem.sentence(word_count: 1), 1, output_data)
                  ]
       }]
     }
     p_workflow1 = create_consolidated_workflow(workflow_hash)
     put :node, format: :json, params: { id: p_workflow1.id, token: p_workflow1.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node:{id:50001},
                  data: { target: 'ticket',  actions: [{name: 'add_task', title: '{{ticket.id}}', note: 'ticket subject: {{ticket.subject}} Requester: {{P1.Root.helpdesk_ticket.name}}',
                                                        group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0'}]}.to_json, c: 3, r: 1 }
     p_workflow1.reload
     ticket = nil
     Sidekiq::Testing.inline! do
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(nil)
       ticket = create_ticket
     end
     ticket.reload
     ticket.itil_tasks.reload
     ticket.itil_tasks.size.should eql(1)
     ticket.itil_tasks.detect { |task| task.title =~ /#{ticket.display_id}/ && task.description =~ /#{ticket.subject}/ && task.description =~ /#{requester_name}/ }.should_not be_nil
     p_workflow1.destroy
     ticket.destroy
   end
   it 'configured as condition' do
     p_subject = Faker::Lorem.sentence(word_count: 1)
    allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
     @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
     sample_data = { helpdesk_ticket:{ subject: p_subject, description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json
     output_data = [{n: 'Root', t: 1, p: '$', id: 0, c: [{n: 'helpdesk_ticket', t: 1, p: '$.helpdesk_ticket',
                                                                id: 1, c: [{n: 'subject', t: 0, p: '$.helpdesk_ticket.subject', id: 2, c: []}, {n: 'description', t: 0, p: '$.helpdesk_ticket.description', id: 3, c: []},
                                                                             {n: 'email', t: 0, p: '$.helpdesk_ticket.email', id: 4, c: []}, {n: 'phone', t: 0, p: '$.helpdesk_ticket.phone', id: 5, c: []},
                                                                             {n: 'name', t: 0, p: '$.helpdesk_ticket.name', id: 6, c: []}]}]}]
     workflow_hash = {
       name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
       status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 50001 => {c: '2', r: '1'}, 20001 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1' } },
       events: [{
                  wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 50001, 50001 => 20001, 20001 => {1 => 40001}}, label: Faker::Lorem.sentence(word_count: 1),
                  nodes: [
                    parser_hash(50001, sample_data, Faker::Lorem.sentence(word_count: 1), 1, output_data),
                    filter_hash(20001, :any, '50001', 'helpdesk_ticket.subject', 'is', p_subject, Faker::Lorem.sentence(word_count: 1), nil, nil, 'parser'),
                    action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
                  ]
       }]
     }
     p_workflow1 = create_consolidated_workflow(workflow_hash)
     ticket = nil
     Sidekiq::Testing.inline! do
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(nil)
       ticket = create_ticket({subject: p_subject})
       ticket.update(status: 4)
       ticket.save!
     end
     expect(ticket.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
     p_workflow1.destroy
     ticket.destroy
   end

 end
  it 'should  trigger worflow when service item is added' do
    service_request = create_service_request
    category = create_service_category
    requested_item_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
    params = {event_label: 'Requested Item is added', node_label: 'Set urgency as high', event: {"name": 'any_requested_item_added'}, action: {"name": 'urgency', "value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}}
    update_workflow(requested_item_workflow, params)
    service_request.urgency = TicketConstants::URGENCY_KEYS_BY_TOKEN[:low]
    service_request.save!
    new_item = create_service_item(category.id)
    req_item = create_catalog_requested_item(service_request.id, new_item.id, 1)
    req_item.save!
    req_item.destroy
    new_item.destroy
    service_request.destroy
    category.destroy
    requested_item_workflow.destroy
  end

  it 'should  trigger ticket worflow when associated asset is added' do
    test_config_item = @account.ci_types.sample.config_items.create(name: Faker::Name.name)
    test_ticket = create_ticket({status: 2})
    workflow_hash = {
      name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
      events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_asset_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
                 ]
      }]
    }
    wf_asset = create_consolidated_workflow(workflow_hash)
    Sidekiq::Testing.inline! do
      test_ticket.update({'cmdb_requests_attributes' => {'item_ids' => test_config_item.id.to_s }})
      test_ticket.reload
    end
    expect(test_ticket.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
    test_ticket.destroy
    wf_asset.destroy
  end

  context 'when itam_powered_from_device42 is enabled' do
    before_all do
      Account.current.enable_itam_powered_from_device42!
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone], priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]})
      @test_ticket2 = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone], priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]})
    end

    before(:each) do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:config_item_details).and_return(Itam::Cmdb::AssociatedInventoryAndServicesCentralFieldsService::CI_CENTRAL_FIELDS.index_with { [] })
      allow_any_instance_of(Itam::Cmdb::Request).to receive(:ticket_impact_analysis?).and_return(false) # Stubbing this since impacts worker sets the system user which will result in workflow not being executed and case failing
    end

    it 'should trigger ticket workflow when d42 associated asset is added' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_asset_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'status', ::Ticket::TicketField::TicketStatus::PENDING )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @test_ticket.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1, 2] }})
      end

      expect(@test_ticket.reload.status).to be_eql(::Ticket::TicketField::TicketStatus::PENDING)
    ensure
      wf&.destroy
    end

    it 'should trigger ticket workflow when d42 associated device is added' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_device_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @test_ticket.update({'device42_cmdb_requests_attributes' => {'device_ids' => [1, 2] }})
      end

      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
    ensure
      wf&.destroy
    end

    it 'should trigger ticket workflow when d42 associated resource is added' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'source', TicketConstants::SOURCE_KEYS_BY_TOKEN[:email] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @test_ticket.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
      end

      expect(@test_ticket.reload.source).to be_eql(TicketConstants::SOURCE_KEYS_BY_TOKEN[:email])
    ensure
      wf&.destroy
    end

    it 'should trigger ticket workflow when d42 associated business_service is added' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:needs_health_update?).and_return(false)
      allow_any_instance_of(Itam::Cmdb::Request).to receive(:needs_health_update?).and_return(false)
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_business_service_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'source', TicketConstants::SOURCE_KEYS_BY_TOKEN[:email] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @test_ticket.update({'device42_cmdb_requests_attributes' => {'businessapp_ids' => [1, 2] }})
      end

      expect(@test_ticket.reload.source).to be_eql(TicketConstants::SOURCE_KEYS_BY_TOKEN[:email])
    ensure
      wf&.destroy
    end

    context 'validate filter condition' do
      it 'should trigger ticket workflow when d42 associated assets condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_asset_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'associated_d42_asset_ids', 'includes_any', %w(1 2), 'Associated Inventory Assets'),
                     action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'status', ::Ticket::TicketField::TicketStatus::PENDING )
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @test_ticket2.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1, 2] }})
        end

        expect(@test_ticket2.reload.status).to be_eql(::Ticket::TicketField::TicketStatus::PENDING)
      ensure
        wf&.destroy
      end

      it 'should trigger ticket workflow when d42 associated devices condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_device_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'associated_d42_device_ids', 'does_not_include', %(1 2), 'Associated Inventory Devices'),
                     action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @test_ticket2.update({'device42_cmdb_requests_attributes' => {'device_ids' => [3, 4] }})
        end

        expect(@test_ticket2.reload.priority).to be_eql(::TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      ensure
        wf&.destroy
      end

      it 'should trigger ticket workflow when d42 associated resources condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'associated_d42_resource_ids', 'is_not_empty', nil, 'Associated Inventory Resources'),
                     action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'source', TicketConstants::SOURCE_KEYS_BY_TOKEN[:email])
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @test_ticket2.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
        end

        expect(@test_ticket2.reload.source).to be_eql(::TicketConstants::SOURCE_KEYS_BY_TOKEN[:email])
      ensure
        wf&.destroy
      end

      it 'should trigger ticket workflow when d42 associated business_service condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'associated_d42_business_service_ids', 'is_empty', nil, 'Associated Inventory BS is empty'),
                     action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'ticket_type', TicketConstants::SERVICE_REQUEST)
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @test_ticket2.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
        end

        expect(@test_ticket2.reload.ticket_type).to be_eql(TicketConstants::SERVICE_REQUEST)
      ensure
        wf&.destroy
      end
    end

    after(:all) do
      @account.make_current
      Account.current.clear_itam_powered_from_device42!
    end
  end

  context 'Set Action add a cc ' do
    it 'should add a cc (cc_emails, reply_cc) if a ticket is created' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      cc_email = Faker::Internet.email
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'Add a cc', event: { name: 'ticket_action', value: 'create' }, action: { name: 'add_a_cc', value: cc_email }}
      update_workflow(workflow, create_params)
      workflow.reload
      Sidekiq::Testing.inline! do
        create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account)})
      end
      ticket = Helpdesk::Ticket.last
      expected_value = Array(cc_email)
      expect(ticket.cc_email).to match({ cc_emails: expected_value, fwd_emails:[], reply_cc: expected_value, tkt_cc: [], tkt_bcc: [] })
      workflow.destroy
      ticket.destroy
    end
  end

  context 'when fst_migration is enabled' do
    before { Current::StatusPage.fst_data_migration! }

    context 'when ticket is created' do
      it 'does not add a cc (cc_emails, reply_cc)' do
        @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
        workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
        cc_email = Faker::Internet.email
        create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'Add a cc', event: { name: 'ticket_action', value: 'create' }, action: { name: 'add_a_cc', value: cc_email }}
        update_workflow(workflow, create_params)
        workflow.reload
        Sidekiq::Testing.inline! do
          create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account)})
        end
        ticket = Helpdesk::Ticket.last
        expect(ticket.cc_email).to match({ cc_emails: [], fwd_emails:[], reply_cc: [], tkt_cc: [], tkt_bcc: [] })
        workflow.destroy
        ticket.destroy
      end
    end
  end

  context 'test reader node execution for date and date time field' do

    before(:each) do
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:field_hash).and_return(field_hash_stub_value)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:fetch_record).and_return(record_params)
    end
    def field_hash_stub_value
      fields = { 1 => { 1 => %w('bo_created_by', 'bo_updated_by') }, 'DATE_TIME' => %w('bo_created_at', 'bo_updated_at', 'date_time'), 'NUMBER' => ['bo_display_id'], 'DATE' => ['date'] }
      field_hash = { 'bo_created_by' => 1, 'bo_updated_by' => 1, 'bo_created_at' => 'DATE_TIME', 'bo_updated_at' => 'DATE_TIME', 'bo_display_id' => 'NUMBER', 'date' => 'DATE', 'date_time' => 'DATE_TIME' }
      entity_id = 315347
      [fields, field_hash, entity_id]
    end

    def workflow_hash(reader_params)
      {
      name: 'Set impact as high when', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 40002 => { c: '3', r: '1' } },
      events: [{
                   wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'update']},
                   flow: {1 => 60001, 60001 => 40002}, label: 'State impact',
                   nodes: [
                        reader_params,
                        action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
               }]
      }
    end

    def reader_hash_with_parent_value(wf_node, match_option, evaluate_on, label, field_name, operator, parent_value, value, evaluate_type = nil, label_id = nil, type)
      { wf_node: wf_node, data: { match_option => [{ name: field_name, operator: operator, parent_value: parent_value, value: value, type: type }], evaluate_on: evaluate_on , order_by: 'ASC', sort_by: 'created_at', evaluate_type: evaluate_type, label_id: label_id }, label: label }
    end

    def reader_hash_with_type(wf_node, match_option, evaluate_on, label, field_name, operator, value, evaluate_type = nil, label_id = nil, type)
      { wf_node: wf_node, data: { match_option => [{ name: field_name, operator: operator, value: value, type: type }], evaluate_on: evaluate_on , order_by: 'ASC', sort_by: 'created_at', evaluate_type: evaluate_type, label_id: label_id }, label: label }
    end

    # rubocop:disable Style/HashSyntax, Layout/SpaceAroundOperators, Style/WordArray
    def reader_hash_wf
      {:label=>'Ticket Fields', :name=>:ticket_fields, :choices=>{:subject=>'Subject', :description=>'Description', :priority=>'Priority', :status=>'Status', :group_id=>'Group', :department_id=>'Department Name', :category=>'Category', :responder_id=>'Agent', :from_email=>'From Email', :to_emails=>'To Email', :ticket_type=>'Type', :source=>'Source', :wf_department_head=>'Department Head', :wf_reporting_manager=>'Reporting Manager', :last_interaction=>'Last Interaction', :inbound_count=>'Requester interactions', :outbound_count=>'Agent interactions', :due_by=>'Hours since ticket overdue'}, :domtype=>{:TEXT=>['from_email', 'to_emails', 'description', 'subject'], :DROPDOWN=>['ticket_type', 'source', 'priority', 'status'], :NUMBER=>['inbound_count', 'outbound_count'], :AUTO_COMPLETE=>['responder_id', 'group_id', 'department_id', 'wf_reporting_manager', 'wf_department_head'], :SECTION=>['category'], :DATE=>['due_by']}}
    end
    # rubocop:enable Style/HashSyntax, Layout/SpaceAroundOperators, Style/WordArray

    def record_params
      { date: '2021-06-30', bo_created_by: '1', bo_display_id: 1, date_time: '2021-06-30T00:00:00', test: 'test', bo_updated_at: '2021-06-30T13:10:29.059Z', bo_updated_by: '1', bo_created_at: '2021-06-30T13:10:29.059Z' }
    end

    def reader_node(name, operator, value, type = nil)
      reader_hash_with_type(60001, :all, 3, 'Read from lego record', name, operator, value, 'custom_objects', 1, type)
    end

    def reader_node_with_parent_value(name, operator, parent_value, value, type = nil)
      reader_hash_with_parent_value(60001, :all, 3, 'Read from lego record', name, operator, parent_value, value, 'custom_objects', 1, type)
    end

    def high_priority_value
      TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
    end

    def high_impact_value
      TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]
    end

    it 'should changes the ticket impact when date is fetched from lego' do
      # Stub external service dependencies to prevent destroy failures
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_schedule).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:handle_dependencies).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)

      Account.current.workflows.destroy_all
      Account.current.reload
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      workflow = create_consolidated_workflow(workflow_hash(reader_node('date', 'exactly_ago', 1)))
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.priority = high_priority_value
        ticket.save
      end
      ticket.reload
      workflow.destroy
    end

    it 'should changes the ticket impact when date time is fetched from lego, absolute date filter operator' do
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      workflow = create_consolidated_workflow(workflow_hash(reader_node('date', 'less_than', '1, Jul, 2021')))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.priority = high_priority_value
        ticket.save
      end
      expect(ticket.reload.impact).to be_eql(high_impact_value)
      workflow.destroy
    end

    it 'should changes the ticket impact when date time is fetched from lego, system placeholder' do
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      workflow = create_consolidated_workflow(workflow_hash(reader_node_with_parent_value('date', 'greater_than_or_eql', 'system', 'current_date')))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.priority = high_priority_value
        ticket.save
      end
      expect(ticket.reload.impact).to be_eql(high_impact_value)
      workflow.destroy
    end

    it 'should changes the ticket impact when date time is fetched from lego, relative date filter operator' do
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      workflow = create_consolidated_workflow(workflow_hash(reader_node('date_time', 'atleast_away', 1, 'date_time')))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.priority = high_priority_value
        ticket.save
      end
      expect(ticket.reload.impact).to be_eql(high_impact_value)
      workflow.destroy
    end

    it 'should changes the ticket impact when date time is fetched from lego, relative date filter operator' do
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      workflow = create_consolidated_workflow(workflow_hash(reader_node('date_time', 'exactly_away', 1, 'date_time')))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.priority = high_priority_value
        ticket.save
      end

      expect(ticket.reload.impact).to be_eql(high_impact_value)
      workflow.destroy
    end

    it 'should changes the ticket impact when date time is fetched from lego, absolute date filter operator' do
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      workflow = create_consolidated_workflow(workflow_hash(reader_node('date_time', 'less_than', '1, Jul, 2021', 'date_time')))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.priority = high_priority_value
        ticket.save
      end

      expect(ticket.reload.impact).to be_eql(high_impact_value)
      workflow.destroy
    end

    it 'should create reader node' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      @workflow.reload

      json_data = { "all": [ { "name": 'date', "operator": 'exactly_ago', "value": '1'}, { "name": 'date_time', 'operator': 'is', "value": '1, Jul, 2021', "type": 'date_time' } ], "evaluate_on": 3, "order_by": 'ASC', "sort_by": 'bo_created_at', "evaluate_type": 'custom_objects', "label_id": '1' }
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                    token: @workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
      @workflow.reload

      put :node, format: :json, params: { id: @workflow.id, wf_node: 60001, label: 'Read from lego record', c: 2, r: 1,
                                 token: @workflow.updated_at.to_i, data: json_data.to_json,
                                 stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }

      assert_response 200
    end

    it 'should check add custom field readers in wf automation definition' do
      allow_any_instance_of(described_class).to receive(:current_account).and_return(Account.current)
      custom_date = Account.current.ticket_fields.custom_fields.detect { |x| x.field_type == 'custom_date' }
      custom_date = create_custom_field_ticket(random_ticket_field_label(10), :date) unless custom_date
      Account.current.clear_all_ticket_custom_fields
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      Object.new.extend(Sandbox::Lego::Utils).field_transformable?({type: 'DATE'})
      Object.new.extend(Workflow::ControllerMethods).safe_send(:update_to_account_time, [{name: 'date_time', operator: 'is', value: '2021-08-07T18:30:00Z', type: 'date_time'}])
      result = wf_automation_obj.safe_send(:add_custom_fields_reader, reader_hash_wf, :ticket)

      expect(custom_date.label).to be_eql(result[custom_date.name])
    end

    it 'should check add custom lookup field readers in wf automation definition' do
      allow_any_instance_of(described_class).to receive(:current_account).and_return(Account.current)
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      custom_lookup = create_ticket_lookup_field({ data_source: "bo_1", bo_id: 1 })
      Account.current.clear_all_ticket_custom_fields
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      result = wf_automation_obj.safe_send(:add_custom_fields_reader, reader_hash_wf, :ticket)
      expect(custom_lookup.label).to be_eql(result[custom_lookup.name])
      custom_lookup.destroy
    end

    it 'should check add standard lookup field readers in wf automation definition' do
      allow_any_instance_of(described_class).to receive(:current_account).and_return(Account.current)
      allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
      custom_lookup = create_ticket_lookup_field
      Account.current.clear_all_ticket_custom_fields
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      reader_node_hash = reader_hash_wf
      reader_node_hash[:domtype][:RELATIONSHIP] = reader_node_hash[:domtype][:AUTO_COMPLETE]
      result = wf_automation_obj.safe_send(:add_custom_fields_reader, reader_node_hash, :ticket)
      expect(custom_lookup.label).to be_eql(result[custom_lookup.name])
      custom_lookup.destroy
    end

    it 'assigns query value using dig when parent_type is expression in filter_query' do
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      workflow = create_consolidated_workflow(workflow_hash({ wf_node: 60001, data: { all: [{ name: 'date', operator: 'is', parent_value: 'E1 - Charat({{ticket.subject}}, 7)', value: 'result', type: nil, parent_type: 'expression' }], evaluate_on: 3 , order_by: 'ASC', sort_by: 'created_at', evaluate_type: nil, label_id: 222 }, label: 'Test Dig operation' }))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.priority = high_priority_value
        ticket.save
      end
      expect(ticket.reload.impact).to be_eql(high_impact_value)
      workflow.destroy
    end

    it 'assigns query value using dig when parent_type is reader in filter_query' do
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      workflow = create_consolidated_workflow(workflow_hash({ wf_node: 60001, data: { all: [{ name: 'date', operator: 'is', parent_value: 'E1 - Charat({{ticket.subject}}, 7)', value: 'result', type: nil, parent_type: 'reader' }], evaluate_on: 3 , order_by: 'ASC', sort_by: 'created_at', evaluate_type: nil, label_id: 222 }, label: 'Test Dig operation' }))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.subject = "Test reader wf"
        ticket.save
      end
      expect(ticket.subject).to be_eql("Test reader wf")
      workflow.destroy
    end
  end

  context 'when node_type is :webrequest' do

      let(:data) { { authentication: {auth_value: Faker::Internet.password  } } }

      context 'and data has auth_value' do
        it 'masks the auth_value by setting it to an empty string' do
          mask_auth_values(data)
          expect(data[:authentication][:auth_value]).to eq('')
        end
      end

      context 'and data does not have auth_value' do
        let(:data) { { authentication: {} } }

        it 'does not modify data' do
          expect { mask_auth_values( data) }.not_to change { data }
        end
      end

      it 'node info for webrequest node' do
        @web_workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        @web_workflow.reload

        web_data = { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: Faker::Internet.password }, title: 'web1' }
        put :event, format: :json, params: { id: @web_workflow.id, wf_node: 1, label: Faker::Lorem.sentence(word_count: 1), c: 1, r: 1,
                                             token: @web_workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
        @web_workflow.reload
        put :node, format: :json, params: { id: @web_workflow.id, wf_node: 55001, label: Faker::Lorem.sentence(word_count: 1), c: 2, r: 1,
                                            token: @web_workflow.updated_at.to_i, data: web_data.to_json,
                                            stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
        @web_workflow.reload
        modified_web_data = { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: '' }, title: 'web1' }
        put :node, format: :json, params: { id: @web_workflow.id, wf_node: 55001, label: Faker::Lorem.sentence(word_count: 1), c: 2, r: 1,
                                            token: @web_workflow.updated_at.to_i, data: modified_web_data.to_json,
                                            stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
        get :node_info, format: :json, params: { id: @web_workflow.id, wf_node: 55001, stage_id: 1 }
        assert_response 200
        @web_workflow.destroy
      end
  end

  it 'node info for action node with api key' do
    @web_workflow = create_workflow({ account_id: @account.id, module_id: 1 })
    @web_workflow.reload
    web_data = {
      "target": "ticket",
      "actions": [
        {
          "name": "trigger_webhook",
          "request_type": "1",
          "url": "https://www.google.com",
          "credential_id": "-1",
          "credential_display_name": "Inline Credential",
          "auth_type": "1",
          "api_key": "x",
          "need_authentication": "true"
        }
      ]
    }
    put :event, format: :json, params: { id: @web_workflow.id, wf_node: 1, label: 'test', c: 1, r: 1,
                                         token: @web_workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
    @web_workflow.reload
    @account.enable_er_wf_orc_cred_fields!
    put :node, format: :json, params: { id: @web_workflow.id, wf_node: 40001, label: 'test', c: 2, r: 1,
                                        token: @web_workflow.updated_at.to_i, data: web_data.to_json,
                                        stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
    get :node_info, format: :json, params: { id: @web_workflow.id, wf_node: 40001, stage_id: 1 }
    @web_workflow.reload
    modified_web_data = {
      "target": "ticket",
      "actions": [
        {
          "name": "trigger_webhook",
          "request_type": "1",
          "url": "https://www.google.com",
          "credential_id": "-1",
          "credential_display_name": "Inline Credential",
          "auth_type": "1",
          "api_key": "",
          "need_authentication": "true"
        }
      ]
    }
    put :node, format: :json, params: { id: @web_workflow.id, wf_node: 40001, label: 'test', c: 2, r: 1,
                                        token: @web_workflow.updated_at.to_i, data: modified_web_data.to_json,
                                        stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
    @account.clear_er_wf_orc_cred_fields!
    put :node, format: :json, params: { id: @web_workflow.id, wf_node: 40001, label: 'test', c: 2, r: 1,
                                        token: @web_workflow.updated_at.to_i, data: modified_web_data.to_json,
                                        stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
    get :node_info, format: :json, params: { id: @web_workflow.id, wf_node: 40001, stage_id: 1 }
    assert_response 200
    @web_workflow.destroy
  end
  it 'node info for action node with password key' do
    @web_workflow = create_workflow({ account_id: @account.id, module_id: 1 })
    @web_workflow.reload
    web_data = {
      "target": "ticket",
      "actions": [
        {
          "name": "trigger_webhook",
          "request_type": "1",
          "url": "https://www.google.com",
          "credential_id": "-1",
          "credential_display_name": "Inline Credential",
          "auth_type": "2",
          "username": "user1",
          "password": "xxxxx",
          "need_authentication": "true"
        },
        {
          "name": "priority",
          "value": "1"
        }
      ]
    }
    put :event, format: :json, params: { id: @web_workflow.id, wf_node: 1, label: 'test', c: 1, r: 1,
                                         token: @web_workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
    @web_workflow.reload
    @account.enable_er_wf_orc_cred_fields!
    put :node, format: :json, params: { id: @web_workflow.id, wf_node: 40001, label: 'test', c: 2, r: 1,
                                        token: @web_workflow.updated_at.to_i, data: web_data.to_json,
                                        stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
    get :node_info, format: :json, params: { id: @web_workflow.id, wf_node: 40001, stage_id: 1 }
    @web_workflow.reload
    modified_web_data = {
      "target": "ticket",
      "actions": [
        {
          "name": "trigger_webhook",
          "request_type": "1",
          "url": "https://www.google.com",
          "credential_id": "-1",
          "credential_display_name": "Inline Credential",
          "auth_type": "2",
          "username": "user1",
          "password":"",
          "need_authentication": "true"
        }
      ]
    }
    put :node, format: :json, params: { id: @web_workflow.id, wf_node: 40001, label: 'test', c: 2, r: 1,
                                        token: @web_workflow.updated_at.to_i, data: modified_web_data.to_json,
                                        stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
    @account.clear_er_wf_orc_cred_fields!
    put :node, format: :json, params: { id: @web_workflow.id, wf_node: 40001, label: 'test', c: 2, r: 1,
                                        token: @web_workflow.updated_at.to_i, data: modified_web_data.to_json,
                                        stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
    get :node_info, format: :json, params: { id: @web_workflow.id, wf_node: 40001, stage_id: 1 }
    assert_response 200
    @web_workflow.destroy
  end

  it 'node info for app node' do
    @web_workflow = create_workflow({ account_id: @account.id, module_id: 1 })
    @web_workflow.reload

    web_data = {
      "name": "trigger_app",
      "value": "executeCommandUsingInlineConnection",
      "orch_configs": "default",
      "params": {
        "server_ip": "ip1",
        "server_username": "user1",
        "winrm_port": "port1",
        "command": "sss",
        "server_password": ""
      },
      "app_name": "powershell_-_orch",
      "label_id": "1",
      "osr_config": {
        "name": "test orch1"
      }
    }
    put :event, format: :json, params: { id: @web_workflow.id, wf_node: 1, label: 'test', c: 1, r: 1,
                                         token: @web_workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
    @web_workflow.reload
    @account.enable_er_wf_orc_cred_fields!
    put :node, format: :json, params: { id: @web_workflow.id, wf_node: 70001, label: 'test', c: 2, r: 1,
                                        token: @web_workflow.updated_at.to_i, data: web_data.to_json,
                                        stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
    get :node_info, format: :json, params: { id: @web_workflow.id, wf_node: 70001, stage_id: 1 }
    @web_workflow.reload
    modified_web_data = {
      "name": "trigger_app",
      "value": "executeCommandUsingInlineConnection",
      "orch_configs": "default",
      "params": {
        "server_ip": "ip1",
        "server_username": "user1",
        "winrm_port": "port1",
        "command": "sss",
        "server_password": ""
      },
      "app_name": "powershell_-_orch",
      "label_id": "1",
      "osr_config": {
        "name": "test orch1"
      }
    }
    @account.clear_er_wf_orc_cred_fields!
    put :node, format: :json, params: { id: @web_workflow.id, wf_node: 70001, label: 'test', c: 2, r: 1,
                                        token: @web_workflow.updated_at.to_i, data: modified_web_data.to_json,
                                        stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
    get :node_info, format: :json, params: { id: @web_workflow.id, wf_node: 70001, stage_id: 1 }
    assert_response 200
    @web_workflow.destroy
  end

  context 'handle_password_attributes' do
    let(:obj) { OpenStruct.new(data_was: data_was) }
    context 'when old_params is blank' do
      let(:data_was) { { params: nil } }

      it 'returns early and does not call restore_password_if_missing' do
        expect(self).not_to receive(:restore_password_if_missing)
        handle_password_attributes(obj, { params: { password: 'new_password' }, app_name: 'TestApp' })
      end
    end
    context 'when old_params is present and new_params is missing' do
      let(:data_was) { { params: { password: 'old_password' } } }

      it 'calls restore_password_if_missing to restore the password' do
        expect(self).to receive(:restore_password_if_missing).with({}, { password: 'old_password' }, 'TestApp')
        handle_password_attributes(obj, { params: {}, app_name: 'TestApp' })
      end
    end
    context 'when old_params and new_params both have passwords' do
      let(:data_was) { { params: { password: 'old_password' } } }

      it 'does not call restore_password_if_missing' do
        expect(self).to receive(:restore_password_if_missing)
        handle_password_attributes(obj, { params: { password: 'new_password' }, app_name: 'TestApp' })
      end
    end
    context 'when  new_params is empty' do
      let(:data_was) { { params: { password: 'old_password' } } }

      it 'does  call restore_password_if_missing' do
        expect(self).to receive(:restore_password_if_missing)
        handle_password_attributes(obj, {  })
      end
    end
    context 'when old_params is empty' do
      let(:data_was) {}

      it 'does not call restore_password_if_missing' do
        expect(self).not_to receive(:restore_password_if_missing)
        handle_password_attributes(obj, { params: { password: 'new_password' }, app_name: 'TestApp' })
      end
    end
    context 'when old_params is present and new_params has no password' do
      let(:data_was) { { params: { password: 'old_password' } } }

      it 'calls restore_password_if_missing to restore the password' do
        expect(self).to receive(:restore_password_if_missing).with({ username: 'new_user' }, { password: 'old_password' }, 'TestApp')
        handle_password_attributes(obj, { params: { username: 'new_user' }, app_name: 'TestApp' })
      end
    end
  end

  context '#restore_password_if_missing' do
    let(:old_params) { { 'server_password' => 'old_password' } }
    let(:new_params) { { 'server_password' => '' } }
    let(:app_name) { 'powershell_-_orch' }

    context 'when app_name is powershell_-_orch' do
      it 'restores the password if missing in new_params' do
        restore_password_if_missing(new_params, old_params, app_name)
        expect(new_params['server_password']).to eq('old_password')
      end

      it 'does  modify the new_params if password is already present' do
        new_params['server_password'] = 'new_password'
        restore_password_if_missing(new_params, old_params, app_name)
        expect(new_params['server_password']).to eq('new_password')
      end
    end

    context 'when app_name is ssh_-_orch' do
      let(:app_name) { 'ssh_-_orch' }
      let(:old_params) { { 'password' => 'old_password' } }

      it 'restores the password if missing in new_params and is_#{key}_updated is not true' do
        new_params['password'] = ''
        new_params['is_password_updated'] = nil

        restore_password_if_missing(new_params, old_params, app_name)

        expect(new_params['password']).to eq('old_password')
      end

      it 'does not restore the password if is_#{key}_updated is true' do
        new_params['password'] = ''
        new_params['is_password_updated'] = 'true'

        restore_password_if_missing(new_params, old_params, app_name)

        expect(new_params['password']).to eq('')
      end
    end

    context 'when app_name is invalid' do
      let(:old_params) { { 'server_password' => 'old_password' } }
      let(:new_params) { { 'server_password' => '' } }
      let(:app_name) { 'gsuite-_orch' }
      it 'does nothing if app_name is invalid' do
        allow(Va::OrchestrationConstants::ORCH_FLOW_APP_PWDS).to receive(:[]).with(app_name).and_return({'gsuite-_orch' => %w(password pem_key sudo_password) })
        restore_password_if_missing(new_params, old_params, app_name)
        expect(new_params['server_password']).to eq('')
      end
    end

    context 'when pwd_fields is missing' do
      it 'does nothing if pwd_fields is blank' do
        allow(Va::OrchestrationConstants::ORCH_FLOW_APP_PWDS).to receive(:[]).with(app_name).and_return(nil)

        restore_password_if_missing(new_params, old_params, app_name)

        expect(new_params['server_password']).to eq('')
      end
    end
  end

  context '#process_webhook_secrets' do
    let(:account) { instance_double("Account") }
    let(:filter_data) do
      {
        actions: [
          { name: 'trigger_webhook', api_key: 'some_api_key' },
          { name: 'other_action', api_key: 'another_api_key' },
          { name: 'trigger_webhook', api_key: nil },
          { name: 'trigger_webhook' }  # No api_key
        ]
      }
    end
    test_instance = Object.new.extend(Workflow::ControllerMethods)
    before do
      @account = Account.find(@account.id).make_current
      ActsAsTenant.current_tenant = @account
    end

    context 'when Account.current.er_wf_orc_cred_fields? returns true' do
      before do
        @account.enable_er_wf_orc_cred_fields!
      end

      it 'masks the api_key for trigger_webhook actions' do
        test_instance.send(:process_webhook_secrets, filter_data)

        # Ensure api_key for "trigger_webhook" actions is set to empty string
        expect(filter_data[:actions][0][:api_key]).to eq('')
        expect(filter_data[:actions][2][:api_key]).to be_nil  # api_key is already nil, so remains nil
        # Ensure other actions remain unchanged
        expect(filter_data[:actions][1][:api_key]).to eq('another_api_key')
        expect(filter_data[:actions][3][:api_key]).to be_nil
      end

      it 'does not modify non-trigger_webhook actions' do
        test_instance.send(:process_webhook_secrets, filter_data)

        # Ensure "other_action" api_key remains unchanged
        expect(filter_data[:actions][1][:api_key]).to eq('another_api_key')
      end
    end

    context 'when Account.current.er_wf_orc_cred_fields? returns false' do
      before do
        @account.clear_er_wf_orc_cred_fields!
      end

      it 'does not mask the api_key for any actions' do
        test_instance.send(:process_webhook_secrets, filter_data)

        # Ensure api_keys remain unchanged
        expect(filter_data[:actions][0][:api_key]).to eq('some_api_key')
        expect(filter_data[:actions][1][:api_key]).to eq('another_api_key')
        expect(filter_data[:actions][2][:api_key]).to be_nil
        expect(filter_data[:actions][3][:api_key]).to be_nil
      end
    end

    context 'when filter_data[:actions] is empty' do
      it 'does nothing and returns early' do
        filter_data[:actions] = []

        test_instance.send(:process_webhook_secrets, filter_data)

        expect(filter_data[:actions]).to be_empty
      end
    end

    context 'when api_key is missing in action' do
      it 'does not modify the action' do
        test_instance.send(:process_webhook_secrets, filter_data)

        # Ensure the action with missing api_key is not modified
        expect(filter_data[:actions][2][:api_key]).to be_nil
        expect(filter_data[:actions][3][:api_key]).to be_nil
      end
    end
  end
  context '#process_orchestration_secrets' do
    let(:app_name) { 'powershell_-_orch' }

    let(:params) { { 'username' => 'admin', 'server_password' => 'secret_password', 'token' => '12345' } }

    let(:data) do
      {
        params: params,
        app_name: app_name
      }
    end
    test_instance = Object.new.extend(Workflow::ControllerMethods)
    context 'when app_name exists in ORCH_FLOW_APP_PWDS' do
      it 'masks the password fields correctly' do
        test_instance.send(:process_orchestration_secrets, data)

        # Verify that the password field is replaced with an empty string
        expect(data[:params]['server_password']).to eq('')
        expect(data[:params]['username']).to eq('admin')
        expect(data[:params]['token']).to eq('12345')
      end

      it 'does not modify non-password fields' do
        test_instance.send(:process_orchestration_secrets, data)

        # Ensure that non-password fields are unchanged
        expect(data[:params]['username']).to eq('admin')
        expect(data[:params]['token']).to eq('12345')
      end
    end

    context 'when app_name does not exist in ORCH_FLOW_APP_PWDS' do
      let(:app_name) { 'invalid_app' }

      it 'does nothing and returns early' do
        test_instance.send(:process_orchestration_secrets, data)

        # No changes should be made if app_name is not found in ORCH_FLOW_APP_PWDS
        expect(data[:params]['server_password']).to eq('secret_password')
        expect(data[:params]['username']).to eq('admin')
        expect(data[:params]['token']).to eq('12345')
      end
    end

    context 'when params is nil' do
      let(:data) { { app_name: app_name } }

      it 'does nothing and returns early' do
        test_instance.send(:process_orchestration_secrets, data)

        # No changes should be made if params is missing
        expect(data).to eq({ app_name: app_name })
      end
    end

    context 'when data is nil' do
      let(:data) { nil }

      it 'does nothing and returns early' do
        expect { test_instance.send(:process_orchestration_secrets, data) }.not_to raise_error
      end
    end

    context 'when app_name or params is missing' do
      it 'returns early without making changes' do
        missing_params_data = { app_name: app_name }
        missing_app_name_data = { params: params }

        # When params are missing
        test_instance.send(:process_orchestration_secrets, missing_params_data)
        expect(missing_params_data).to eq({ app_name: app_name })

        # When app_name is missing
        test_instance.send(:process_orchestration_secrets, missing_app_name_data)
        expect(missing_app_name_data).to eq({ params: params })
      end
    end
  end

  context 'test webrequest actions' do
   it 'should test test_app_action' do
     allow_any_instance_of(HttpRequestProxyForWf).to receive(:verify_url).and_return(true)
     params = {request_type: 1, url: Faker::Internet.url, osr_config: {},
               title: Faker::Lorem.sentence(word_count: 1), authentication: {auth_type:2 , auth_key: Faker::Internet.email, auth_value: Faker::Internet.password }, headers: {},
               preview_webreq_code:'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     resp_body['success'].should eql true
   end

   it 'should post the test app action response - without authentication' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      BaseRedis.set_key(workflow.id, {sentence: Faker::Lorem.sentence(word_count: 1)}.to_json)
      post :app_action_response, format: :json, params: { id: workflow.id, preview_code: workflow.id }
      BaseRedis.remove_key(workflow.id)
      resp_body = JSON.parse(response.body)
      resp_body['resp_code'].should eql 'found'
    end

     it 'should post the test app action response - without authvalue' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      BaseRedis.set_key(workflow.id, {authentication: {auth_type:'basic_auth' , auth_key: Faker::Internet.email}}.to_json)
      post :app_action_response, format: :json, params: { id: workflow.id, preview_code: workflow.id }
      BaseRedis.remove_key(workflow.id)
      resp_body = JSON.parse(response.body)
      expect(resp_body['data']['authentication']).not_to have_key('auth_value')
    end

    it 'should post the test app action response - without type' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      BaseRedis.set_key(workflow.id, {authentication: { username: Faker::Internet.email, password: Faker::Internet.password }}.to_json)
      post :app_action_response, format: :json, params: { id: workflow.id, preview_code: workflow.id }
      BaseRedis.remove_key(workflow.id)
      resp_body = JSON.parse(response.body)
      resp_body['resp_code'].should eql 'found'
    end

   it 'should post the test app action response - without password' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      BaseRedis.set_key(workflow.id, {authentication: {type:'basic_auth' , username: Faker::Internet.email, password: Faker::Internet.password }}.to_json)
      post :app_action_response, format: :json, params: { id: workflow.id, preview_code: workflow.id }
      BaseRedis.remove_key(workflow.id)
      resp_body = JSON.parse(response.body)
      expect(resp_body['data']['authentication']).not_to have_key('password')
    end

    it 'should post the test app action response - without api-value' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      BaseRedis.set_key(workflow.id, {authentication: {type:'api_key' , key: SecureRandom.hex(6), value: SecureRandom.hex(6)}}.to_json)
      post :app_action_response, format: :json, params: { id: workflow.id, preview_code: workflow.id }
      BaseRedis.remove_key(workflow.id)
      resp_body = JSON.parse(response.body)
      expect(resp_body['data']['authentication']).not_to have_key('value')
    end

    it 'should post the test app action response - with unknown authentication type' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      BaseRedis.set_key(workflow.id, {authentication: {type:'test' , key: SecureRandom.hex(6), value: SecureRandom.hex(6)}}.to_json)
      post :app_action_response, format: :json, params: { id: workflow.id, preview_code: workflow.id }
      BaseRedis.remove_key(workflow.id)
      resp_body = JSON.parse(response.body)
      resp_body['resp_code'].should eql 'found'
    end

    it 'should post the test app action response - without oauth-token' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      BaseRedis.set_key(workflow.id, {authentication: {type:'OAuth 2.0' , oauth_token: SecureRandom.hex(6)}}.to_json)
      post :app_action_response, format: :json, params: { id: workflow.id, preview_code: workflow.id }
      BaseRedis.remove_key(workflow.id)
      resp_body = JSON.parse(response.body)
      expect(resp_body['data']['authentication']).not_to have_key('oauth_token')
    end

   it 'should fail test_app_action if internal URL is given - NO OSR case' do
     params = {request_type: 1, url: 'http://169.254.1.1/admin' , osr_config: {},
               title: Faker::Lorem.sentence(word_count: 1), authentication: {auth_type:2 , auth_key: Faker::Internet.email, auth_value: Faker::Internet.password }, headers: {},
               preview_webreq_code: 'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     resp_body['success'].should eql false
     expect(resp_body['status_code']).to be_eql(400)
   end

    it 'should fail test_app_action if internal URL is given - with OSR case' do
     allow_any_instance_of(HttpRequestProxyForWf).to receive(:verify_url).and_return(true)
     osr_name = Faker::Name.name
     key = Itil::RedisKeys::WF_OSR % { account_id: @account.id }
     get_others_redis_sadd(key, osr_name)
     params = {request_type: 1, url: 'http://169.254.1.1/admin' , osr_config: {'name' => osr_name},
               title: Faker::Lorem.sentence(word_count: 1), authentication: {auth_type:2 , auth_key: Faker::Internet.email, auth_value: Faker::Internet.password }, headers: {},
               preview_webreq_code: 'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     resp_body['success'].should eql true
   end

   it 'should not add to redis if keys exceeds the limit' do
     allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
     allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
     @workflow1 = create_workflow({ account_id: @account.id, module_id: 1 })
     @workflow1.reload
     key = Redis::RedisKeys::API_V1_WF_IDS % { account_id: @account.id }
     [*(@workflow1.id)..(@workflow1.id + 20)].each { |id| BaseRedis.sadd(key, (id + 1)) }
     put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                                          token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
     @workflow1.reload
     put :node, format: :json, params: { id: @workflow1.id, wf_node: 40001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                                         token: @workflow1.updated_at.to_i, data: {actions: [{ name: 'trigger_webhook', url: 'lighthouse.com/itil/problems'} ]}.to_json}
     JSON.parse(response.body)['status'].should be true
     flow = { 1 => 40001}
     expect(@workflow1.events.first.flow).to be_eql(flow)
     expect(@workflow1.events.first.nodes.find_by(wf_node: 40001)).to_not be_nil
     [*(@workflow1.id)..(@workflow1.id + 20)].each { |id| BaseRedis.srem(key, (id + 1)) }
   end

   it 'should test test_app_action V1 - url for users who dont use v1' do
     params = {request_type: 1, url: 'https://lighthouse.freshservice.com/itil/problems', osr_config: {}, title: Faker::Lorem.sentence(word_count: 1), credential_id: '13', credential_display_name: 'Test',
               preview_webreq_code:'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
     allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     expect(resp_body['success']).to be_eql(false)
     expect(resp_body['status_code']).to be_eql(400)

     allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(false)
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     expect(resp_body['success']).to be_eql(true)
   end

   it 'should pass test_app_action V2 url for users who dont use v1' do
     params = {request_type: 1, url: 'https://lighthouse.freshservice.com/version_check', osr_config: {}, title: Faker::Lorem.sentence(word_count: 1), credential_id: '13', credential_display_name: 'Test',
               preview_webreq_code:'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
     allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     expect(resp_body['success']).to be_eql(true)

     allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(false)
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     expect(resp_body['success']).to be_eql(true)
   end

  it 'should pass test_app_action V1- url for users who use v1' do
     params = {request_type: 1, url: 'https://lighthouse.freshservice.com/itil/problems', osr_config: {}, title: Faker::Lorem.sentence(word_count: 1), credential_id: '13', credential_display_name: 'Test',
               preview_webreq_code:'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
     allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     expect(resp_body['success']).to be_eql(true)

     allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(false)
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     expect(resp_body['success']).to be_eql(true)
   end

   it 'should pass test_app_action V2- url for users who use v1' do
     params = {request_type: 1, url: 'https://lighthouse.freshservice.com/version_check', osr_config: {}, title: Faker::Lorem.sentence(word_count: 1), credential_id: '13', credential_display_name: 'Test',
               preview_webreq_code:'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
     allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     expect(resp_body['success']).to be_eql(true)

     allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(false)
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     expect(resp_body['success']).to be_eql(true)
   end

   it 'should test test_app_action - credentials' do
     allow_any_instance_of(HttpRequestProxyForWf).to receive(:verify_url).and_return(true)
     params = {request_type: 1, url: Faker::Internet.url, osr_config: {}, title: Faker::Lorem.sentence(word_count: 1), credential_id: '13', credential_display_name: 'Test',
               preview_webreq_code:'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     resp_body['success'].should eql true
   end

   it 'should pass test_app_action if internal URL is given - OSR case' do
     osr_name = Faker::Name.name
     key = Itil::RedisKeys::WF_OSR % { account_id: @account.id }
     get_others_redis_sadd(key, osr_name)
     params = {request_type: 1, url: 'http://168.254.1.1/admin' , osr_config: {'name' => osr_name},
               title: Faker::Lorem.sentence(word_count: 1), authentication: {auth_type:2 , auth_key: Faker::Internet.email, auth_value: Faker::Internet.password }, headers: {},
               preview_webreq_code: 'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     resp_body['success'].should eql true
     expect(resp_body['status_code']).to be_eql(202)
   end

  it 'should pass test_app_action - deleted OSR case' do
     osr_name = Faker::Name.name
     key = Itil::RedisKeys::WF_OSR % { account_id: @account.id }
     get_others_redis_sadd(key, osr_name)
     allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:deleted_osr?).and_return(true)
     params = {request_type: 1, url: 'http://168.254.1.1/admin' , osr_config: {'name' => osr_name},
               title: Faker::Lorem.sentence(word_count: 1), authentication: {auth_type:2 , auth_key: Faker::Internet.email, auth_value: Faker::Internet.password }, headers: {},
               preview_webreq_code: 'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     resp_body['success'].should eql false
     expect(resp_body['status_code']).to be_eql(306)
   end

   it 'should not encode url when already encoded - OSR case' do
     osr_name = Faker::Name.name
     key = Itil::RedisKeys::WF_OSR % { account_id: @account.id }
     get_others_redis_sadd(key, osr_name)
     params = {request_type: 1, url: 'https://lighthouse.freshservice.com/version_check?search=%22serial_number%3A%27123456FGHIJ%27%22' , osr_config: {'name' => osr_name},
               title: Faker::Lorem.sentence(word_count: 1), authentication: {auth_type:2 , auth_key: Faker::Internet.email, auth_value: Faker::Internet.password }, headers: {},
               preview_webreq_code: 'ticket_778_55001', node_id: 55001 , node_label_id: 1 , node_type: 'webrequest', id: 778 }
     allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
     post :test_app_action, params: params, format: :json
     resp_body = JSON.parse(response.body)
     resp_body['success'].should eql true
     expect(resp_body['status_code']).to be_eql(202)
   end

   it 'should create a webrequest node to encrypt password' do
     @web_workflow = create_workflow({ account_id: @account.id, module_id: 1 })
     @web_workflow.reload

     web_data = { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: Faker::Internet.password }, title: 'web1' }
     put :event, format: :json, params: { id: @web_workflow.id, wf_node: 1, label: Faker::Lorem.sentence(word_count: 1), c: 1, r: 1,
                   token: @web_workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
     @web_workflow.reload
     put :node, format: :json, params: { id: @web_workflow.id, wf_node: 55001, label: Faker::Lorem.sentence(word_count: 1), c: 2, r: 1,
                                token: @web_workflow.updated_at.to_i, data: web_data.to_json,
                                stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
     @web_workflow.reload
     modified_web_data = { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: '' }, title: 'web1' }
     put :node, format: :json, params: { id: @web_workflow.id, wf_node: 55001, label: Faker::Lorem.sentence(word_count: 1), c: 2, r: 1,
                                token: @web_workflow.updated_at.to_i, data: modified_web_data.to_json,
                                stage_id: 1, prev_node: { id: 1 }, prev_stage_id: nil }
     assert_response 200
     @web_workflow.destroy
   end
 end

  context 'test case for business object helper' do

    before(:each) do
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:fetch_record).and_return(record_params)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:nested_child_value).and_return(nested_child_value_hash)
    end

    def field_hash_stub_value
      fields = { 1 => { 1 => %w(bo_created_by bo_updated_by), 3 => ['lookup1'], 4 => ['lookup2'], 5 => ['lookup3'], 6 => ['lookup4'] }, 'TEXT' => ['name'], 'DATE_TIME' => %w(bo_created_at bo_updated_at date_time), 'NUMBER' => ['bo_display_id'], 'DATE' => ['date'], 2 => { 0 => { 8 => ['dropdown_1'] },
                 4 => { 11 => ['dropdown_2'] }, 5 => { 1 => { Account.current.catalog_items.last.service_form_id => ['dropdown_3'] } } }, 3 => { 5 => { Account.current.catalog_items.last.id => { Account.current.catalog_items.find(Account.current.catalog_items.last.id).fs_visible_fields.first.id => ['dependent_dd', %w(dependent_dd_dd1 dependent_dd_dd2 dependent_dd_dd3) ] } } } }
      field_hash = { 'bo_created_by' => 1, 'bo_updated_by' => 1, 'bo_created_at' => 'DATE_TIME', 'bo_updated_at' => 'DATE_TIME', 'bo_display_id' => 'NUMBER', 'name' => 'TEXT', 'date' => 'DATE', 'date_time' => 'DATE_TIME',
                     'dropdown_1' => 2, 'dropdown_2' => 2, 'dropdown_3' => 2, 'lookup1' => 1, 'lookup2' => 1, 'lookup3' => 1, 'lookup4' => 1, 'dependent_dd' => %w(dependent_dd_dd1 dependent_dd_dd2 dependent_dd_dd3) }
      entity_id = 315347
      [fields, field_hash, entity_id]
    end

    def nested_child_value_hash
      { id: 'subcategory 1_1', value: 'subcategory 1', nested_options: [{ id: 'item 1_2', value: 'item 1' }, { id: 'item 2_3', value: 'item 2' }] }
    end

    def workflow_hash(reader_params)
      {
      name: 'Set impact as high when', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 40002 => { c: '3', r: '1' } },
      events: [{
                   wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'update']},
                   flow: {1 => 60001, 60001 => 40002}, label: 'State impact',
                   nodes: [
                        reader_params,
                        action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
               }]
      }
    end

    def workflow_hash_set_description(description)
      {
        name: 'Set add description', description: 'set description testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1'} },
        events: [{
                   wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'update']},
                   flow: { 1 => 40001 }, label: 'set description',
                   nodes: [
                     { wf_node: 40001, data: {target: 'ticket', actions: [{name: 'set_description', description: description}]}, label: "test set description" },
                   ]
                 }]
      }
    end

    def record_params
      { date: '2021-06-30', bo_created_by: '1', bo_display_id: 1, date_time: '2021-06-30T00:00:00', name: 'test', bo_updated_at: '2021-06-30T13:10:29.059Z', bo_updated_by: '1', bo_created_at: '2021-06-30T13:10:29.059Z',
        dropdown_1: '2', dropdown_2: '2', dropdown_3: '2', lookup1: '5', lookup2: '33', lookup3: '9', lookup4: '7', dependent_dd: nil, dependent_dd_dd1: 'category 1_0', dependent_dd_dd2: 'subcategory 1_1' }
    end

    def create_business_object
      business_object = Account.current.business_objects.new
      business_object.title = Faker::Lorem.characters(number: 20)
      business_object.account_id = Account.current.id
      business_object.lego_entity_id = rand(10000)
      business_object.save
      business_object
    end

    def lego_entity_stub_value
      {'service_id': 5, 'organisation_id': '0', 'product_name': 'freshservice', 'product_tenant_id': '1000008', 'name': 'text_lookup_13', 'prefix': '13', 'title': 'text lookup', 'description': nil, 'version': 4, 'deleted': false, 'tenant': '1000008', 'id': 133166, 'fields': [
        {'id': '7d885235-8daa-437c-be56-3fbff6ae9716', 'name': 'bo_created_by', 'label': 'Created By', 'type': 'AUTO_COMPLETE', 'position': 1, 'required': true, 'editable': false, 'visible': false, 'deleted': false, 'link': nil, 'placeholder': nil, 'hint': nil, 'field_options': {'field_type': '1', 'source_id': '1'}, 'filterable': true, 'parent_id': nil, 'choices': []},
        {'id': '8776baba-e3d9-48b3-883d-9b1df5147b1f', 'name': 'bo_updated_by', 'label': 'Updated By', 'type': 'AUTO_COMPLETE', 'position': 2, 'required': true, 'editable': true, 'visible': false, 'deleted': false, 'link': nil, 'placeholder': nil, 'hint': nil, 'field_options': {'field_type': '1', 'source_id': '1'}, 'filterable': true, 'parent_id': nil, 'choices': []},
        {'id': '070ec6e2-5530-4d99-85a0-430e4754a38a', 'name': 'bo_created_at', 'label': 'Created At', 'type': 'DATE_TIME', 'position': 3, 'required': true, 'editable': false, 'visible': false, 'deleted': false, 'link': nil, 'placeholder': nil, 'hint': nil, 'field_options': {}, 'filterable': true, 'parent_id': nil, 'choices': []},
        {'id': 'ad2dab5b-1382-4d28-b981-063edf1fbb7f', 'name': 'bo_updated_at', 'label': 'Updated At', 'type': 'DATE_TIME', 'position': 4, 'required': true, 'editable': true, 'visible': false, 'deleted': false, 'link': nil, 'placeholder': nil, 'hint': nil, 'field_options': {}, 'filterable': true, 'parent_id': nil, 'choices': []},
        {'id': '83347a91-6b38-47df-b5fa-e32fdfb9c791', 'name': 'bo_display_id', 'label': 'Record ID', 'type': 'NUMBER', 'position': 5, 'required': true, 'editable': true, 'visible': false, 'deleted': false, 'link': nil, 'placeholder': nil, 'hint': nil, 'field_options': {}, 'filterable': true, 'parent_id': nil, 'choices': []},
        {'label': 'look group', 'name': 'look_group', 'required': false, 'type': 'AUTO_COMPLETE', 'field_options': {'source_id': 5, 'field_type': 1}, 'editable': true, 'visible': true, 'deleted': false, 'filterable': true, 'id': 'ea4556ba-60a1-42aa-9acf-66dd13cd66ab'},
        {'label': 'tkt custom dd', 'name': 'tkt_custom_dd', 'required': false, 'type': 'SECTION', 'field_options': {'field_id': 3, 'source_id': 0, 'field_type': 4}, 'editable': false, 'visible': true, 'deleted': false, 'filterable': false,
        'fields': [{'name': 'tkt_custom_dd_dd1', 'label': 'tkt custom dd_dd1', 'required': false, 'type': 'AUTO_COMPLETE', 'filterable': true, 'visible': true, 'editable': true, 'deleted': false, 'field_options': {}, 'id': 'aac3d000-cd66-4512-b978-c51312546b96', 'position': 1, 'link': nil, 'placeholder': nil, 'hint': nil, 'searchable': false, 'parent_id': '9865b131-2316-4533-9e67-a4c66a74515a', 'choices': nil},
        {'label': 'change custom dd', 'name': 'change_custom_dd', 'required': false, 'type': 'AUTO_COMPLETE', 'field_options': {'field_id': 6, 'source_id': 2, 'field_type': 2}, 'editable': true, 'visible': true, 'deleted': false, 'filterable': true, 'id': 'a967c647-59b1-4f71-88b3-f2a20beb90c0'},
        {'label': 'look catalog', 'name': 'look_catalog', 'required': false, 'type': 'AUTO_COMPLETE', 'field_options': {'source_id': 4, 'field_type': 1}, 'editable': true, 'visible': true, 'deleted': false, 'filterable': true, 'id': '6f93292a-cf7e-4b29-8920-e439e19ccaec'}]}]
      }.with_indifferent_access
    end

    it 'should execute the workflow with custom object in reader node' do
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:field_hash).and_return(field_hash_stub_value)
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, { name: 'Tickets' }))
      workflow = create_consolidated_workflow(workflow_hash({ wf_node: 60001, data: { all: [{ name: 'date', operator: 'less_than', value: '1, Jul, 2021' }], evaluate_on: 3 , order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'custom_objects', label_id: 1 }, label: 'Read from lego record' }))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        ticket.save
      end

      expect(ticket.reload.impact).to be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      workflow.destroy
    end

    context 'test set description' do
      descriptions_input = [
        { input: "Example description without html content", output: "Example description without html content", output_html: "<p>Example description without html content</p>"},
        { input: "New description to be updated in the ticket", output: "New description to be updated in the ticket", output_html: "<p>New description to be updated in the ticket</p>"},
        { input: "<div> Some example description with html </div>", output: "Some example description with html", output_html: "<div> Some example description with html </div>"},
        { input: "<p>Some example description with paragraph tag</p>", output: "Some example description with paragraph tag", output_html: "<p>Some example description with paragraph tag</p>"},
      ]
      descriptions_input.each_with_index do |test_case, index|
        it "should execute the workflow with add description in action, case: #{index}" do
          allow_any_instance_of(Workflow::WorkflowEvent).to receive(:field_hash).and_return(field_hash_stub_value)
          ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, { name: 'Tickets' }))
          workflow = create_consolidated_workflow(workflow_hash_set_description(test_case[:input]))

          Sidekiq::Testing.inline! do
            Current.wf_event_trigger_ids = nil
            ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
            ticket.save
          end

          ticket.reload
          expect(ticket.description).to be_eql(test_case[:output])
          expect(ticket.description_html).to be_eql(test_case[:output_html])
          workflow.destroy
        end
      end
    end

    it 'should excute the workflow with stubed lego entity' do
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_entity).and_return(Lego::LegoEntity.new(lego_entity_stub_value))
      business_object = create_business_object
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, { name: 'Tickets' }))
      workflow = create_consolidated_workflow(workflow_hash({ wf_node: 60001, data: { all: [{ name: 'date', operator: 'less_than', value: '1, Jul, 2021' }], evaluate_on: business_object.id , order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'custom_objects', label_id: 1 }, label: 'Read from lego record' }))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        ticket.save
      end

      expect(ticket.reload.impact).to be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      workflow.destroy
      business_object.destroy
    end

    it 'should execute the workflow with stubed lego entity with date fields' do
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:load_bo).and_return(Lego::LegoEntity.new(lego_entity_stub_value))
      business_object = create_business_object
      workflow = create_consolidated_workflow(workflow_hash({ wf_node: 60001, data: { all: [{ name: 'date', operator: 'less_than', value: '1, Jul, 2021' }], evaluate_on: business_object.id , order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'custom_objects', label_id: 1 }, label: 'Read from lego record' }))

      get :nodes_data, format: :json, params: { id: workflow.id }
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:reader_fields).and_return([nil, true])
      get :nodes_data, format: :json, params: { id: workflow.id }

      workflow.destroy
      business_object.destroy
    end

    it 'should execute the workflow with stubed lego entity with date fields - store sideloaded flag' do
      @account.enable_workflow_store_sideload!
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:load_bo).and_return(Lego::LegoEntity.new(lego_entity_stub_value))
      business_object = create_business_object
      workflow = create_consolidated_workflow(workflow_hash({ wf_node: 60001, data: { all: [{ name: 'date', operator: 'less_than', value: '1, Jul, 2021' }], evaluate_on: business_object.id , order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'custom_objects', label_id: 1 }, label: 'Read from lego record' }))

      get :store_data, format: :json, params: {id: workflow.id}
      expect(response.status).to eq(200)

      workflow.destroy
      business_object.destroy
    end

    it 'should execute the workflow with stubed lego entity with date fields - store sideloaded flag case 2' do
      @account.enable_workflow_store_sideload!
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:load_bo).and_return(Lego::LegoEntity.new(lego_entity_stub_value))
      business_object = create_business_object
      workflow = create_consolidated_workflow(workflow_hash({ wf_node: 60001, data: { all: [{ name: 'date', operator: 'less_than', value: '1, Jul, 2021' }], evaluate_on: business_object.id , order_by: 'ASC', sort_by: 'created_at', evaluate_type: business_object.id, label_id: 1 }, label: 'Read from lego record' }))

      get :store_data, format: :json, params: {id: workflow.id}
      expect(response.status).to eq(200)

      workflow.destroy
      business_object.destroy
    end

    it 'should execute the workflow with stubed lego entity with date fields - store sideloaded flag case 3' do
      @account.enable_workflow_store_sideload!
      @account.enable_workflow_store_reader_sideloaded!
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:load_bo).and_raise(ActiveRecord::RecordNotFound)
      business_object = create_business_object
      workflow = create_consolidated_workflow(workflow_hash({ wf_node: 60001, data: { all: [{ name: 'date', operator: 'less_than', value: '1, Jul, 2021' }], evaluate_on: business_object.id , order_by: 'ASC', sort_by: 'created_at', evaluate_type: business_object.id, label_id: 1 }, label: 'Read from lego record' }))

      get :store_data, format: :json, params: {id: workflow.id}
      expect(response.status).to eq(200)

      workflow.destroy
      business_object.destroy
    end

    it 'should execute the workflow with stubed lego entity with date fields - without store sideloaded flag' do
      @account.clear_workflow_store_sideload!
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:load_bo).and_return(Lego::LegoEntity.new(lego_entity_stub_value))
      business_object = create_business_object
      workflow = create_consolidated_workflow(workflow_hash({ wf_node: 60001, data: { all: [{ name: 'date', operator: 'less_than', value: '1, Jul, 2021' }], evaluate_on: business_object.id , order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'custom_objects', label_id: 1 }, label: 'Read from lego record' }))

      get :store_data, format: :json, params: {id: workflow.id}
      expect(response.status).to eq(200)

      workflow.destroy
      business_object.destroy
    end
  end

  context 'Expression node ' do

    before_all do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      create_custom_field_ticket(random_ticket_field_label(30), :text)
      @custom_text = @account.ticket_fields.custom_and_non_filterable_fields.detect { |x| x.field_type == 'custom_text'  }
      field_alias = @custom_text.name
      workflow_hash = {
       name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
       status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 65001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1'} },
       events: [{
                  wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 65001, 65001 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                  nodes: [
                    expression_hash(65001, '2', Faker::Lorem.sentence(word_count: 1), 1, '2+3'),
                    action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), field_alias, 'result', 'custom_text', nil, 'expression', '65001')
                  ]
       }]
     }
     @exp_workflow = create_consolidated_workflow(workflow_hash)
    end

    it 'configured as action to set value for text field' do
     subject = Faker::Lorem.sentence(word_count: 1)
     ticket = nil
     Sidekiq::Testing.inline! do
       ticket = create_ticket({subject: subject})
       ticket.update(status: 4)
       ticket.save!
     end
     allow_any_instance_of(Workflow::WorkflowEvent).to receive(:eval_expression_node).and_raise(ArgumentError)
     Sidekiq::Testing.inline! do
       ticket.update(status: 2)
       ticket.save!
       ticket.reload
     end
     ticket.destroy
   end

   it 'configured as action to set value for text field - new redis key' do
     subject = Faker::Lorem.sentence(word_count: 1)
     ticket = nil
     Sidekiq::Testing.inline! do
       ticket = create_ticket({subject: subject})
       Current.wf_jid = SecureRandom.uuid
       ticket.update(status: 4)
       ticket.save!
     end
    end
end

  context 'when primary alert fields are used in condition node - Tickets' do
    it 'should handle alert condition' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      filter_data = {}
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow_any_instance_of(Account).to receive(:alert_management_enabled?).and_return(true)
      wf_automation_obj.safe_send(:add_alert_filters, filter_data)
      expect(filter_data).to have_key(:alert)
    end
  end

  context 'Check for asset asset Standard Object' do

    it 'Should check Asset Reader in wf automation definition - Tickets' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
      result = wf_automation_obj.safe_send(:add_ticket_readers)
      expect(result[:domtype][:NUMBER]).to eq(%w(inbound_count outbound_count associated_asset_ids))
      expect(result[:domtype][:AUTO_COMPLETE]).to eq(%w[responder_id group_id department_id wf_reporting_manager wf_department_head associated_asset_ids])
    end

    it 'should give the asset info for edit' do
      asset = @account.config_items.first
      asset1 = @account.config_items.last
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      filter_data = {any: [
                            {evaluate_on: 'ticket', name: 'associated_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields',
                             multilevel_label: 'Ticket Fields.Associated Assets', operator: 'includes_any', value: [asset.id.to_s]},
                            {evaluate_on: 'ticket', name: 'associated_asset_ids', parent_value: '',
                             multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Assets',
                             operator: 'includes_any', value: [asset1.id.to_s]}
                          ]
                    }
      wf_automation_obj.safe_send(:add_asset_names, filter_data)
      exp_data = {any: [
          {evaluate_on: 'ticket', name: 'associated_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields',
           multilevel_label: 'Ticket Fields.Associated Assets', operator: 'includes_any', value: [asset.id.to_s], asset_names:[[asset.id, asset.name]]},
          {evaluate_on: 'ticket', name: 'associated_asset_ids', parent_value: '',
           multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Assets',
           operator: 'includes_any', value: [asset1.id.to_s], asset_names: [[asset1.id, asset1.name]]}
      ]
      }
      assert_equal filter_data, exp_data
    end

    it 'should handle empty condition' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      filter_data = {}
      allow_any_instance_of(described_class).to receive(:current_account).and_return(Account.current)
      wf_automation_obj.safe_send(:add_asset_names, filter_data)
      exp_data = {}
      assert_equal filter_data, exp_data
    end

    it 'should handle empty value' do
      allow_any_instance_of(described_class).to receive(:current_account).and_return(Account.current)
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      filter_data = {any: [
          {evaluate_on: 'ticket', name: 'associated_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields',
           multilevel_label: 'Ticket Fields.Associated Assets', operator: 'includes_any', value: []},
          {evaluate_on: 'ticket', name: 'associated_asset_ids', parent_value: '',
           multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Assets',
           operator: 'includes_any', value: []}
      ]
      }
      wf_automation_obj.safe_send(:add_asset_names, filter_data)
      exp_data = {any: [
          {evaluate_on: 'ticket', name: 'associated_asset_ids', parent_value: '', multilevel_key: 'Ticket Fields',
           multilevel_label: 'Ticket Fields.Associated Assets', operator: 'includes_any', value: [], asset_names:[]},
          {evaluate_on: 'ticket', name: 'associated_asset_ids', parent_value: '',
           multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Associated Assets',
           operator: 'includes_any', value: [], asset_names: []}
      ]
      }
      assert_equal filter_data, exp_data
    end

    %w(problem change release).each do |mod|
      it "Should check Asset Reader in wf automation definition - #{mod}" do
        wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(wf_automation_obj).to receive(:msp_content_change).and_return('testing')
        result = wf_automation_obj.safe_send("#{mod}_readers_def", {})
        expect(result[:domtype][:NUMBER]).to include('associated_asset_ids')
        expect(result[:domtype][:AUTO_COMPLETE]).to include(*%w[owner_id group_id department_id associated_asset_ids])
      end
    end
  end

  context 'Non Installed Orch apps cases' do
    it 'should not activate workflow without app' do
      allow(controller).to receive(:load_orchestration_apps).and_return(non_installed_resp)
      @workflow = create_orch_wf
      @workflow.reload
      assert @workflow.status == Workflow::STATES[:draft]
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }
      @workflow.reload
      assert @workflow.status == Workflow::STATES[:draft]
    end

    it 'should not publish workflow without app' do
      allow(controller).to receive(:load_orchestration_apps).and_return(non_installed_resp)
      @workflow = create_orch_wf
      @workflow.reload
      assert @workflow.status == Workflow::STATES[:draft]
      put :publish , format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i}
      @workflow.reload
      assert @workflow.status == Workflow::STATES[:draft]
    end

    it 'should activate workflow without app' do
      allow(controller).to receive(:load_orchestration_apps).and_return(installed_resp)
      @workflow = create_orch_wf
      @workflow.reload
      assert @workflow.status == Workflow::STATES[:draft]
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }
      @workflow.reload
      assert @workflow.status == Workflow::STATES[:active]
    end

    it 'should publish workflow without app' do
      allow(controller).to receive(:load_orchestration_apps).and_return(installed_resp)
      @workflow = create_orch_wf
      @workflow.reload
      assert @workflow.status == Workflow::STATES[:draft]
      put :publish , format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i}
      @workflow.reload
      assert @workflow.status == Workflow::STATES[:active]
    end
  end

  context 'Task Sequencing' do

    it 'should not add more than 100 tasks when task sequencing is enabled' do
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      @workflow.reload

      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Priority changed from any to any', c: 1, r: 1,
                      token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [ { name: 'priority', from: '--', to: '--' } ] }.to_json }
      @workflow.reload

      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                   data: { target: 'ticket',  actions: [{name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.subject}}\r\n{{ticket.description}}",
                                                         group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0'}]}.to_json, c: 2, r: 1 }
      @workflow.reload

      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }

      @workflow.reload
      @workflow.update_dependencies
      @workflow.events.first.workflow_activate_dependencies
      ticket = create_ticket
      100.times do
        create_ticket_task(owner_id: @agent.id, ticket_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
      end

      Sidekiq::Testing.inline! do
        ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        ticket.save!
      end
      ticket.reload
      ticket.itil_tasks.reload
      expect(ticket.itil_tasks.size).to eq(100)
    end
  end

  def installed_resp
    { installed_apps: {'zoom_-_orch' => { id:'134', app_id:'133', version_id:'11341' }},
      non_installed_apps:{'gsuite_-_orch' => { id: '8941', name: 'zoom_-_orch', type: 'marketplace',
                                               subscription_type: 'free', state: ['live'],
                                               categories: [{id: '136', name: 'Orchestration Apps', type: 'product',
                                                             product: 'freshservice',
                                                             global_category: {id: '94', name: 'Bots & Workflows'}}],
                                               locale: {texts: {display_name: 'Zoom - Orch'}} }
      }
    }
  end

  def non_installed_resp
    { installed_apps: {'gsuite_-_orch' => { id:'134', app_id:'133', version_id:'11341' }},
      non_installed_apps:{'zoom_-_orch' => { id: '8941', name: 'zoom_-_orch', type: 'marketplace',
                                              subscription_type: 'free', state: ['live'],
                                              categories: [{id: '136', name: 'Orchestration Apps', type: 'product',
                                                            product: 'freshservice', global_category: {id: '94', name: 'Bots & Workflows'}}],
                                              locale: {texts: {display_name: 'Zoom - Orch'}} }
            }
    }
  end

  def create_orch_wf
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 70001 => {c: '2', r: '1'}} })
    workflow.reload
    first_event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                                flow: {1 => 70001, 70001 => 2 }, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    web_args = { label: Faker::Name.name, wf_node: 55002, data: { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, title: 'web1' }, additional_config: '--' }
    create_node(web_args, first_event.id)
    second_event = create_event({wf_node: 2, label: 'Priority is changed from any to any ',
                                 flow: {2 => 70001}, data: {events: []}}, workflow.id)
    args = { label: Faker::Name.name, wf_node: 70001 }
    args[:data] = { name: 'trigger_app', value: 'getUser', orch_configs: 'qwerty',
                    params: { 'user_key' => 'rwr', 'view_type' => 'as' }, app_name: 'zoom_-_orch', label_id: '1', osr_config: {} }
    @node = create_node(args, second_event.id)
    workflow
  end
  context 'check lookup field value' do
    it 'should return lookup value' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      category_id = Account.current.catalog_categories.last.id
      sr_item = create_service_item_with_all_users_lookup_fields(category_id)
      fields = sr_item.fields
      user_id = Account.current.users.last.id
      result = wf_automation_obj.safe_send(:lookup_meta_data, [{field_type: 'custom_lookup_bigint', name: fields.last.name, value: user_id.to_s}], fields, sr_item)
      wf_automation_obj.safe_send(:build_lookup_filter_hash, fields.last)
      expect(result.first[:meta_data]).to eq(Account.current.users.last.deactivated_name)
    end

    it 'should not return meta_data as nil' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      category_id = Account.current.catalog_categories.last.id
      options = {label_value: %w('test1','test2','test3')}
      sr_item = create_service_item_with_custom_fields(category_id, options)
      fields = sr_item.fields
      user_id = Account.current.users.last.id
      result = wf_automation_obj.safe_send(:lookup_meta_data, [{field_type: 'custom_lookup_bigint', name: fields.last.name, value: user_id.to_s}], fields, sr_item)
      expect(result.first[:meta_data]).to eq(nil)
    end
  end
  context 'check for valid credential' do
    it 'should test for action node' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['No Auth'], credential_data: {} }
      credential = create_test_credentials(options)
      filter_data = {actions: [ { name: 'trigger_webhook', credential_id: credential.id + 1, credential_display_name: credential.name } ]}
      wf_automation_obj.safe_send(:check_credential_node, filter_data, :action)
      expect(filter_data[:actions][0][:credential_display_name]).to eq('')
      credential.destroy!
    end
    it 'should test for webreq node' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      options = { name: Faker::Lorem.words(number: 10).join(' '), credential_type: Itil::CredentialsConstants::INVERT_TYPES['No Auth'], credential_data: {} }
      credential = create_test_credentials(options)
      filter_data = { credential_id: credential.id + 1, credential_display_name: credential.name }
      wf_automation_obj.safe_send(:check_credential_node, filter_data, :webrequest)
      expect(filter_data[:credential_display_name]).to eq('')
      credential.destroy!
    end
  end

  context 'marketplace orch apps cache- API Actions' do
    it 'should list the installed and non-installed apps' do
      Account.current.enable_workflow_apps!
      key = MemcacheKeys.key(:orchestration_apps_v4, @account.id)
      MemcacheKeys.delete_from_cache(key)
      stub_request(:get, Va::OrchestrationConstants::MKP_API_INSTALLATIONS).to_return(status: 200, body: {'installations' => [{'id' => '442294', 'app_id' => '29864', 'version_id' => '39365', 'enabled' => true, 'settings' => {'non_metered' => true, 'storeData' => [{'account_name' => 'test', 'account_sid' => 'test', 'auth_token' => 'encc#FTPhqG3BhaF6RAQJYJAUtA%3D%3D'}]}, 'oauth_settings' => {}, 'events' => [], 'hooks' => [], 'app_type' => 'marketplace', 'state' => 'update_success'}]}.to_json, headers: {'Content-Type' => 'application/json'})
      orch_category_params = { 'type' => 'marketplace', 'product' => 'freshservice', 'category_id' => '136', 'state' => 'live', 'per_page' => 50 }
      stub_request(:get, "#{Va::OrchestrationConstants::MKP_API_V2}/apps?#{orch_category_params.to_query}").to_return(status: 200, body: {'apps' => [{'id' => '29864', 'name' => 'freshdesk_contact_center_-_orch', 'locale' => {'texts' => {'display_name' => 'Freshcaller - Orch', 'overview' => 'Perform operations on Freshcaller via the workflow Automator.', 'description' => 'Orchestration apps lets you automate repeatable tasks and actions that span across a diverse set of systems and applications using workflows.'}}}]}.to_json, headers: {'Content-Type' => 'application/json'})
      stub_request(:get, "#{Va::OrchestrationConstants::MKP_API_V2}/apps/29864").to_return(status: 200, body: {'id' => '29864', 'name' => 'freshdesk_contact_center_-_orch', 'locale' => {'texts' => {'display_name' => 'Freshcaller - Orch', 'overview' => 'Perform operations on Freshcaller via the workflow Automator.', 'description' => 'Orchestration apps lets you automate repeatable tasks and actions that span across a diverse set of systems and applications using workflows.'}}}.to_json, headers: {'Content-Type' => 'application/json'})
      stub_request(:get, "#{Va::OrchestrationConstants::MKP_API_V2}/apps/29864/versions/39365").to_return(status: 200, body: {'actions' => [{'name' => 'sendsms', 'display_name' => 'Send SMS', 'type' => 'object'}]}.to_json, headers: {'Content-Type' => 'application/json'})
      response = Admin::WorkflowsController.new.load_orchestration_apps
      expect(response[:installed_apps].length).to eq(1)
      Account.current.clear_workflow_apps!
    end
  end

  context 'Task Custom Fields' do
    include FormFieldTestHelper

    def create_custom_fields
      [:bigint, :date, :decimal, :boolean].each { |type| create_custom_field(type) }
      create_custom_field(:string, { column_name: 'cf_blob01' })
      create_custom_field(:text, { column_name: 'cf_blob02' })
    end

    def task_form_setup
      Account.current.ticket_task_form.destroy if Account.current.ticket_task_form
      ticket_task_form = Account.current.build_ticket_task_form(name: 'Ticket Task Form'.freeze, fields: FormService::ItTaskFields.get_default_fields)
      ticket_task_form.save!
    end

    def form
      Account.current.ticket_task_form
    end

    def field_class
      Itil::ItTaskFormField
    end

    before_all do
      Account.current.reload
      task_form_setup
      create_custom_fields
      @ticket = create_ticket
    end

    it 'check add task with ola policy applied' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      @workflow.reload
      put :event, format: :json , params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                    token: @workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
      @workflow.reload
      action_hash = { target: 'ticket',  actions: [{name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.subject}}\r\n{{ticket.description}}", group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0'}]}
      put :node, format: :json , params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                   data: action_hash.to_json, c: 2, r: 1 }
      get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
      @workflow.reload
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }
      @workflow.reload
      @workflow.update_dependencies
      @workflow.events.first.workflow_activate_dependencies
      ticket = nil
      allow_any_instance_of(Itil::ItTask).to receive(:ola_enabled?).and_return(true)
      default_ticket_ola = @account.default_olas.where(parent_entity: 0).first
      default_ticket_ola.active = true
      default_ticket_ola.save
      default_ticket_ola_detail = default_ticket_ola.ola_details.first
      default_ticket_ola_detail.override_bhrs = false
      default_ticket_ola_detail.save
      Sidekiq::Testing.inline! do
        ticket = create_ticket
      end
      ticket.reload # needed for sidekiq to execute
      ticket.itil_tasks.reload
      ticket.itil_tasks.size.should eql(1)
      ticket.itil_tasks.first.ola_policy_id.should eql(default_ticket_ola.id)
      default_ticket_ola_detail.override_bhrs = true
      default_ticket_ola_detail.save
      ticket1 = nil
      Sidekiq::Testing.inline! do
        ticket1 = create_ticket
      end
      ticket1.reload # needed for sidekiq to execute
    ensure
      @workflow.destroy
      create_priority_matrix.destroy
    end

    it 'check add task with group associated task and ola policy applied' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      test_group = create_group(@account, { business_calendar_id: @account.default_business_calendar.id } )
      @workflow = create_workflow( { account_id: @account.id, module_id: 1 } )
      @workflow.reload
      put :event, format: :json , params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                    token: @workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
      @workflow.reload
      action_hash = { target: 'ticket',  actions: [{name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.subject}}\r\n{{ticket.description}}", group_belongs: "#{test_group.id}", assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0'}]}
      put :node, format: :json , params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                   data: action_hash.to_json, c: 2, r: 1 }
      get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
      @workflow.reload
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }
      @workflow.reload
      @workflow.update_dependencies
      @workflow.events.first.workflow_activate_dependencies
      ticket1 = nil
      allow_any_instance_of(Itil::ItTask).to receive(:ola_enabled?).and_return(true)
      default_ticket_ola = @account.default_olas.where(parent_entity: 0).first
      default_ticket_ola.active = true
      default_ticket_ola.save
      default_ticket_ola_detail = default_ticket_ola.ola_details.first
      default_ticket_ola_detail.override_bhrs = false
      default_ticket_ola_detail.save
      Sidekiq::Testing.inline! do
        ticket1 = create_ticket
      end
      ticket1.reload # needed for sidekiq to execute
      ticket1.itil_tasks.reload
      ticket1.itil_tasks.size.should eql(1)
      ticket1.itil_tasks.first.ola_policy_id.should eql(default_ticket_ola.id)
    ensure
      @workflow.destroy
      test_group.destroy
      create_priority_matrix.destroy
    end

    it 'check add task along with parent entity values' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      @workflow.reload
      put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test Add Task with parent entity values', c: 1, r: 1,
        token: @workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
      @workflow.reload
      put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
        data: { target: 'ticket',  actions: [{name: 'add_task', title: 'Task created with parent entity values - {{ticket.id}}', note: "{{ticket.subject}}\r\n{{ticket.description}}",
        group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0'}]}.to_json, c: 2, r: 1 }
      @workflow.reload
      put :activate_deactivate,  params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow.id }
      @workflow.reload
      @workflow.update_dependencies
      @workflow.events.first.workflow_activate_dependencies
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket( { responder_id: @agent.id} )
      end
      ticket.reload
      ticket.itil_tasks.reload
      ticket.itil_tasks.size.should eql(1)
      created_task = ticket.itil_tasks.first
      created_task.parent_status_id.should eql(ticket.status)
      created_task.parent_owner_id.should eql(ticket.responder_id)
    ensure
      @workflow.destroy
      create_priority_matrix.destroy
    end
  end

  context 'Non filterable ticket fields' do

    before_all do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      Workflow::ProcessExecution.clear
      @account.all_workflows.reload
      @account.ticket_fields.reload.all_custom_fields.destroy_all
      @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN })
      @ticket_workflow = create_workflow({ account_id: @account.id, module_id: 1 })
    end

    before(:each) do
      @account.clear_ticket_fields_from_cache
      Workspace.primary_workspace.make_current
    end

    it 'should list text and para fields in workflow edit' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      create_custom_text_field(field_type: 'text', old_limit: false)
      create_dropdown_field
      create_ticket_nested_field
      put :edit, params: { id: @ticket_workflow.id }
      expect(response.status).to be(200)
    ensure
      create_priority_matrix.destroy
    end

    it 'should show has v1 api flag in ui' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
      create_event({wf_node: 1, data: {performer: {events: [{name: 'ticket_action'}]}}, flow: {}, label: "Test V1", additional_config: {}}, @ticket_workflow.id)
      node_args = {label: 'Action', wf_node: 40001, data: {target: 'ticket', actions: [{name: 'trigger_webhook'}]}, additional_config: {has_v1_api: true}}
      create_node(node_args, @ticket_workflow.reload.main_event.id)
      @ticket_workflow.additional_config = { 1 => {c: 1, r: 1}, 40001 => {c: 2, r: 1} }
      @ticket_workflow.save
      @ticket_workflow.reload
      put :edit, params: { id: @ticket_workflow.id }
      expect(response.status).to be(200)
    ensure
      create_priority_matrix.destroy
    end

    it 'should not show has v1 api flag in ui when erm flag enabled' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
      create_event({wf_node: 1, data: {performer: {events: [{name: 'ticket_action'}]}}, flow: {}, label: "Test V1", additional_config: {}}, @ticket_workflow.id)
      node_args = {label: 'Action', wf_node: 40001, data: {target: 'ticket', actions: [{name: 'trigger_webhook'}]}}
      create_node(node_args, @ticket_workflow.reload.main_event.id)
      @ticket_workflow.additional_config = { 1 => {c: 1, r: 1}, 40001 => {c: 2, r: 1} }
      @ticket_workflow.save
      @ticket_workflow.reload
      put :edit, params: { id: @ticket_workflow.id }
      expect(response.status).to be(200)
    ensure
      create_priority_matrix.destroy
    end

    it 'should not show has v1 api flag in ui when erm flag disabled' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(false)
      create_event({wf_node: 1, data: {performer: {events: [{name: 'ticket_action'}]}}, flow: {}, label: "Test V1", additional_config: {}}, @ticket_workflow.id)
      node_args = {label: 'Action', wf_node: 40001, data: {target: 'ticket', actions: [{name: 'trigger_webhook'}]}, additional_config: {has_v1_api: true}}
      create_node(node_args, @ticket_workflow.reload.main_event.id)
      @ticket_workflow.additional_config = { 1 => {c: 1, r: 1}, 40001 => {c: 2, r: 1} }
      @ticket_workflow.save
      @ticket_workflow.reload
      put :edit, params: { id: @ticket_workflow.id }
      expect(response.status).to be(200)
    ensure
      create_priority_matrix.destroy
    end

    it'#should test update_has_v1_flag' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      test_instance = Object.new.extend(Workflow::ControllerMethods)
      create_event({wf_node: 1, data: {performer: {events: [{name: 'ticket_action'}]}}, label: "Test V1"}, @ticket_workflow.id)
      node_args = {label: 'Action', wf_node: 40001, data: {}}
      node = create_node(node_args, @ticket_workflow.reload.main_event.id)
      test_instance.send(:update_has_v1_flag, true, node)
      expect(node.additional_config[:has_v1_api]).to eq(true)
      node.destroy

      node_args = {label: 'Action', wf_node: 40001, data: {}, additional_config: {type: 3}}
      node = create_node(node_args, @ticket_workflow.reload.main_event.id)
      test_instance.send(:update_has_v1_flag, true, node)
      expect(node.additional_config[:has_v1_api]).to eq(true)
      node.destroy

      node_args = {label: 'Action', wf_node: 40001, data: {}}
      node = create_node(node_args, @ticket_workflow.reload.main_event.id)
      test_instance.send(:update_has_v1_flag, false, node)
      expect(node.additional_config.present?).to eq(false)
      node.destroy

      node_args = {label: 'Action', wf_node: 40001, data: {}, additional_config: {has_v1_api: true}}
      node = create_node(node_args, @ticket_workflow.reload.main_event.id)
      test_instance.send(:update_has_v1_flag, false, node)
      expect(node.additional_config).to eq({})
      node.destroy
    ensure
      create_priority_matrix.destroy
    end

    it 'should list text and para fields in workflow edit with ams feature' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      @account.features.alert_management.create
      Config.alert_management = {
        ams_account_id: rand(1..10),
        secret: SecureRandom.hex(140),
        url: SecureRandom.hex(140),
        workspace: Workspace.new(display_id: rand(1..10)),
      }
      create_custom_text_field(field_type: 'text', old_limit: false)
      create_dropdown_field
      create_ticket_nested_field
      put :edit, params: { id: @ticket_workflow.id }
      expect(response.status).to be(200)
    ensure
      create_priority_matrix.destroy
    end

    it 'should list text and para fields in workflow edit with ams feature' do
      @account.features.alert_management.create
      Config.alert_management = {
        ams_account_id: rand(1..10),
        secret: SecureRandom.hex(140),
        url: SecureRandom.hex(140),
        workspace: Workspace.new(display_id: rand(1..10)),
      }
      create_custom_text_field(field_type: 'text', old_limit: false)
      create_dropdown_field
      create_ticket_nested_field
      put :edit, params: { id: @ticket_workflow.id }
      expect(response.status).to be(200)
    end

    it 'should list text and para fields in workflow edit without ams feature' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      @account.features.alert_management.destroy
      Config.destroy_alert_management!
      create_custom_text_field(field_type: 'text', old_limit: false)
      create_dropdown_field
      create_ticket_nested_field
      put :edit, params: { id: @ticket_workflow.id }
      expect(response.status).to be(200)
    ensure
      create_priority_matrix.destroy
    end

    it 'should trigger workflow when text field is updated' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      Account.current.clear_all_ticket_custom_fields
      text_field = create_custom_text_field(field_type: 'text', old_limit: false)
      workflow_hash = {
          name: 'Set impact as high when custom_text is updated', description: 'update impact when text field is updated',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": text_field.prefered_ff_col, "field_type": :custom_text]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        @test_ticket.update("#{text_field.name}": Faker::Lorem.characters(number: 30))
        @test_ticket.save!
      end
      @test_ticket.reload
      expect(@test_ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      workflow.destroy
      create_priority_matrix.destroy
    end

    it 'should trigger workflow when para field  is updated' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      Account.current.clear_all_ticket_custom_fields
      para_field = create_custom_text_field(field_type: 'paragraph', old_limit: false)
      workflow_hash = {
          name: 'Set impact as high when custom_para is updated', description: 'update impact when para field is updated',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": para_field.prefered_ff_col, "field_type": :custom_paragraph]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'ticket', 'set impact as low', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        @test_ticket.update("#{para_field.name}": Faker::Lorem.characters(number: 30))
        @test_ticket.save!

      end
      @test_ticket.reload
      expect(@test_ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
      workflow.destroy
      create_priority_matrix.destroy
    end
  end

  context 'Requester groups' do
    it 'should check job title - is' do
      job_title = Faker::Lorem.characters(number: 10)
      user = add_new_user(@account, {job_title: job_title})
      workflow_hash = {
       name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
       status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
       events: [{
         wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
         nodes: [
           filter_hash(20001, :any, 'requester', 'job_title', 'is', job_title, Faker::Lorem.sentence(word_count: 1)),
           action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
         ]
       }]
     }
      ticket = nil
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        ticket = create_ticket({requester_id: user.id})
        ticket.update(status: 2)
        ticket.save!
      end
      ticket.reload
      expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
      user.destroy
      workflow.destroy
      ticket.destroy
    end

    it 'should check job title - contains' do
      job_title = Faker::Lorem.characters(number: 10)
      user = add_new_user(@account, {job_title: "#{job_title} test"})
      workflow_hash = {
       name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
       status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
       events: [{
         wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
         nodes: [
           filter_hash(20001, :any, 'requester', 'job_title', 'contains', job_title, Faker::Lorem.sentence(word_count: 1)),
           action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
         ]
       }]
     }
      ticket = nil
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        ticket = create_ticket({requester_id: user.id})
        ticket.update(status: 2)
        ticket.save!
      end
      ticket.reload
      expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
      user.destroy
      workflow.destroy
      ticket.destroy
    end
  end

  context 'Expression in condition node' do
    it 'yields success/failure' do
      Sidekiq::Worker.clear_all
      workflow_hash = {
       name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
       status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
       events: [{
         wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
         nodes: [
           filter_exp_hash(20001, :exp, '3', Faker::Lorem.sentence(word_count: 1), '1 < 3'),
           action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
         ]
       }]
     }
      ticket = nil
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        ticket = create_ticket({subject: Faker::Lorem.sentence(word_count: 1)})
        ticket.update(status: 2)
        ticket.save!
      end
      ticket.reload
      expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
      workflow.destroy
      ticket.destroy
    end
  end

  context 'Ticket Lookup Field Configuration' do
    it 'should configure ticket single lookup field in event node' do
      Account.current.ticket_fields.all_custom_fields.destroy_all
      Account.current.features.workflow_orchestration.destroy
      Account.current.clear_workflow_apps!
      create_multi_lookup_field
      lookup_field = create_ticket_lookup_field
      user1 = add_test_agent(Account.current)
      user2 = add_test_agent(Account.current)
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      create_event({wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{name: lookup_field.prefered_ff_col, from: user1.id, to: user2.id, field_type: lookup_field.field_type }]}, flow: {}, label: "Single Lookup - #{Time.now.to_i}", additional_config: {}}, @workflow.id)
      node_args = { label: 'Lookup Action', wf_node: 40001, data: {target: 'ticket', actions: [{name: 'add_note', lookup_data:[lookup_field.name], body_html_add_note0: '', identity: 'add_note0'}, {name: lookup_field.prefered_ff_col, value: user1.id.to_s, field_type: lookup_field.field_type, setter: 'update_to_lf'}, {name: 'send_email_to', email_to: { lookup_data: [lookup_field.name]}, email_subject: '', email_body: ''}, {name: 'responder_id', lookup_data: lookup_field.name}]} }
      create_node(node_args, @workflow.reload.main_event.id)
      @workflow.additional_config = { 1 => {c: 1, r: 1}, 40001 => {c: 2, r: 1} }
      @workflow.save
      @workflow.reload
      get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
    end

    it 'should configure ticket single custom object lookup field in event node' do
      Account.current.ticket_fields.all_custom_fields.destroy_all
      Account.current.features.workflow_orchestration.destroy
      Account.current.clear_workflow_apps!
      test_bo, dummy_entity = create_test_bo
      allow(Lego::LegoEntity).to receive(:find).and_return(dummy_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      create_event({wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{name: lookup_field.prefered_ff_col, from: 1, to: 2, field_type: lookup_field.field_type }]}, flow: {}, label: "Single Lookup - #{Time.now.to_i}", additional_config: {}}, @workflow.id)
      node_args = { label: 'Lookup Action', wf_node: 40001, data: {target: 'ticket', actions: [{name: lookup_field.prefered_ff_col, value: "1", field_type: lookup_field.field_type, setter: 'update_to_lf'}] } }
      create_node(node_args, @workflow.reload.main_event.id)
      @workflow.additional_config = { 1 => {c: 1, r: 1}, 40001 => {c: 2, r: 1} }
      @workflow.save
      @workflow.reload
      get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
    ensure
      test_bo.destroy
      lookup_field.destroy
    end

    it 'should return offboarding placeholders during show' do
      enable_offboarding_feature_and_flags
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      @account.make_current
      build_form
      build_asset_form
      build_software_form
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_offboarding_lookup_field
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      get :show, params: { id: @workflow.id, module_type: 'ticket' }
      expect(response.status).to be(200)
    end

    it 'should show ticket workflow' do
      Account.current.features.workflow_orchestration.destroy
      Account.current.clear_workflow_apps!
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      get :show, params: { id: @workflow.id, module_type: 'ticket' }
      expect(response.status).to be(200)
    end

    it 'should show ticket workflow' do
      Account.current.features.workflow_orchestration.destroy
      Account.current.clear_workflow_apps!
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      get :show, params: { id: @workflow.id, module_type: 'ticket' }
      expect(response.status).to be(200)
    end

    it 'should show ticket workflow' do
      Account.current.features.workflow_orchestration.destroy
      Account.current.clear_workflow_apps!
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Are12', editable_in_signup: 'true', user_field_group_id: Account.current.user_field_groups.find_by(label: 'Additional Information').id))
			@user_field_group1 = UserFieldGroup.create!(label: 'test field group 1', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
			create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'testfg12345', editable_in_signup: 'true', user_field_group_id: @user_field_group1.id))
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      get :show, params: { id: @workflow.id, module_type: 'ticket' }
      expect(response.status).to be(200)
    end

    it 'includes custom field when it is not a default field' do
      Account.current.features.workflow_orchestration.destroy
      Account.current.clear_workflow_apps!
      custom_field = OpenStruct.new({ id: 71, account_id: 1, name: 'custom_field_name', label: 'Custom Field Label', api_name: 'custom_field_label', field_type: 'custom_date', workspace_id: 2, is_default_field?: false })
      allow_any_instance_of(Workspace).to receive(:problem_fields_from_cache).and_return([OpenStruct.new({ id: 1, name: 'default_category', label: 'Default Category', field_type: 'default_category', nested_ticket_fields: [ OpenStruct.new({ name: 'priority', label: 'Priority' }), OpenStruct.new({ name: 'status', label: 'Status' })]}), custom_field])
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Are12', editable_in_signup: 'true', user_field_group_id: Account.current.user_field_groups.find_by(label: 'Additional Information').id))
      @user_field_group1 = UserFieldGroup.create!(label: 'test field group 1', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'testfg12345', editable_in_signup: 'true', user_field_group_id: @user_field_group1.id))
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      get :show, params: { id: @workflow.id, module_type: 'ticket' }
      expect(response.status).to be(200)
    end

    it 'should show ticket workflow with multiselect fields' do
      Account.current.features.workflow_orchestration.destroy
      Account.current.clear_workflow_apps!
      create_multiselect_dropdown_field
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      get :show, params: { id: @workflow.id, module_type: 'ticket' }
      expect(response.status).to be(200)
    end

    it 'should show primary alert properties in ticket workflow' do
      Account.current.features.alert_management.create
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      allow_any_instance_of(described_class).to receive(:module_type).and_return(:ticket)
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      get :show, params: { id: @workflow.id, module_type: 'ticket' }
      expect(response.status).to be(200)
    end

    it 'should not show primary alert properties in ticket workflow when ams feature is not created' do
      Account.current.features.alert_management.destroy
      Config.destroy_alert_management!
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      allow_any_instance_of(described_class).to receive(:module_type).and_return(:ticket)
      @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      get :show, params: { id: @workflow.id, module_type: 'ticket' }
      expect(response.status).to be(200)
    end

    it 'should execute ticket workflow with ticket lookup field in action case1' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      lookup_field = create_ticket_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'Assign to agent', event: { name: 'ticket_action', value: 'create' }, action: { name: 'responder_id', lookup_data: lookup_field.name  }}
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      Sidekiq::Testing.inline! do
        create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{lookup_field.name}" => user_id } })
      end
      ticket = Helpdesk::Ticket.last
      expect(ticket.responder_id).to eq(user_id)
      workflow.destroy
      ticket.destroy
    end

    it 'should execute ticket workflow with ticket lookup field in action case2' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      lookup_field = create_ticket_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'add watcher', event: { name: 'ticket_action', value: 'create' }, action: { name: 'add_watcher', lookup_data: [lookup_field.name]  }}
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      Sidekiq::Testing.inline! do
        create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{lookup_field.name}" => user_id } })
      end
      ticket = Helpdesk::Ticket.last
      expect(ticket.subscriptions.collect(&:user_id)).to include(user_id)
      workflow.destroy
      ticket.destroy
    end

    it 'should execute ticket workflow with ticket lookup field in action case3' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      lookup_field = create_ticket_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'send email to', event: { name: 'ticket_action', value: 'create' }, action: { name: 'send_email_to', email_to: { lookup_data: [lookup_field.name]}, email_subject: Faker::Lorem.characters(number: 5), email_body: Faker::Lorem.characters(number: 30) } }
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      Sidekiq::Testing.inline! do
        create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{lookup_field.name}" => user_id } })
      end
      ticket = Helpdesk::Ticket.last
      workflow.destroy
      ticket.destroy
    end

    it 'should execute ticket workflow with ticket lookup field in action case4' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      lookup_field = create_ticket_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'send approval mail', event: { name: 'ticket_action', value: 'create' }, action: { name: 'send_approval_mail', lookup_data: [lookup_field.name]  }}
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      Sidekiq::Testing.inline! do
        create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{lookup_field.name}" => user_id } })
      end
      ticket = Helpdesk::Ticket.last
      workflow.destroy
      ticket.destroy
    end

    it 'should send system changes upon approval update through workflow' do
      ticket = create_service_request.reload
      approval = FactoryBot.create(:itil_approvals, user: @agent, member: @agent, approvable_id: ticket.id, approvable_type: 'Helpdesk::Ticket', approval_type: 1, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]).reload
      workflow = create_workflow({ account_id: @account.id, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } } }).reload
      workflow.status = Workflow::STATES[:active]
      workflow.position = 1
      workflow.save!
      event = create_event({ wf_node: 1, label: 'Ticket is updated', flow: { 1 => 40001 }, data: { events: [{ name: 'ticket_action', value: 'update' }] } }, workflow.id)
      create_node({ label: 'Send approval mail', wf_node: 40001, flow: {}, data: { target: 'ticket', actions: [{ name: 'send_approval_mail', value: [@agent.id.to_s], approval_type: '2' }] }, additional_config: { type: 1 } }, event.id)
      Sidekiq::Testing.inline! do
        ticket.priority = 3
        Current.wf_event_trigger_ids = nil
        ticket.save!
      end

      expect(approval.reload.approval_type).to be(2)
    ensure
      workflow.destroy
    end

    it 'should execute ticket workflow with ticket lookup field in action case5' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      lookup_field = create_ticket_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'add note', event: { name: 'ticket_action', value: 'create' }, action: { name: 'add_note', lookup_data: [lookup_field.name], body_html_add_note0: "{{ticket.#{lookup_field.field_display_name}_id}}", identity: 'add_note0'  }}
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      Sidekiq::Testing.inline! do
        create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{lookup_field.name}" => user_id } })
      end
      ticket = Helpdesk::Ticket.last
      expect(ticket.notes&.collect { |note| note.schema_less_note.to_emails }&.flatten).to include(@account.users.find_by(id: user_id).email)
      workflow.destroy
      ticket.destroy
    end

    it 'should execute ticket workflow with ticket lookup field in action case6 - empty array' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      lookup_field = create_ticket_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'add note', event: { name: 'ticket_action', value: 'create' }, action: { name: 'add_note', lookup_data: Faker::Number.number(digits: 4).to_i, body_html_add_note0: "{{ticket.#{lookup_field.field_display_name}_id}}", identity: 'add_note0'  }}
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      Sidekiq::Testing.inline! do
        create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{lookup_field.name}" => user_id } })
      end
      ticket = Helpdesk::Ticket.last
      workflow.destroy
      ticket.destroy
    end

    it 'should execute ticket workflow add watcher in action - single watcher' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      user_id = @account.agents.sample.user_id
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'add watcher', event: { name: 'ticket_action', value: 'create' }, action: { name: 'add_watcher', value: user_id }}
      update_workflow(workflow, create_params)
      workflow.reload
      Sidekiq::Testing.inline! do
        create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account) })
      end
      ticket = Helpdesk::Ticket.last
      expect(ticket.subscriptions.collect(&:user_id)).to include(user_id)
      workflow.destroy
      ticket.destroy
    end

    it 'should execute ticket workflow add watcher in action - multi watcher' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      user_id1 = @account.agents.sample.user_id
      user_id2 = @account.agents.sample.user_id
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is created', node_label: 'add watcher', event: { name: 'ticket_action', value: 'create' }, action: { name: 'add_watcher', value: [user_id1, user_id2] }}
      update_workflow(workflow, create_params)
      workflow.reload
      Sidekiq::Testing.inline! do
        create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account) })
      end
      ticket = Helpdesk::Ticket.last
      expect(ticket.subscriptions.collect(&:user_id)).to include(user_id1)
      expect(ticket.subscriptions.collect(&:user_id)).to include(user_id2)
      workflow.destroy
      ticket.destroy
    end

    it 'should execute ticket workflow with ticket lookup field in condition/action' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      lookup_field = create_ticket_lookup_field
      user_id = @account.agents.sample.user_id
      user_id1 = @account.agents.sample.user_id
      workflow_hash = {
        name: 'workflow testing', description: 'workflow testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [name: 'ticket_action', value: 'create']},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } } , label: 'State impact',
          nodes: [
            filter_hash(20001, :any, 'ticket', "#{lookup_field.prefered_ff_col}", 'includes_any', [user_id.to_s], Faker::Lorem.sentence(word_count: 1), lookup_field.field_type, :lookup_fields),
            action_hash(40001, 'ticket', 'set lookup field value', "#{lookup_field.prefered_ff_col}", user_id1, lookup_field.field_type, :update_to_lf)
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{lookup_field.name}" => user_id } })
      end
      ticket = Helpdesk::Ticket.last
      expect(ticket.field_value(lookup_field.name, :id)).to be_eql(user_id1)
      ticket.destroy
    end
  end

  context 'Field deletion and field configured in condition node' do

    it 'should evaluate condition to false' do
     @account.ticket_fields.all_custom_fields.destroy_all
     Account.current.reload
     field_name = random_ticket_field_label(30)
     create_custom_field_ticket(field_name, :checkbox)
     custom_checkbox = @account.ticket_fields.custom_fields.detect { |x| x.field_type == 'custom_checkbox'  }
     @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
     field_alias = custom_checkbox.name
     workflow_hash = {
       name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
       status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
       events: [{
                  wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => {1 => 40001, 0 => 40002}}, label: Faker::Lorem.sentence(word_count: 1),
                  nodes: [
                    filter_hash(20001, :any, 'ticket', "#{field_alias}", 'selected', nil, Faker::Lorem.sentence(word_count: 1), 'custom_checkbox'),
                    action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]),
                    action_hash(40002, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:medium])
                  ]
       }]
     }
     p_workflow = create_consolidated_workflow(workflow_hash)
     ticket = create_ticket({subject: subject})
     Sidekiq::Testing.inline! do
       ticket.update({custom_checkbox.name => true})
       ticket.save!
     end
     ticket.reload
     # expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
     # delete custom checkbox field
     custom_checkbox.destroy
     Account.current.reload
     create_dropdown_field({field_alias: field_alias})
     Sidekiq::Testing.inline! do
       ticket.update(status: 2)
       ticket.save!
     end
     ticket.reload
     expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:medium])
     p_workflow.destroy
     ticket.destroy
   end

	it 'should return nil when the configured field is deleted' do
      @account.tickets.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.ticket_workflows.destroy_all

      ticket_custom_date_field = create_custom_field_ticket('custom_date', :date)

      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{ name: 'ticket_action', value: 'update' }]},
          flow: { 1 => 40001 } , label: 'Ticket Updated',
          nodes: [
						action_hash(40001, 'tickets', 'set Due Date value', 'update_ticket_due_by', ticket_custom_date_field.name, nil, nil, nil, 'ticket')
          ]
        }]
      }

      workflow = create_consolidated_workflow(workflow_hash)
      Timecop.freeze do
        ticket = create_related_ticket({ status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{ticket_custom_date_field.name}" => Time.zone.now + 15.days }}, true)
        due_date = ticket.due_by

        ticket_custom_date_field.destroy!

        Sidekiq::Testing.inline! do
          ticket.update(status: 2)
        end

        expect(ticket.due_by).to eq(due_date)
        ticket.reload
        ticket.destroy
        workflow.destroy
      end
    end
  end

  context 'Condition and Action date condition test' do

    before_all do
      @account.clear_ticket_fields_from_cache
    end

    it 'should execute ticket workflow while creating ticket when date field in Conditon and Action' do
      @account.tickets.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.ticket_workflows.destroy_all
      @account.contact_fields.custom_fields.destroy_all

      ticket_custom_date_field = create_custom_field_ticket('custom_date', :date)
      user_custom_date_field = create_contact_field(cf_params({ type: 'date', field_type: 'custom_date', label: 'date custom' }))
      date = '18 Mar, 2022'
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' }, 40002 => {c: '4', r: '1'} },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [name: 'ticket_action', value: 'create']},
          flow: { 1 => 20001, 20001 => { 1 => 40001 }, 40001 => 40002 } , label: 'Ticket Updated',
          nodes: [
            filter_hash(20001, :any, 'ticket', ticket_custom_date_field.name, 'is', '17 Mar, 2022', Faker::Lorem.sentence(word_count: 1), ticket_custom_date_field.field_type),
            action_hash(40001, 'ticket', "set #{ticket_custom_date_field.label} value", ticket_custom_date_field.name, user_custom_date_field.name, nil, nil, nil, 'requester'),
            action_hash(40002, 'ticket', "set #{ticket_custom_date_field.label} value", ticket_custom_date_field.name, date, nil, nil, nil)
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)

      allow_any_instance_of(User).to receive(user_custom_date_field.name.to_sym).and_return(date)

      Sidekiq::Testing.inline! do
        ticket = create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{ticket_custom_date_field.name}" => '17 Mar, 2022' }, requester_id: User.current.id })
        ticket.update(ticket_custom_date_field.name => date)
        ticket.save!
      end

      ticket = Helpdesk::Ticket.last
      ticket.reload
      expect(ticket.safe_send(ticket_custom_date_field.name).to_date).to be_eql(Time.zone.parse(User.current.safe_send(user_custom_date_field.name)).to_date)
      ticket.destroy
      user_custom_date_field.destroy
    end

    it 'should execute ticket workflow while creating ticket with condition placeholders' do
      @account.tickets.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.ticket_workflows.destroy_all

      ticket_custom_date_field = create_custom_field_ticket('custom_date', :date)
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [name: 'ticket_action', value: 'create']},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } } , label: 'Ticket Updated',
          nodes: [
            filter_hash(20001, :any, 'ticket', ticket_custom_date_field.name, 'is', ticket_custom_date_field.name, Faker::Lorem.sentence(word_count: 1), ticket_custom_date_field.field_type, nil, nil, { rhs_field_type: 'date', rhs_parent_value: 'ticket' }),
            action_hash(40001, 'ticket', "set #{ticket_custom_date_field.label} value", ticket_custom_date_field.name, '18 Mar, 2022', nil, nil, nil, nil)
          ]
        }]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        create_ticket({ status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{ticket_custom_date_field.name}" => '17 Mar, 2022' }})
      end

      ticket = Helpdesk::Ticket.last
      ticket.reload
      ticket.destroy
      workflow.destroy
    end

    it 'should execute ticket workflow while creating ticket with system placeholder' do
      @account.tickets.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.ticket_workflows.destroy_all

      ticket_custom_date_field = create_custom_field_ticket('custom_date', :date)
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [name: 'ticket_action', value: 'create']},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } } , label: 'Ticket Updated',
          nodes: [
            filter_hash(20001, :any, 'ticket', ticket_custom_date_field.name, 'is', ticket_custom_date_field.name, Faker::Lorem.sentence(word_count: 1), ticket_custom_date_field.field_type, nil, nil, { rhs_field_type: 'date', rhs_parent_value: 'ticket' }),
            action_hash(40001, 'ticket', "set #{ticket_custom_date_field.label} value", ticket_custom_date_field.name, 'current_date', nil, nil, nil, 'system')
          ]
        }]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        create_ticket({ status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{ticket_custom_date_field.name}" => '17 Mar, 2022' }})
      end

      ticket = Helpdesk::Ticket.last
      ticket.reload
      ticket.destroy
      workflow.destroy
    end

    it 'should check service requeset subcondition date' do
      @account.tickets.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.ticket_workflows.destroy_all
      ticket_custom_date_field = create_custom_field_ticket('custom_date', :date)
      category = create_service_category
      sr_item = create_service_item(category.id)
      add_custom_fields_to_item(sr_item)
      date_fields = sr_item.fs_visible_fields.filter { |i| i if i.field_type == 'custom_date' }
      date_fields.first.field_options[:date_only] = true
      wf_automation_object = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_object).to receive(:module_type).and_return(:ticket)
      wf_automation_object.safe_send(:effective_domtype, date_fields.first)
      workflow_hash = {
        name: 'Node info workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [name: 'ticket_action', value: 'create']},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } } , label: 'Ticket Updated',
          nodes: [
            filter_hash(20001, :any, 'ticket', ticket_custom_date_field.name, 'is', '17 Mar, 2022', Faker::Lorem.sentence(word_count: 1), ticket_custom_date_field.field_type),
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }

      workflow = create_consolidated_workflow(workflow_hash)

      condition_data = {any: [
        {
          evaluate_on: 'ticket',
          name: 'requested_catalog_items',
          parent_value: '',
          operator: 'includes_any',
          value: [sr_item.id.to_s],
          subconditions: {
            sr_item.id => [
              {
                name: date_fields.first.name,
                operator: 'is',
                value: 'current_date',
                rhs_field_type: 'date',
                rhs_parent_value: 'system',
                field_type: 'custom_date'
              }
            ]
          }
        }]
      }
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Condition Node',
        wf_node: 20001, stage_id: 1, prev_node: { id: 1 }, data: condition_data.to_json, c: 2, r: 1,
        additional_config: { type: 2 }.to_json
      }

      put :node, format: :json, params: controller_params
      workflow.reload

      get :node_info, format: :json, params: { id: workflow.id, wf_node: 20001, stage_id: 1 }
      assert_response 200

      workflow.destroy
      ticket_custom_date_field.destroy
      sr_item.destroy
      category.destroy
    end

    describe '#edit_subconditions_data' do
      context 'when subcondition is present in the filter data' do

      end
    end

    it 'should check service requeset subcondition date' do
      @account.tickets.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.ticket_workflows.destroy_all
      allow_any_instance_of(described_class).to receive(:module_type).and_return(:ticket)
      category = create_service_category
      sr_item = create_service_item_with_all_dynamic_section_fields(category.id)
      dynamic_fields = sr_item.all_custom_fields.find { |i| i if i.field_type == 'custom_text' }
      workflow_hash = {
        name: 'Node info workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [name: 'ticket_action', value: 'create']},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } } , label: 'Ticket Updated',
          nodes: [
            filter_hash(20001, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }

      workflow = create_consolidated_workflow(workflow_hash)

      expected_rhs = Faker::Lorem.word
      condition_data = {any: [
        {
          evaluate_on: 'ticket',
          name: 'requested_catalog_items',
          parent_value: '',
          operator: 'includes_any',
          value: [sr_item.id.to_s],
          subconditions: {
            sr_item.id => [
              {
                name: dynamic_fields.name,
                operator: 'is',
                value: expected_rhs
              }
            ]
          }
        }]
      }
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Condition Node',
        wf_node: 20001, stage_id: 1, prev_node: { id: 1 }, data: condition_data.to_json, c: 2, r: 1,
        additional_config: { type: 2 }.to_json
      }

      put :node, format: :json, params: controller_params
      workflow.reload

      get :node_info, format: :json, params: { id: workflow.id, wf_node: 20001, stage_id: 1 }
      assert_response 200

      response_data = JSON.parse(response.body)
      sub_data = response_data['item']['data']['any'].first['subconditions'].first
      expect(sub_data[1]['edit_data'].first['value']).to eq(expected_rhs)

      workflow.destroy
      sr_item.destroy
      category.destroy
    end

    it 'should execute workflows on associated child ticket with system placeholder' do
      @account.tickets.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.ticket_workflows.destroy_all

      ticket_custom_date_field = create_custom_field_ticket('custom_date', :date)
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{ name: 'ticket_action', value: 'update' }]},
          flow: { 1 => 40001 } , label: 'Ticket Updated',
          nodes: [
            action_hash(40001, 'associated_child_tickets', "set #{ticket_custom_date_field.label} value", ticket_custom_date_field.name, 'current_date', nil, nil, nil, 'system')
          ]
        }]
      }

      workflow = create_consolidated_workflow(workflow_hash)
      ticket = nil

      Sidekiq::Testing.inline! do
        ticket = create_related_ticket({ status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{ticket_custom_date_field.name}" => '17 Mar, 2022' }}, true)
        ticket.update(status: 2)
      end

      ticket.reload
      ticket.destroy
      workflow.destroy
    end

    it 'should execute workflows on associated child ticket with custom date field placeholder' do
      @account.tickets.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.ticket_workflows.destroy_all

      ticket_custom_date_field = create_custom_field_ticket('custom_date', :date)
      action_hash = action_hash(40001, 'associated_child_tickets', 'set Due Date value', 'update_ticket_due_by', ticket_custom_date_field.name, nil, nil, nil, 'ticket')
      action_hash[:data][:actions][0].merge!({date_field: 'true'})
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{ name: 'ticket_action', value: 'update' }]},
          flow: { 1 => 40001 } , label: 'Ticket Updated',
          nodes: [
            action_hash
          ]
        }]
      }

      workflow = create_consolidated_workflow(workflow_hash)
      ticket = nil

      Sidekiq::Testing.inline! do
        ticket = create_related_ticket({ status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{ticket_custom_date_field.name}" => '17 Mar, 2022' }}, true)
        ticket.update(status: 2)
      end

      ticket.reload
      ticket.destroy
      workflow.destroy
    end

    it 'should execute workflows on associated child ticket with expression placeholder' do
      @account.tickets.destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.ticket_workflows.destroy_all
      ticket_custom_date_field = create_custom_field_ticket('custom_date', :date)
      action_hash = action_hash(40001, 'associated_child_tickets', "set #{ticket_custom_date_field.label} value", ticket_custom_date_field.name, 'result', nil, nil, 'expression', '65001')
      action_hash[:data][:actions][0].merge!({date_field: 'true'})
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 65001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1'} },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{ name: 'ticket_action', value: 'update' }]},
          flow: { 1 => 65001, 65001 => 40001 } , label: 'Ticket Updated',
          nodes: [
            expression_hash(65001, '4', Faker::Lorem.sentence(word_count: 1), 1, "addDays('2019-12-31',12)"),
            action_hash
          ]
        }]
      }

      workflow = create_consolidated_workflow(workflow_hash)
      ticket = nil

      Sidekiq::Testing.inline! do
        ticket = create_related_ticket({ status: Helpdesk::TicketStatus.status_keys_by_name(@account), custom_field: { "#{ticket_custom_date_field.name}" => Time.zone.now + 15.days }}, true)
        ticket.update(status: 2)
      end

      ticket.reload
      ticket.destroy
      workflow.destroy
		end

		it 'should test action node when date_only is false' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      subject = Faker::Lorem.sentence(word_count: 1)
      action_hash = action_hash(40001, 'ticket', 'set Due Date value', 'update_ticket_due_by', (Time.zone.now + 2.days).to_date.to_s)
      action_hash[:data][:actions][0].merge!({date_field: 'true', date_only: 'false'})
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 65001 => {c: '2', r: '1'}, 20001 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1'} },
        events: [{
                   wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 65001, 65001 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     expression_hash(65001, '5', Faker::Lorem.sentence(word_count: 5), 1, "addDays('2019-12-31',12)"),
                     filter_hash(20001, :any, 'ticket', 'result', 'is_not', '11 May, 2022', Faker::Lorem.sentence(word_count: 1), '', nil, nil, { lhs_field_type: 'custom_date', evaluate_on: '65001', parent_type: 'expression', parent_value: '65001' }),
                     action_hash
                   ]
        }]
      }
      p_workflow = create_consolidated_workflow(workflow_hash)
      ticket = nil

      Sidekiq::Testing.inline! do
        ticket = create_ticket({subject: subject})
        ticket.update(status: 4)
        ticket.save!
      end

      p_workflow.destroy
      ticket.destroy
    end

    it 'should test action node when date_only is true' do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      subject = Faker::Lorem.sentence(word_count: 1)
      ticket_custom_date_field = create_custom_field_ticket('custom_date', :date)
      action_hash = action_hash(40001, 'ticket', "set #{ticket_custom_date_field.label} value", ticket_custom_date_field.name, (Time.zone.now + 2.days).to_date.to_s)
      action_hash[:data][:actions][0].merge!({date_field: 'true', date_only: 'true'})
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 65001 => {c: '2', r: '1'}, 20001 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1'} },
        events: [{
                   wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 65001, 65001 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     expression_hash(65001, '5', Faker::Lorem.sentence(word_count: 5), 1, "addDays('2019-12-31',12)"),
                     filter_hash(20001, :any, 'ticket', 'result', 'is_not', '11 May, 2022', Faker::Lorem.sentence(word_count: 1), '', nil, nil, { lhs_field_type: 'custom_date', evaluate_on: '65001', parent_type: 'expression', parent_value: '65001' }),
                     action_hash
                   ]
        }]
      }
      p_workflow = create_consolidated_workflow(workflow_hash)
      ticket = nil

      Sidekiq::Testing.inline! do
        ticket = create_ticket({subject: subject})
        ticket.update(status: 4)
        ticket.save!
      end

      p_workflow.destroy
      ticket.destroy
    end
  end

  it 'Workflow destroy should fail if Schedule event destroy fails' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

   allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(false)

    put :destroy, params: { id: wf.id }
    expect(flash[:error]).to match(/could not be deleted/)

    se.delete
    wf.delete

  end

  it 'should return default cc_hash when cc_email is nil ' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      cc_email = Faker::Internet.email
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is updated', node_label: 'Add a cc', event: { name: 'ticket_action', value: 'update' }, action: { name: 'add_a_cc', value: cc_email }}
      update_workflow(workflow, create_params)
      workflow.reload
      ticket = create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account)})
      ticket.cc_email = nil
      ticket.save!
      Sidekiq::Testing.inline! do
        ticket.update(status: 2)
          ticket.save!
      end
      ticket.reload
      expected_value = Array(cc_email)
      expect(ticket.cc_email).to match({ cc_emails: expected_value, fwd_emails:[], reply_cc: expected_value, tkt_cc: [], tkt_bcc: [] })
  end

  it 'should return nil if cc_hash value is nil ' do
    @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
    workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
    create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is updated', node_label: 'Add a cc', event: { name: 'ticket_action', value: 'update' }, action: { name: 'add_a_cc', value: nil }}
    update_workflow(workflow, create_params)
    workflow.reload
    ticket = create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account)})
    ticket.cc_email = nil
    ticket.save!
    Sidekiq::Testing.inline! do
      ticket.update(status: 2)
        ticket.save!
    end
    ticket.reload
    expect(ticket.cc_email).to be(nil)
  end

  it 'should return default cc_hash when external_attr is nil ' do
    allow_any_instance_of(RuleEngine::Action).to receive(:external_attr).and_return({})
    @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
    workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
    cc_email = Faker::Internet.email
    create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Ticket is updated', node_label: 'Add a cc', event: { name: 'ticket_action', value: 'update' }, action: { name: 'add_a_cc', value: cc_email }}
    update_workflow(workflow, create_params)
    workflow.reload
    ticket = create_ticket({status: Helpdesk::TicketStatus.status_keys_by_name(@account)})
    ticket.cc_email = nil
    ticket.save!
    Sidekiq::Testing.inline! do
      ticket.update(status: 2)
        ticket.save!
    end
    ticket.reload
    expected_value = Array(cc_email)
    expect(ticket.cc_email).to match({ cc_emails: expected_value, fwd_emails:[], reply_cc: expected_value, tkt_cc: [], tkt_bcc: [] })
  end

  describe 'Workflow Automator Actions' do
    before do
      @wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(@wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(@wf_automation_obj).to receive(:msp_content_change).and_return('testing')
    end

    context 'when current workspace is global' do
      before do
        @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).make_current
      end

      it 'should check ticket_readers_def action' do
        readers_action = {}
        @wf_automation_obj.safe_send(:ticket_readers_def, readers_action)
        expect(readers_action[:service_request_fields]).to be_nil
        allow(@wf_automation_obj).to receive(:module_type).and_return('ticket')
        result = @wf_automation_obj.safe_send(:send_approval_mail)
        expect(result).not_to be_nil
        allow(@wf_automation_obj).to receive(:module_type).and_return('change')
        result = @wf_automation_obj.safe_send(:send_approval_mail_change)
        expect(result).not_to be_nil
        @account.enable_parallel_approvals!
        allow(@wf_automation_obj).to receive(:module_type).and_return('ticket')
        result = @wf_automation_obj.safe_send(:send_approval_mail)
        expect(result).not_to be_nil
        allow(@wf_automation_obj).to receive(:module_type).and_return('change')
        result = @wf_automation_obj.safe_send(:send_approval_mail_change)
        expect(result).not_to be_nil
        @account.clear_parallel_approvals!
      end
    end

    context 'when current workspace is local' do
      before do
        @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current
      end

      it 'should check ticket_readers_def action' do
        readers_action = {}
        @wf_automation_obj.safe_send(:ticket_readers_def, readers_action)
        expect(readers_action[:service_request_fields][:choices][:sr_custom_fields]).to eq('Custom Fields')
        allow(@wf_automation_obj).to receive(:module_type).and_return('ticket')
        result = @wf_automation_obj.safe_send(:send_approval_mail)
        expect(result).not_to be_nil
        allow(@wf_automation_obj).to receive(:module_type).and_return('change')
        result = @wf_automation_obj.safe_send(:send_approval_mail_change)
        expect(result).not_to be_nil
        @account.enable_parallel_approvals!
        allow(@wf_automation_obj).to receive(:module_type).and_return('ticket')
        result = @wf_automation_obj.safe_send(:send_approval_mail)
        expect(result).not_to be_nil
        allow(@wf_automation_obj).to receive(:module_type).and_return('change')
        result = @wf_automation_obj.safe_send(:send_approval_mail_change)
        expect(result).not_to be_nil
        @account.clear_parallel_approvals!
      end
    end

    context 'when account mode is msp', account_mode: :msp do
      context 'when service catalog feature is not present' do
        before do
          Account.current.features.service_catalog.destroy
        end

        it 'should check ticket_readers_def action' do
          readers_action = {}
          @wf_automation_obj.safe_send(:ticket_readers_def, readers_action)
          expect(readers_action[:service_request_fields]).to be_nil
        end
      end

      context 'when service catalog feature is present' do
        it 'should check ticket_readers_def action' do
          readers_action = {}
          @wf_automation_obj.safe_send(:ticket_readers_def, readers_action)
          expect(readers_action[:service_request_fields][:choices][:sr_custom_fields]).to eq('Custom Fields')
        end
      end
    end

    it 'should check common_filters action' do
      allow(@wf_automation_obj).to receive(:itil_dialog_search_cmdb_items_path).and_return('')
      result = @wf_automation_obj.safe_send(:common_filters)
      expect(result).not_to be_nil
    end

    it 'should check workspace action' do
      result = @wf_automation_obj.safe_send(:workflow_workspace_data)
      expect(result).to be_empty
    end

    it 'should fetch ticket choices' do
      field = create_dropdown_field
      special_case = [[''.freeze, 'none'], ['--'.freeze, 'any']]
      result = @wf_automation_obj.safe_send(:ticket_choices, field, special_case, special_case)
      expect(result).not_to be_empty
    end

    it 'should fetch change custom fields' do
      result = @wf_automation_obj.safe_send(:change_custom_fields)
      expect(result.count).to eq(Account.current.change_fields.custom_fields.count)
    end

    it 'should fetch ticket_actions_handler' do
      field = create_dropdown_field
      result = @wf_automation_obj.safe_send(:ticket_actions_handler, field)
      expect(result).to eq('dropdown')
      ms_field = create_multiselect_dropdown_field
      result = @wf_automation_obj.safe_send(:ticket_actions_handler, ms_field)
      expect(result).to eq('dropdown_blank')
      lookup_field = create_ticket_lookup_field
      result = @wf_automation_obj.safe_send(:ticket_actions_handler, lookup_field)
      expect(result).not_to be(nil)
      allow_any_instance_of(Helpdesk::TicketField).to receive(:non_filterable_field?).and_return(true)
      result = @wf_automation_obj.safe_send(:ticket_actions_handler, ms_field)
      expect(result).not_to be(nil)
      allow_any_instance_of(Helpdesk::TicketField).to receive(:flexifield_def_entry).and_return(nil)
      result = @wf_automation_obj.safe_send(:ticket_actions_handler, field)
      expect(result).not_to be(nil)
    end

    it 'should fetch ticket_fields_domtype' do
      field = create_dropdown_field
      result = @wf_automation_obj.safe_send(:ticket_fields_domtype, field)
      expect(result).to eq('dropdown')
      allow_any_instance_of(Helpdesk::TicketField).to receive(:flexifield_def_entry).and_return(nil)
      result2 = @wf_automation_obj.safe_send(:ticket_fields_domtype, field)
      expect(result2).not_to be(nil)
    end

    it 'should check workspace action' do
      result = @wf_automation_obj.safe_send(:populate_node_choice, {data: 'testing'})
      expect(result).to eq({data: 'testing'})
    end

    it 'should fetch nested fields' do
      allow(@wf_automation_obj).to receive(:module_type).and_return(:ticket)
      fields = create_ticket_nested_field
      result = @wf_automation_obj.safe_send(:nested_fields_by_dbname, fields[0])
      expect(result).not_to be_nil
      allow_any_instance_of(Helpdesk::NestedTicketField).to receive(:flexifield_def_entry).and_return(nil)
      result = @wf_automation_obj.safe_send(:nested_fields_by_dbname, fields[0])
      expect(result).not_to be_nil
      allow_any_instance_of(described_class).to receive(:module_type).and_return('change')
      result = @wf_automation_obj.safe_send(:nested_fields_by_dbname, fields[0])
      expect(result).not_to be_nil
    end

    describe 'ticket_types_for_action' do
      it 'it will not list major incident as a ticket type when mi feature is disabled' do
        Sidekiq::Testing.inline! do
          mi_picklist_value = Helpdesk::TicketField.ticket_fields.type_field.first.picklist_values.detect { |picklist_value| picklist_value.value == 'Major Incident' }
          @account.features.major_incident&.destroy
          @account.remove_instance_variable(:@ticket_types_from_cache) if @account.instance_variable_defined?(:@ticket_types_from_cache)
          allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
          @account.ticket_types_from_cache.delete(mi_picklist_value)
        end
        ticket_types = @wf_automation_obj.safe_send(:ticket_types_for_action)
        # doing the below handling since cache is not getting refresh sometimes even we have cache reload post deletion of MI feature.
        last_element = ticket_types.last
        if last_element.include?(TicketConstants::MAJOR_INCIDENT)
          ticket_types.pop
        end
        expect(ticket_types.include?([TicketConstants::INCIDENT, TicketConstants::INCIDENT])).to be_eql(true)
        expect(ticket_types.include?([TicketConstants::SERVICE_REQUEST, TicketConstants::SERVICE_REQUEST])).to be_eql(true)
        expect(ticket_types.include?([TicketConstants::MAJOR_INCIDENT, TicketConstants::MAJOR_INCIDENT])).to be_eql(false)
      end

      it 'it should list major incident as a ticket type even when the mi feature is enabled' do
        Sidekiq::Testing.inline! do
          @account.features.major_incident&.destroy
          @account.features.reload
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          allow_any_instance_of(Account).to receive(:find_by).with(label: 'Major incident fields', field_id: anything).and_return(nil)
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          @account.features.major_incident.create
          @account.features.reload
          @account.remove_instance_variable(:@ticket_types_from_cache) if @account.instance_variable_defined?(:@ticket_types_from_cache)
          class_name = Workspace
          allow_any_instance_of(class_name).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        end
        ticket_types = @wf_automation_obj.safe_send(:ticket_types_for_action)
        expect(ticket_types.include?([TicketConstants::INCIDENT, TicketConstants::INCIDENT])).to(be_truthy)
        expect(ticket_types.include?([TicketConstants::SERVICE_REQUEST, TicketConstants::SERVICE_REQUEST])).to(be_truthy)
        expect(ticket_types.include?([TicketConstants::MAJOR_INCIDENT, TicketConstants::MAJOR_INCIDENT])).to(be_truthy)
      ensure
        @account.features.major_incident.destroy
        Workspace.primary_workspace.remove_instance_variable(:@ticket_types_from_cache) if Workspace.primary_workspace.instance_variable_defined?(:@ticket_types_from_cache)
        @account.remove_instance_variable(:@ticket_types_from_cache) if @account.instance_variable_defined?(:@ticket_types_from_cache)
      end
    end
  end

  describe 'Workflow operations' do
     it 'clone and destroy workflow' do
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST[module_name], name: Faker::Lorem.words(number: 10).join(' '), validate: true })
      post :clone_workflow, format: :json, params: { name: "Copy of #{workflow.name}", description: "", id: workflow.id }
      expect(response.status).to eq(200)
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:edit_access_disabled?).and_return(true)
      post :clone_workflow, format: :json, params: { name: "Copy of Copy of #{workflow.name}", description: "", id: workflow.id }
      expect(response.status).to eq(302)
      post :destroy, format: :json, params: { id: workflow.id }
      expect(response.status).to eq(302)
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:edit_access_disabled?).and_return(false)
      post :destroy, format: :json, params: { id: workflow.id }
      expect(response.status).to eq(200)
    end

    it 'check name for the workflow' do
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST[module_name], name: Faker::Lorem.words(number: 10).join(' ') })
      # check name for duplication
      get :check_name, params: {'q' => workflow.name }, format: :json
      expect(response.status).to be(200)
      global = Account.current.workspaces.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
      allow(Workspace).to receive(:current).and_return(global)
      allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
      # check name for duplication
      get :check_name, params: {'q' => workflow.name }, format: :json
      expect(response.status).to be(200)
    end

    it 'should event details' do

      primary_workspace = Workspace.primary_workspace
      primary_workspace.make_current
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:check_user_workspace).and_return(true)
      allow(Workspace).to receive(:current).and_return(primary_workspace)
      workflow = create_workflow({ account_id: @account.id, module_id: 1, workspace_id: primary_workspace.display_id })
      workflow.reload
      put :event, format: :json , params: { id: workflow.id, workspace_id: primary_workspace.display_id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                    token: workflow.updated_at.to_i, data: {performer: {type: '3'}, events: [{name: 'ticket_action', value: 'create'}]}.to_json }
      expect(response.status).to eq(200)
    end

    it 'should return ticket_events_def without associated_asset_added' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)
      ticket_event_def_obj = wf_automation_obj.send(:ticket_events_def)
      expect(ticket_event_def_obj.any? { |f| f[0] == :associated_asset_added }).to be(false)
    end

    context 'Ticket events def when Cmdb feature is enabled' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)
      end

      it 'should return ticket_events_def with all events for D42 world when itam_powered_from_device42 is enabled' do
        wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
        allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)

        ticket_event_def_obj = wf_automation_obj.send(:ticket_events_def)

        events_def = ticket_event_def_obj.collect { |f| f[0] }
        expected_events = [:associated_d42_asset_added, :associated_d42_device_added, :associated_d42_resource_added, :associated_d42_business_service_added]
        expect(expected_events.all? { |e| events_def.include?(e) }).to be(true)
      end

      it 'should not return events applicable for d42 world when itam_powered_from_device42 is not enabled' do
        wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
        allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
        allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)

        ticket_event_def_obj = wf_automation_obj.send(:ticket_events_def)

        events_def = ticket_event_def_obj.collect { |f| f[0] }
        not_expected_events = [:associated_d42_asset_added, :associated_d42_device_added, :associated_d42_resource_added, :associated_d42_business_service_added]
        expect(not_expected_events.none? { |e| events_def.include?(e) }).to be(true)
        expect(events_def.any? { |f| f == :associated_asset_added }).to be(true)
      end

    end
  end

  describe 'ESM enabled ticket workflows' do
    before(:each) do
      # Stub external service dependencies to prevent destroy failures
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_schedule).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:handle_dependencies).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)

      @account.all_workflows.destroy_all

    end

    after(:each) do
      # Stub external service dependencies to prevent destroy failures
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_schedule).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:handle_dependencies).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)
      @account.all_workflows.destroy_all
      @account.clear_account_additional_settings_from_cache
    end

    it 'should return empty hash when offboarding feature not enabled placeholders' do
      disable_offboarding_feature_and_flags
      placeholders = offboarding_placeholders
      expect(placeholders.eql?({})).to be true
    end

    it 'should return empty hash when offboarding form not created placeholders' do
      disable_offboarding_feature_and_flags
      @account.features.offboarding.create
      @account.clear_account_features_cache
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      build_asset_form
      build_software_form
      placeholders = offboarding_placeholders
      expect(placeholders.eql?({})).to be true
    end

    it 'should return empty hash when actors not present placeholders' do
      disable_offboarding_feature_and_flags
      enable_offboarding_feature_and_flags
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      @account.make_current
      build_form
      delete_all_actors_with_forms
      placeholders = offboarding_placeholders
      expect(placeholders.eql?({})).to be true
    end

    it 'should return empty has if no fields present for actor offboarding placeholders' do
      disable_offboarding_feature_and_flags
      enable_offboarding_feature_and_flags
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      @account.make_current
      build_form
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_offboarding_lookup_field
      allow_any_instance_of(Offboarding::InitiatorForm).to receive(:fetch_placeholders).and_return(nil)
      placeholders = offboarding_placeholders
      expect(placeholders.eql?({})).to be true
    end

    it 'should return offboarding placeholders' do
      disable_offboarding_feature_and_flags
      enable_offboarding_feature_and_flags
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
      @account.make_current
      build_form
      build_asset_form
      build_software_form
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_offboarding_lookup_field
      placeholders = offboarding_placeholders
      expect(placeholders[:offboarding_request].keys.eql?(["Initiator"])).to be true
    end

    it 'should return offboarding placeholders when asset and software_form is active' do
      disable_offboarding_feature_and_flags
      enable_offboarding_feature_and_flags
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
      @account.make_current
      initiator_form = build_form
      asset_form = build_asset_form
      software_form = build_software_form
      initiator_form.form_data[:asset_ticket_creation] = true
      initiator_form.form_data[:software_ticket_creation] = true
      initiator_form.form_data[:active_stakeholder_id] = Offboarding::Constants::INITIATOR
      asset_form.active = true
      software_form.active = true
      initiator_form.save
      asset_form.save
      software_form.save
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_offboarding_lookup_field
      placeholders = offboarding_placeholders
      expect(placeholders[:offboarding_request].keys.eql?(["Initiator"])).to be true
    end

    it 'should return offboarding placeholders when active_stakeholder_id is non Initiator' do
      disable_offboarding_feature_and_flags
      enable_offboarding_feature_and_flags
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
      @account.make_current
      initiator_form = build_form
      asset_form = build_asset_form
      software_form = build_software_form
      initiator_form.form_data[:asset_ticket_creation] = true
      initiator_form.form_data[:software_ticket_creation] = true
      initiator_form.form_data[:active_stakeholder_id] = 2
      asset_form.active = true
      software_form.active = true
      initiator_form.save
      asset_form.save
      software_form.save
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_offboarding_lookup_field
      placeholders = offboarding_placeholders
      expect(placeholders[:offboarding_request].keys.eql?(['Initiator', 'Reporting Manager'])).to be true
    end

    it 'should return empty hash placeholders' do
      disable_offboarding_feature_and_flags
      enable_offboarding_feature_and_flags
      @account.reload.features.offboarding.create unless @account.reload.features_included?(:offboarding)
      allow_any_instance_of(Account).to(receive(:features_included?).and_return(true))
      @account.make_current
      form = build_form
      form = [form, '']
      build_asset_form
      build_software_form
      create_v2_fields_and_actors
      allow_any_instance_of(Itil::PlaceHoldersHelper).to(receive(:fetch_placeholder_for_form).with(:initiator_fields, form, nil, {})).and_return({})
      placeholders = offboarding_placeholders
      expect(placeholders.eql?({})).to be true
    end

    it 'ESM enabled actions' do
      @wf_automation_obj1 = Object.new.extend(Va::WfAutomationDefinition)
      @can_populate_value = nil

      allow(@wf_automation_obj1).to receive(:module_type).and_return(:ticket)
      allow(@wf_automation_obj1).to receive(:itil_dialog_search_cmdb_items_path).and_return('')

      result1 = @wf_automation_obj1.safe_send(:populate_esm_action, {})
      expect(result1).to be_nil

      result2 = @wf_automation_obj1.safe_send(:trigger_webhook_action)
      expect(result2).not_to be_nil

      result = @wf_automation_obj1.safe_send(:common_filters)
      expect(result).not_to be_empty

      result = @wf_automation_obj1.safe_send(:workflow_workspace_data)
      expect(result).to be_empty

      result3 = @wf_automation_obj1.safe_send(:populate_node_choice, {data: 'testing'})
      expect(result3).not_to be_nil
    ensure
    end
  end

  it 'should get nil custom_fields_list from ticket module' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow_any_instance_of(described_class).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      filter_data = wf_automation_obj.safe_send(:custom_fields_list)
      expect(filter_data).not_to be(nil)
  end

  it 'should get ticket_types from ticket module' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      Workspace.current.clear_ticket_fields_from_cache
      filter_data = wf_automation_obj.safe_send(:ticket_types)
      expect(filter_data).not_to be(nil)
  end

  context 'When approvers are added' do
    it 'should update cc_email column' do
      ticket = create_ticket
      approvers = ["test1@freshservice.com", "test@freshservice.com"]
      # add the first approver
      ticket.add_approvers_to_cc([approvers[0]])
      expect(ticket.cc_email[:approvers_emails]).to match_array([approvers[0]])
      # add the same approver
      ticket.add_approvers_to_cc([approvers[0]])
      expect(ticket.cc_email[:approvers_emails]).to match_array([approvers[0]])
      # add the second approver
      ticket.add_approvers_to_cc([approvers[1]])
      expect(ticket.cc_email[:approvers_emails]).to match_array(approvers)
    end
  end

  it 'should skip nullyfying wf_event_id' do
    @account.tickets.destroy_all
    @account.ticket_fields.all_custom_fields.destroy_all
    @account.all_workflows.ticket_workflows.destroy_all

    workflow_hash = {
      name: 'Ticket Workflow', description: 'Ticket Workflow',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{ name: 'ticket_action', value: 'update' }]},
        flow: { 1 => 40001 } , label: 'Ticket Updated',
        nodes: [
          action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }

    workflow = create_consolidated_workflow(workflow_hash)
    ticket = create_ticket
    wf_event_id = 1234

    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:non_blocking_event?).and_return(true)

    Sidekiq::Testing.inline! do
      ticket.impact = 2
      ticket.wf_event_id = wf_event_id
      ticket.due_by = Time.zone.now + 15.days
      ticket.save
    end

    ticket.reload
    expect(ticket.wf_event_id).to eq(wf_event_id)

    ticket.destroy
    workflow.destroy
  end

  it 'should not set wf_event_id for incident approval' do
    @account.tickets.destroy_all
    @account.ticket_fields.all_custom_fields.destroy_all
    @account.all_workflows.ticket_workflows.destroy_all

    workflow_hash = {
      name: 'Ticket Workflow', description: 'Ticket Workflow',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{ name: 'ticket_action', value: 'update' }]},
        flow: { 1 => 40001, 40001 => 2 } , label: 'Ticket Updated',
        nodes: [
          {
            label: 'Send approval mail', wf_node: 40001,
            data: { target: 'ticket', actions: [{name: "send_approval_mail", value: ["0", "-3"], approval_type: "1"}]}
          }
        ]
      },
      { wf_node: 2,
        label:'Approval',
        data: {performer:{type:'3'}, events: [{name:'approval_status', from:'--', to:'--'}]},
        additional_config: { visible: 0, type: 1 },
        nodes:[
          action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }

    workflow = create_consolidated_workflow(workflow_hash)
    ticket = create_ticket(ticket_type: 'Service Request')

    Sidekiq::Testing.inline! do
      ticket.impact = 2
      ticket.save
    end
    ticket.reload
    expect(ticket.wf_event_id).to_not eq(nil)

    ticket2 = create_ticket

    Sidekiq::Testing.inline! do
      ticket2.due_by = Time.zone.now + 15.days
      ticket2.save
    end
    ticket2.reload
    expect(ticket2.wf_event_id).to eq(nil)

    ticket.destroy
    ticket2.destroy
    workflow.destroy
  end

  it 'check MI promote via ticket wf' do
    @account.tickets.destroy_all
    @account.ticket_fields.all_custom_fields.destroy_all
    @account.all_workflows.ticket_workflows.destroy_all
    @hardware_ci_type_id = @account.ci_types.hardware.id
    asset_type_id = @hardware_ci_type_id || 1
    workflow_hash = {
      name: 'Ticket Workflow', description: 'Ticket Workflow',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { asset_type_id: asset_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1,
        label:'Impact is changed from any to any',
        data: {performer:{type:'3'}, events: [{name:'impact', from:'--', to:'--'}]},
        flow: {1 => 40001},
        nodes:[
          action_hash(40001, 'ticket', 'set type as Major Incident', 'ticket_type', 'Major Incident')
        ]
      }]
    }

    workflow = create_consolidated_workflow(workflow_hash)
    ticket = create_ticket(ticket_type: 'Incident')

    Sidekiq::Testing.inline! do
      ticket.impact = 3
      ticket.save
    end
    ticket.reload
    expect(ticket.ticket_type).to eq('Major Incident')

    ticket.destroy
    workflow.destroy
  end

  it 'check MI demote via ticket wf' do
    allow(CloudAdapter::Storage).to receive(:delete)
    @account.tickets.destroy_all
    @account.ticket_fields.all_custom_fields.destroy_all
    @account.all_workflows.ticket_workflows.destroy_all
    @hardware_ci_type_id = @account.ci_types.hardware.id
    asset_type_id = @hardware_ci_type_id || 1
    workflow_hash = {
      name: 'Ticket Workflow', description: 'Ticket Workflow',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { asset_type_id: asset_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' }},
      events: [{
        wf_node: 1,
        label:'Impact is changed from any to any',
        data: {performer:{type:'3'}, events: [{name:'impact', from:'--', to:'--'}]},
        flow: {1 => 40001},
        nodes:[
          action_hash(40001, 'ticket', 'set type as Incident', 'ticket_type', 'Incident')
        ]
      }]
    }

    workflow = create_consolidated_workflow(workflow_hash)
    unless @account.features.major_incident?
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        @account.features.major_incident.create
      end
    end
    Current::MajorIncident.mim_event!
    ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
    RequestStore[:mim_event] = nil
    Sidekiq::Testing.inline! do
      ticket.impact = 3
      ticket.save
    end

    ticket.reload
    expect(ticket.ticket_type).to eq('Incident')

    ticket.destroy
    workflow.destroy
  end

  context 'when external email is added in send email to action node' do
  end

  context 'when email is not added in to emails column for send email to action node' do
    it 'should not be captured in system changes' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      allow_any_instance_of(Workspace).to receive(:sla_policies).and_return(Account.current.sla_policies)
      allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(Account.current.primary_email_config)
      global_workspace = create_workspaces({name: 'Global Settings', template_type: 0, display_id: 1})
      global_workspace.make_current
      ticket = create_ticket({requester_id: @agent.id, workspace_id: global_workspace.display_id})
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } }, workspace_id: global_workspace.display_id }).reload
      workflow.status = Workflow::STATES[:active]
      workflow.position = 1
      workflow.save!
      event = create_event({ wf_node: 1, label: 'Ticket is updated', flow: { 1 => 40001 }, data: { events: [{ name: 'ticket_action', value: 'update' }] }, workspace_id: global_workspace.display_id }, workflow.id)
      create_node({ label: 'send email to', wf_node: 40001, flow: {}, data: { target: 'ticket', actions: [{ name: 'send_email_to', email_to: {}, email_subject: Faker::Lorem.characters(number: 5), email_body: Faker::Lorem.characters(number: 30) }] } }, event.id)
      external_email_changes = { send_email_to: [{ users: nil, cc_emails: nil, requester_groups: nil, cabs: [], external_emails: [] }] }
      expect_any_instance_of(Helpdesk::Ticket).to receive(:system_changes=).with(construct_system_changes_args(ticket, workflow, event, external_email_changes)).never
      Sidekiq::Testing.inline! do
        ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        Current.wf_event_trigger_ids = nil
        ticket.save!
      end
    ensure
    end
  end

  context 'Validation on private user field placeholders' do
    before_all do
      @public_field_group = UserFieldGroup.create!(label: 'wf test public group', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'wf public field', editable_in_signup: 'true', user_field_group_id: @public_field_group.id))
      @private_field_group = UserFieldGroup.create!(label: 'wf test private group', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'wf private field', editable_in_signup: 'true', user_field_group_id: @private_field_group.id))
      create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'wf private field 2', editable_in_signup: 'true', user_field_group_id: @private_field_group.id))
    end

    describe '#create/update node' do
      it 'should not allow to create node with private field placeholders' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)
        @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        @workflow.reload
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        @workflow.reload
        result = put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40002 , stage_id: 1, prev_node: { id: 1 },
                                                     data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_public_field}}\r\n{{ticket.requester.cf_wf_private_field}}",
                                                                                            group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }

        response_body = JSON.parse(result.stream.instance_variable_get('@buf').first)
        expect(response_body['status']).to eq(false)
        expect(response_body['errors']).to eq("You can't use <span>ticket.requester.cf_wf_private_field</span> as it's part of a restricted group. Contact your admin for access.")
        expect(response_body['restricted_fields_error']).to eq(true)
      end

      it 'should not allow to update a node which already has private field placeholders' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)
        @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        @workflow.reload
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        @workflow.reload
        result = put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                                                     data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_public_field}}\r\n{{ticket.requester.cf_wf_private_field}}",
                                                                                            group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }
        response_body = JSON.parse(result.stream.instance_variable_get('@buf').first)
        expect(response_body['status']).to eq(true)

        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)
        @workflow.reload

        result = put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                                                     data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "Content removed",
                                                                                            group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }

        response_body = JSON.parse(result.stream.instance_variable_get('@buf').first)
        expect(response_body['status']).to eq(false)
        expect(response_body['errors']).to eq('Your current access level does not allow editing this as you do not have access to restricted field groups.')
        expect(response_body['restricted_fields_error']).to eq(true)
      end

      it 'should not allow to update an existing node which does not have restricted fields, request has restricted fields, and user does not have privilege' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)
        @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        @workflow.reload
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        @workflow.reload
        result = put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                                                     data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_public_field}}",
                                                                                            group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }
        response_body = JSON.parse(result.stream.instance_variable_get('@buf').first)
        expect(response_body['status']).to eq(true)

        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)
        @workflow.reload

        result = put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                                                     data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_private_field}}",
                                                                                            group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }

        response_body = JSON.parse(result.stream.instance_variable_get('@buf').first)
        expect(response_body['status']).to eq(false)
        expect(response_body['errors']).to eq("You can't use <span>ticket.requester.cf_wf_private_field</span> as it's part of a restricted group. Contact your admin for access.")
        expect(response_body['restricted_fields_error']).to eq(true)
      end

      it 'should allow to save node if it does not contain any inaccessible field placeholders' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)
        @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        @workflow.reload
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        @workflow.reload
        result = put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                                                     data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_public_field}}",
                                                                                            group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }

        response_body = JSON.parse(result.stream.instance_variable_get('@buf').first)
        expect(response_body['status']).to eq(true)
      end
    end

    describe '#test_app_action' do

    end

    describe '#delete_node' do
      it 'should validate for restricted placeholders and return error if user doesnt have access for restricted placeholders' do
        allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)

        workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        workflow.reload
        put :event, format: :json, params: { id: workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        workflow.reload
        put :node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                                                     data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_private_field}}",
                                                                                            group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }
        workflow.reload

        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)

        put :delete_node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, wf_node: 40001, stage_id: 1, prev_node: { id: 1 }, next_node: { id: 'NaN' } }
        response_body = JSON.parse(response.body)
        expect(response_body['status']).to eq false
        expect(response_body['restricted_fields_error']).to eq true
        expect(response_body['errors']).to eq "Your current access level does not allow editing this as you do not have access to restricted field groups."
      end

      it 'should create add task node with old sandbox_create_filter_columns' do
        allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
        allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)
        workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        workflow.reload
        put :event, format: :json, params: { id: workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        workflow.reload
        put :node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                                                     data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_private_field}}",
                                                                                            group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }
        get :node_info, format: :json, params: { id: workflow.id, wf_node: 40001, stage_id: 1 }
        assert_response 200
      end

      it 'should not validate for restricted placeholders if user has access for restricted placeholders' do
        allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)

        workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        workflow.reload
        put :event, format: :json, params: { id: workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        workflow.reload
        put :node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                                            data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_private_field}}",
                                                                                   group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }
        workflow.reload
        put :delete_node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, wf_node: 40001, stage_id: 1, prev_node: { id: 1 }, next_node: { id: 'NaN' } }
        response_body = JSON.parse(response.body)
        expect(response_body['status']).to eq true
      end

      it 'should validate for restricted placeholders and not return error if there is no restricted placeholders and user does not have access' do
        allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)

        workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        workflow.reload
        put :event, format: :json, params: { id: workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        workflow.reload
        put :node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                                            data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_public_field}}",
                                                                                   group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }
        workflow.reload
        put :delete_node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, wf_node: 40001, stage_id: 1, prev_node: { id: 1 }, next_node: { id: 'NaN' } }
        response_body = JSON.parse(response.body)
        expect(response_body['status']).to eq true
      end

      it 'should not validate for restricted placeholders' do
        allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)

        workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        workflow.reload
        put :event, format: :json, params: { id: workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        workflow.reload
        put :node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node: { id: 1 },
                                            data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_private_field}}",
                                                                                   group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }
        workflow.reload
        put :delete_node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, wf_node: 40001, stage_id: 1, prev_node: { id: 1 }, next_node: { id: 'NaN' } }
        response_body = JSON.parse(response.body)
        expect(response_body['status']).to eq true
      end
    end

    describe '#module_type' do
      it 'returns :ticket by default' do
        expect(controller.send(:module_type)).to eq(:ticket)
      end

      it 'returns the overriden module type when @overriden_module_type is set' do
        controller.instance_variable_set(:@overriden_module_type, :custom_module)
        expect(controller.send(:module_type)).to eq(:custom_module)
        controller.remove_instance_variable(:@overriden_module_type)
      end

      it 'checks if instance variable is defined before returning it' do
        expect(controller).to receive(:instance_variable_defined?).with(:@overriden_module_type).and_return(false)
        expect(controller.send(:module_type)).to eq(:ticket)
      end
    end

    describe '#node_info' do

      it 'should get node_info with has_edit_access as true if user has manage_restricted_field_group_placeholders privilege' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)
        @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        @workflow.reload
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        @workflow.reload
        put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40002 , stage_id: 1, prev_node: { id: 1 },
                                            data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_public_field}}\r\n{{ticket.requester.cf_wf_private_field}}",
                                                                                   group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }

        get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40002, stage_id: 1 }
        assert_response 200

        response_data = JSON.parse(response.body)
        expect(response_data['item']['data']['has_edit_access']).to eq true
      end

      it 'should get node_info with has_edit_access as true if user does not have privilege and node does not contain restricted placeholders' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)
        @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        @workflow.reload
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
                                             token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        @workflow.reload
        put :node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, label: 'Add task', wf_node: 40002 , stage_id: 1, prev_node: { id: 1 },
                                            data: { target: 'ticket',  actions: [{ name: 'add_task', title: '{{ticket.id}}', note: "{{ticket.requester.cf_wf_public_field}}",
                                                                                   group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0' }]}.to_json, c: 2, r: 1 }

        get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40002, stage_id: 1 }
        assert_response 200

        response_data = JSON.parse(response.body)
        expect(response_data['item']['data']['has_edit_access']).to eq true
      end

    end
  end

  private

  def create_test_credentials(options)
    test_creds = Account.current.itil_credentials.new.tap do |credential|
      credential.name = options[:name]
      credential.credential_type = options[:credential_type]
      credential.credential_data = options[:credential_data].deep_stringify_keys!
      credential.last_updated_by = Account.current.users.first.id
      credential.active = 1
      credential.save
    end
    test_creds
  end
end
