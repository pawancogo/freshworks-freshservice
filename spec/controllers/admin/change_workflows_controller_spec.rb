require 'spec_helper'
require 'securerandom'

describe Admin::ChangeWorkflowsController do
  include WorkflowsHelper
  include Itil::AdminHelper
  include Itil::ChangeHelper
  include Itil::ItilModuleHelper
  include ApplicationHelper
  include Itil::PlaceHoldersHelper
  include WorkspaceHelper
  include Itil::BoLegoHelper
  include Itil::ApprovalHelper
  include Itil::ModulesAssociationHelper
  include Itil::ApprovalsMicroserviceHelper

  setup :activate_authlogic
  let(:workflows_type) { 'change_workflows'.freeze }
  let(:module_name) { 'change'.freeze }

  let(:cab) { create_itil_cab }
  let(:users) { (1..(@users_count || 2)).inject([]) { |result| result << add_new_user(@account) } }

  before(:each) do
    login_admin

    @account.clear_account_additional_settings_from_cache
    @workflow1 = create_workflow({ account_id: @account.id, module_id: 3 })
    workflow_hash = {
      name: 'Set impact as high when ticket is created', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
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
      status: Workflow::STATES[:draft], position: nil, module_id: 3, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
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
    @webreq_workflow = create_workflow({ account_id: @account.id, module_id: 3 })
    @webreq_workflow.reload
    @workflow_expression = create_workflow({ account_id: @account.id, module_id: 3 })
    @workflow_expression.reload
    @workflow_parser = create_workflow({ account_id: @account.id, module_id: 3 })
    @workflow_parser.reload
    @workflow_timer = create_workflow({ account_id: @account.id, module_id: 3 })
    @workflow_timer.reload
  end

  before_all do
    @account = Account.fetch_by_id(@account.id)
    @account.make_current
    ActsAsTenant.current_tenant = @account

    @account.all_workflows.where(module_id: 3).destroy_all
    @account.change_fields.custom_fields.destroy_all
    @account.features.workflow.create
    @account.features.business_object.create
    Account.current.clear_change_fields_from_cache
    create_custom_field('change')
    @custom_date_field = create_custom_field('change', {field_type: 'custom_date'})
    @wf_associated_asset ||= create_workflow({ account_id: @account.id, module_id: 3 })
    @wf_associated_asset.reload
    @workflow_timer ||= create_workflow({ account_id: @account.id, module_id: 3 })
    @workflow_timer.reload
  end

  it_should_behave_like :AutomatorActions, {slack_pagerduty: false, associated_ci_condition: true, change_workflow: true, itam_reader_node: true}
  it_should_behave_like :SubflowValidations, { current_module_id: 3, slack_pagerduty: false }
  it_should_behave_like :LoopSubflowValidations, { current_module_id: 3 }

  describe '#send approval mail' do

    before(:each) { cab.populate_agents(agent_list: "#{users.collect(&:id).join(',')}") }

    it 'should send approval mail to cab' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
                   token: @workflow1.updated_at.to_i, data: {events: [{name: 'priority', from: '--', to: '--'}]}.to_json}
      @workflow1.reload
      cab_hash = {}
      cab_hash[cab.id] = cab.agents.ids
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
          data: {'target' => 'change', 'actions' => [{name: 'send_approval_mail', value: cab_hash, approval_type: '1'}]}.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate,  params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow1.id}
      @workflow1.update_dependencies
      @workflow1.reload
      change = nil
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change[:priority] = 4
        change.save
        change.reload
      end
      change.reload
      change.approvals.pluck(:member_id).should eq(cab.agent_ids)
      change.destroy
      @workflow1.destroy
    end

    it 'should send approval mail to cab and send new count to search service if change status is updated' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      event = create_event({ wf_node: 1, label: 'Priority is changed from any to any ', flow: { 1 => 40001 }, data: { events: [{name: 'priority', from: '--', to: '--'}]}}, @workflow1.id)
      cab_hash = {}
      cab_hash[cab.id] = cab.agents.ids
      node_data = { target: :change, 'actions': [{name: :send_approval_mail, value: cab_hash, approval_type: '1'}] }
      node_args = { label: 'send approval mail', wf_node: 40001, data: node_data }
      create_node(node_args, event.id)
      @workflow1.reload
      @workflow1.status = Workflow::STATES[:active]
      @workflow1.save!
      @workflow1.update_dependencies
      @workflow1.reload
      change = nil
      received_message = nil
      expect(Search::V2::Utils).to receive(:enqueue_v2_worker).exactly(7).times do |message|
        received_message = message
      end
      allow_any_instance_of(Itil::Change).to receive(:set_approval_status).with(0, anything).and_call_original
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change[:priority] = 4
        change.save
        change.reload
      end
      expect(received_message['change_properties']['count_document']).to eql('changeanalytics')
      change.destroy
      @workflow1.destroy
    end

    it 'should remove agents from workflow if removed from cab' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
                   token: @workflow1.updated_at.to_i, data: {events: [{name: 'priority', from: '--', to: '--'}]}.to_json}
      @workflow1.reload
      cab_hash = {}
      cab_hash[cab.id] = cab.agents.ids
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
          data: {'target' => 'change', 'actions' => [{name: 'send_approval_mail', value: cab_hash, approval_type: '1'}]}.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate,  params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow1.id}
      @workflow1.update_dependencies
      @workflow1.reload
      id = cab.agent_ids.first
      cab.detach_user(id)
      change = nil
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change[:priority] = 4
        change.save
        change.reload
      end
      change.reload
      change.approvals.pluck(:member_id).should eq(cab.reload.agent_ids)
      change.destroy
      @workflow1.destroy
    end

    it 'should send approval mail to multiple users' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
        token: @workflow1.updated_at.to_i, data: {events: [{name: 'priority', from: '--', to: '--'}]}.to_json}
      @workflow1.reload
      approval_hash = {}
      approval_hash['user_data'] = [@account.users.last.id, @account.users.first.id]
      approval_hash['cab_data'] = cab.id
      approval_hash['cab_agents'] = cab.agent_ids.first
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001, stage_id: 1, prev_node: {id: 1},
      data: {'target' => 'change', 'actions' => [{name: 'send_approval_mail', value: approval_hash, approval_type: '1'}]}.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate, params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow1.id}
      @workflow1.update_dependencies
      @workflow1.reload
      change = nil
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change[:priority] = 4
        change.save
        change.reload
      end
      change.reload
      approval_member = [approval_hash['user_data'], approval_hash['cab_agents']].flatten
      change.approvals.pluck(:member_id).uniq.sort.should eq(approval_member.uniq.sort)
      change.destroy
      @workflow1.destroy
    end

    it 'should send approval mail to multiple users with approval service writes enabled', testID: '61633747' do
      Account.current.enable_approvals_writes_to_service!
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
        token: @workflow1.updated_at.to_i, data: {events: [{name: 'priority', from: '--', to: '--'}]}.to_json}
      @workflow1.reload
      approval_hash = {}
      approval_hash['user_data'] = [@account.users.last.id, @account.users.first.id]
      approval_hash['cab_data'] = cab.id
      approval_hash['cab_agents'] = cab.agent_ids.first
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001, stage_id: 1, prev_node: {id: 1},
      data: {'target' => 'change', 'actions' => [{name: 'send_approval_mail', value: approval_hash, approval_type: '1'}]}.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate, params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow1.id}
      @workflow1.update_dependencies
      @workflow1.reload
      change = create_change
      approvals_list = []
      approval_hash['user_data'] | [approval_hash['cab_data'], approval_hash['cab_agents']].each do |member_id|
        approvals_list << scoped_approvals_microservice_base_response(options: { approvable_id: change.id, approvable_type: change.class.name, member_id: member_id })
      end
      mocked_response_hash = scoped_approvals_create_workflow(list_response: approvals_list)
      allow_any_instance_of(Approvals::V1::Private::Client).to receive(:create_workflow_approvals).and_return(mocked_response_hash)
      expect_any_instance_of(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:create_approvals_via_approval_service)
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change[:priority] = 4
        change.save
        change.reload
      end
      change.reload
      change.destroy
      @workflow1.destroy
    ensure
      Account.current.clear_approvals_writes_to_service!
    end

    it 'should send approval mail in multi level with approval service writes enabled' do
      Account.current.enable_approvals_writes_to_service!
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
        token: @workflow1.updated_at.to_i, data: {events: [{name: 'priority', from: '--', to: '--'}]}.to_json}
      @workflow1.reload
      approval_hash = {}
      approval_hash['user_data'] = [@account.users.last.id, @account.users.first.id]
      approval_hash['cab_data'] = cab.id
      approval_hash['cab_agents'] = cab.agent_ids.first
      act_hash = {name: 'send_approval_mail', value: approval_hash, approval_type: '1'}
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001, stage_id: 1, prev_node: {id: 1},
      data: {'target' => 'change', 'actions' => [act_hash, act_hash, act_hash, act_hash]}.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate, params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow1.id}
      @workflow1.update_dependencies
      @workflow1.reload
      change = create_change
      service_workflow_approval_creation_handler_instance = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: change, va_action: nil, act_hash: act_hash)
      allow(::Approval::Workflow::ServiceWorkflowApprovalCreationHandler).to receive(:new).and_return(service_workflow_approval_creation_handler_instance)
      expect(service_workflow_approval_creation_handler_instance).to receive(:send_approval_mail).exactly(4).times
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change[:priority] = 4
        change.save
        change.reload
      end
      change.reload
      change.destroy
      @workflow1.destroy
    ensure
      Account.current.clear_approvals_writes_to_service!
    end

    it 'should send approval mail if single approval is present in action node and values from reader_data' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
                                           token: @workflow1.updated_at.to_i, data: {events: [{name: 'priority', from: '--', to: '--'}]}.to_json}
      @workflow1.reload
      approval_hash = {}
      # Freeze the reader user id used on the node; re-querying @account.users.first after create_change can drift.
      expected_reader_member_id = @account.users.first.id
      approval_hash['reader_data'] = expected_reader_member_id.to_s
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001, stage_id: 1, prev_node: {id: 1},
                                          data: {'target' => 'change', 'actions' => [{name: 'send_approval_mail', value: approval_hash, approval_type: '1'}]}.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate, params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow1.id}
      @workflow1.update_dependencies
      @workflow1.reload
      change = nil
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change[:priority] = 4
        change.save
        change.reload
      end
      change.reload
      change.approvals.pluck(:member_id).should eq([expected_reader_member_id])
      change.destroy
      @workflow1.destroy
    end

    it 'if send approval mail is empty from reader data' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
                                           token: @workflow1.updated_at.to_i, data: {events: [{name: 'priority', from: '--', to: '--'}]}.to_json}
      @workflow1.reload
      approval_hash = {}
      approval_hash['reader_data'] = nil
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001, stage_id: 1, prev_node: {id: 1},
                                          data: {'target' => 'change', 'actions' => [{name: 'send_approval_mail', value: approval_hash, approval_type: '1'}]}.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate, params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow1.id}
      @workflow1.update_dependencies
      @workflow1.reload
      change = nil
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change[:priority] = 4
        change.save
        change.reload
      end
      change.reload
      change.approvals.pluck(:member_id).should eq([])
      change.destroy
      @workflow1.destroy
    end

    it 'should send approval mail to users mentioned in the node' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
                                           token: @workflow1.updated_at.to_i, data: {events: [{name: 'priority', from: '--', to: '--'}]}.to_json}
      @workflow1.reload
      approval_hash = {}
      approval_hash['reader_data'] = [@account.users.last.id, @account.users.first.id]
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001, stage_id: 1, prev_node: {id: 1},
                                          data: {'target' => 'change', 'actions' => [{name: 'send_approval_mail', value: approval_hash, approval_type: '1'}]}.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate, params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow1.id}
      @workflow1.update_dependencies
      @workflow1.reload
      change = nil
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change[:priority] = 4
        change.save
        change.reload
      end
      change.reload
      change.approvals.pluck(:member_id).sort.should eq(approval_hash['reader_data'].sort)
      change.destroy
      @workflow1.destroy
    end

    it 'should send approval mail to reader_data only to users mentioned in the node and should exclude nil' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
                                           token: @workflow1.updated_at.to_i, data: {events: [{name: 'priority', from: '--', to: '--'}]}.to_json}
      @workflow1.reload
      approval_hash = {}
      # Freeze the same first/last ids used for the workflow node; re-querying @account.users later can drift after create_change.
      expected_reader_user_ids = [@account.users.last.id, @account.users.first.id]
      approval_hash['reader_data'] = [*expected_reader_user_ids, nil]
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001, stage_id: 1, prev_node: {id: 1},
                                          data: {'target' => 'change', 'actions' => [{name: 'send_approval_mail', value: approval_hash, approval_type: '1'}]}.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate, params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow1.id}
      @workflow1.update_dependencies
      @workflow1.reload
      change = nil
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change[:priority] = 4
        change.save
        change.reload
      end
      change.reload
      change.approvals.pluck(:member_id).sort.should eq(expected_reader_user_ids.sort)
      change.destroy
      @workflow1.destroy
    end

    it 'should send approval mail to impacted service owners' do
      begin
        ci = @account.ci_types.services.config_items.create(name: Faker::Name.name)
        ci.agent = @account.agents.first.user
        ci.save
        @workflow1 = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
        @workflow1.reload
        put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
                      token: @workflow1.updated_at.to_i, data: { events: [{ name: 'priority', from: '--', to: '--' }] }.to_json }
        @workflow1.reload
        approval_hash = {}
        approval_hash['user_data'] = [Va::Action::IMPACTED_SERVICES_OWNERS]
        put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001, stage_id: 1, prev_node: { id: 1 },
                     data: { 'target' => 'change', 'actions' => [{ name: 'send_approval_mail', value: approval_hash, approval_type: '1' }] }.to_json, c: 2, r: 1 }
        @workflow1.reload
        put :activate_deactivate, params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow1.id }
        @workflow1.update_dependencies
        @workflow1.reload
        Sidekiq::Testing.inline! do
          @change = create_change
          Current.wf_event_trigger_ids = nil
          @change.update({ 'cmdb_requests_attributes' => { 'item_ids' => ci.id.to_s, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service] } })
          @change.reload
          @change[:priority] = 4
          @change.save
          @change.reload
        end
        @change.reload
        @change.approvals.pluck(:member_id).should include(ci.agent_id)
      ensure
        @change.destroy
        @workflow1.destroy
        ci.destroy
      end
    end

    it 'should send approval mail to cab' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Change is updated ', c: 1, r: 1,
                   token: @workflow1.updated_at.to_i, data: {events: [{name: 'itil_action', value: 'update'}]}.to_json}
      @workflow1.reload
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'Set priority as urgent', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                 data: {"target":'change', "actions":[{"name":'priority', "value":'4'}]}.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate,  params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow1.id}
      @workflow1.update_dependencies
      @workflow1.reload
      change = nil
      change_field1 = create_change_date_field
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change.custom_field_attributes = { "#{change_field1.name}" => Time.zone.now.to_s }
        change.save
        change.reload
      end
      change.reload
      change.destroy
      @workflow1.destroy
    end

    it 'should send system changes upon approval update through workflow' do
      change = create_change.reload
      approvals = (0..1).each_with_object([]) { |x, r| r << FactoryBot.create(:itil_approvals, user: @agent, member: cab.agents[x], approvable_id: change.id, approvable_type: 'Itil::Change', approval_type: (x + 1), level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]).reload }
      workflow = create_workflow({ account_id: @account.id, module_id: 3, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } } }).reload
      workflow.status = Workflow::STATES[:active]
      workflow.position = 1
      workflow.save!
      event = create_event({ wf_node: 1, label: 'Change is updated', flow: { 1 => 40001 }, data: { events: [{ name: 'itil_action', value: 'update' }] } }, workflow.id)
      approval_hash = {}
      approval_hash['cab_data'] = cab.id
      approval_hash['cab_agents'] = cab.agents.ids
      create_node({ label: 'Send approval mail', wf_node: 40001, flow: {}, data: { target: 'change', actions: [{ name: 'send_approval_mail', value: approval_hash, approval_type: '2' }] }, additional_config: { type: 1 } }, event.id)
      Sidekiq::Testing.inline! do
        change.priority = 3
        Current.wf_event_trigger_ids = nil
        change.save!
      end

      expect(approvals.first.reload.approval_type).to be(2)
    ensure
      workflow.destroy
    end

    context 'set_approval_status_updated_at' do
      it 'should set the approval_status_updated_at column during approval creation' do
        allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(Account.current.primary_email_config)
        primary_workspace = create_workspaces({name: 'IT', template_type: 1, display_id: 2})
        primary_workspace.make_current
        change = create_change({requester_id: @agent.id, workspace_id: primary_workspace.display_id})
        workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } }, workspace_id: primary_workspace.display_id }).reload
        workflow.status = Workflow::STATES[:active]
        workflow.position = 1
        workflow.save!
        event = create_event({ wf_node: 1, label: 'Change is updated', flow: { 1 => 40001 }, data: { events: [{ name: 'itil_action', value: 'update' }] }, workspace_id: primary_workspace.display_id }, workflow.id)
        approval_hash = {}
        approval_hash['user_data'] = [@account.users.last.id, @account.users.first.id]
        node_args = { label: 'send approval mail', wf_node: 40001, data: { target: 'change', 'actions': [{name: 'send_approval_mail', value: approval_hash, approval_type: '1'}] } }
        create_node(node_args, event.id)
        Sidekiq::Testing.inline! do
          Current.wf_event_trigger_ids = nil
          change.priority = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high]
          change.save!
        end
        change.reload
        change.approval_status_updated_at.should_not be_nil
      end
    end
  end

  context 'Planned start date and planned end date event ' do

    it 'should execute event with planned start date' do
      planned_start_date_workflow = create_workflow({account_id: @account.id, module_id: 3})
      planned_start_date_workflow.reload
      put :event, format: :json, params: { id: planned_start_date_workflow.id, wf_node: 1, label: 'Planned start date is changed', c: 1, r: 1,
                 token: planned_start_date_workflow.updated_at.to_i, data: {"events":[{"name":'planned_start_date'}]}.to_json}
      planned_start_date_workflow.reload
      put :node, format: :json, params: { id: planned_start_date_workflow.id, token: planned_start_date_workflow.updated_at.to_i, label: 'Set priority as urgent', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                 data: {"target":'change', "actions":[{"name":'priority', "value":'4'}]}.to_json, c: 2, r: 1 }
      planned_start_date_workflow.reload
      put :activate_deactivate,  params: {wf_base: {status: Workflow::STATES[:active]}, id: planned_start_date_workflow.id}
      planned_start_date_workflow.update_dependencies
      planned_start_date_workflow.reload
      change = nil
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change[:planned_start_date] = (Time.zone.now + 5.days)
        change.save
        change.reload
      end
      change.priority.should eq(4)
      change.destroy
      planned_start_date_workflow.destroy
    end

    it 'should execute event with planned end date' do
      planned_end_date_workflow = create_workflow({account_id: @account.id, module_id: 3})
      planned_end_date_workflow.reload
      put :event, format: :json, params: { id: planned_end_date_workflow.id, wf_node: 1, label: 'Planned end date is changed', c: 1, r: 1,
                 token: planned_end_date_workflow.updated_at.to_i, data: {"events":[{"name":'planned_end_date'}]}.to_json}
      planned_end_date_workflow.reload
      put :node, format: :json, params: { id: planned_end_date_workflow.id, token: planned_end_date_workflow.updated_at.to_i, label: 'Set priority as urgent', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                 data: {"target":'change', "actions":[{"name":'priority', "value":'4'}]}.to_json, c: 2, r: 1 }
      planned_end_date_workflow.reload
      put :activate_deactivate,  params: {wf_base: {status: Workflow::STATES[:active]}, id: planned_end_date_workflow.id}
      planned_end_date_workflow.update_dependencies
      planned_end_date_workflow.reload
      change = nil
      Sidekiq::Testing.inline! do
        change = create_change
        Current.wf_event_trigger_ids = nil
        change[:planned_end_date] = (Time.zone.now + 5.days)
        change.save
        change.reload
      end
      change.priority.should eq(4)
      change.destroy
      planned_end_date_workflow.destroy
    end

  end

  it 'should update note events with request for change feature' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Private note event', c: 1, r: 1,
                token: @workflow1.updated_at.to_i, data: {events: [{name: 'note', value: 'private'}]}.to_json}
      get :node_info, format: :json, params: { id: @workflow1.id, wf_node: 1 }
      JSON.parse(response.body)['item']['wf_node'].should be_eql(1)
    end

  it 'should update note events and actions without request for change feature' do
    request_for_change_feature = @account.features.request_for_change
    request_for_change_feature.destroy if request_for_change_feature.present?
    @workflow1 = create_workflow({account_id: @account.id, module_id: 3})
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Private note event', c: 1, r: 1,
              token: @workflow1.updated_at.to_i, data: {events: [{name: 'note_type', value: 'private'}]}.to_json}

    @workflow1.reload
    put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'public_add_note', wf_node: 40001 , stage_id: 1, prev_node: {id: 1},
                   data: {target: 'change', actions: [{name: 'add_note', body_html_add_note0: '', identity: 'add_note0', public_add_note0: 'true', public_add_note: 'true'}]}.to_json, c: 2, r: 1 }

    get :node_info, format: :json, params: { id: @workflow1.id, wf_node: 1 }
    JSON.parse(response.body)['item']['wf_node'].should be_eql(1)
    get :node_info, params: { id: @workflow1.id, wf_node: 40001, stage_id: 1 }, format: :json
    JSON.parse(response.body)['item']['wf_node'].should be_eql(40001)
  end

  describe '#change workflow with multiselect fields' do
     before(:each) do
       @change_ms_field1 = create_change_multiselect_dropdown_field
       @field_choices1 = @change_ms_field1.picklist_values.pluck(:display_id)
       @change_ms_field2 = create_change_multiselect_dropdown_field
       @field_choices2 = @change_ms_field2.picklist_values.pluck(:display_id)
     end

     it 'Set multiselect field values' do
       workflow_hash = {
         name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
         status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
         events: [{
                    wf_node: 1, data: { events: [{ name: 'itil_action', value: 'create' }] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                    nodes: [
                      action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), @change_ms_field2.column_name, @field_choices2.map(&:to_s), @change_ms_field2.field_type, 'update_to_ms')
                    ]
         }]
       }
       create_consolidated_workflow(workflow_hash)
       change = nil
       Sidekiq::Testing.inline! do
         change = create_change
         Current.wf_event_trigger_ids = nil
         change.custom_field_attributes = { "#{@change_ms_field1.name}" => @field_choices1.join(',') }
         change.save
         change.reload
       end
       change.reload
       ms_values = change.multi_select_values.multi_dropdown_data
       expect(ms_values[@change_ms_field2.column_name]).to match_array(@field_choices2)
       change.destroy
     end

     it 'Add Options to multiselect field' do
         Account.current.workflows.destroy_all
         field_name = 'append___' << @change_ms_field2.column_name
         memoized_all_change_multi_select_fields = {'mscf_01' => Account.current.reload.change_fields.find_by(column_name: 'mscf_01'), 'mscf_02' => Account.current.reload.change_fields.find_by(column_name: 'mscf_02')}
         allow_any_instance_of(Account).to receive(:memoized_all_change_multi_select_fields).and_return(memoized_all_change_multi_select_fields)
         workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
            events: [{
                       wf_node: 1, data: { events: [{ name: 'itil_action', value: 'update' }] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                       nodes: [
                         action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), field_name, @field_choices2.map(&:to_s), @change_ms_field2.field_type, 'add_to_ms')
                       ]
            }]
          }
         create_consolidated_workflow(workflow_hash)
         Account.current.workflows.reload
         change = nil
         Sidekiq::Testing.inline! do
           change = create_change
           Current.wf_event_trigger_ids = nil
           change.custom_field_attributes = { "#{@change_ms_field1.name}" => @field_choices1.join(',') }
           change.custom_field_attributes = { "#{@change_ms_field2.name}" => '' }
           change.save
           change.reload
         end
         change.reload
         ms_values = change.multi_select_values.multi_dropdown_data
         expect(ms_values[@change_ms_field2.column_name]).to match_array(@field_choices2)
         change.destroy
       end
   end

  it 'should  trigger change worflow when associated asset is added' do
    test_config_item = @account.ci_types.sample.config_items.create(name: Faker::Name.name)
    test_change = create_change
    workflow_hash = {
      name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
      status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
      events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_asset_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', 3 )
                 ]
      }]
    }
    wf_asset = create_consolidated_workflow(workflow_hash)
    # Change::ImpactedServiceAnalyser set current user to system user and workflow will not execute for the expected case. so stubbing the worker.
    allow_any_instance_of(Change::ImpactedServiceAnalyser).to receive(:perform).and_return(true)
    Sidekiq::Testing.inline! do
      test_change.update({'cmdb_requests_attributes' => {'item_ids' => test_config_item.id.to_s }})
      test_change.reload
    end
    test_change.reload
    expect(test_change.priority).to be_eql(3)
    test_change.destroy
    wf_asset.destroy
  end

  context 'when itam_powered_from_device42 is enabled' do
    before_all do
       Account.current.enable_itam_powered_from_device42!
    end

    before(:each) do
      @test_change = create_change
      @test_change.priority = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:low]
      @test_change.save
      allow_any_instance_of(Itil::Change).to receive(:config_item_details).and_return(Itam::Cmdb::AssociatedInventoryAndServicesCentralFieldsService::CI_CENTRAL_FIELDS.index_with { [] })
      allow_any_instance_of(Itil::Change).to receive(:analyse_impacts?).and_return(false) # Stubbing this since worker sets the system user which will result in workflow not being executed and case failing
    end

    it 'should trigger change workflow when d42 associated asset is added' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_asset_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @test_change.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1, 2] }})
      end

      expect(@test_change.reload.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
    ensure
      wf&.destroy
    end

    it 'should trigger change workflow when d42 associated device is added' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_device_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @test_change.update({'device42_cmdb_requests_attributes' => {'device_ids' => [1, 2] }})
      end

      expect(@test_change.reload.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
    ensure
      wf&.destroy
    end

    it 'should trigger change workflow when d42 associated resource is added' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @test_change.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
      end

      expect(@test_change.reload.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
    ensure
      wf&.destroy
    end

    it 'should trigger change workflow when d42 associated business_service is added' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_business_service_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @test_change.update({'device42_cmdb_requests_attributes' => {'businessapp_ids' => [1, 2] }})
      end

      expect(@test_change.reload.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
    ensure
      wf&.destroy
    end

    it 'should trigger change workflow when d42 impacted business_service is added' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'impacted_d42_business_service_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @account.system_user_from_cache.make_current # Impacted business services are created by system user
        @test_change.update({'device42_cmdb_requests_attributes' => {'businessapp_ids' => [1, 2], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser] }})
      end

      expect(@test_change.reload.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
    ensure
      User.reset_current
      wf&.destroy
    end

    context 'validate filter condition' do

      it 'should trigger change workflow when d42 associated assets condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_asset_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'change', 'associated_d42_asset_ids', 'includes_any', %w(1 2), 'Associated Inventory Assets'),
                     action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high] )
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @test_change.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1, 2] }})
        end

        expect(@test_change.reload.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      ensure
        wf&.destroy
      end

      it 'should trigger change workflow when d42 associated devices condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_device_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'change', 'associated_d42_device_ids', 'does_not_include', %w(3 4), 'Associated Inventory Devices'),
                     action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high] )
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @test_change.update({'device42_cmdb_requests_attributes' => {'device_ids' => [1, 2] }})
        end

        expect(@test_change.reload.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      ensure
        wf&.destroy
      end

      it 'should trigger change workflow when d42 associated resources condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'change', 'associated_d42_resource_ids', 'is_not_empty', nil, 'Associated Inventory Resources'),
                     action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high] )
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @test_change.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
        end

        expect(@test_change.reload.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      ensure
        wf&.destroy
      end

      it 'should trigger change workflow when d42 associated business_service condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'change', 'associated_d42_business_service_ids', 'is_empty', nil, 'Associated Inventory businessapp'),
                     action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high] )
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @test_change.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
        end

        expect(@test_change.reload.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      ensure
        wf&.destroy
      end

      it 'should trigger change workflow when d42 impacted services condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'change', 'impacted_d42_business_service_ids', 'includes_any', %w(3 4), 'Associated Inventory businessapp'),
                     action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high] )
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)
        @test_change.update({'device42_cmdb_requests_attributes' => {'businessapp_ids' => [3, 4], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser] }})

        Sidekiq::Testing.inline! do
          @test_change.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
        end

        expect(@test_change.reload.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      ensure
        wf&.destroy
      end

    end

    after(:all) do
       Account.current.clear_itam_powered_from_device42!
    end
  end

  context 'Change Lookup Field Configuration' do
    before_all do
            @lookup_field = create_change_lookup_field
            @ms_lookup_field = create_change_multi_lookup_field
        end

    it 'should configure change single lookup field in event node' do
      @account.features.workflow_orchestration.destroy
      @account.clear_workflow_apps!
      lookup_field = create_change_lookup_field
      user1 = add_test_agent(@account)
      user2 = add_test_agent(@account)
      @workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
      create_event({wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{name: lookup_field.column_name, from: user1.id, to: user2.id, field_type: lookup_field.field_type }]}, flow: {}, label: "Single Lookup - #{Time.now.to_i}", additional_config: {}}, @workflow.id)
      node_args = { label: 'Lookup Action', wf_node: 40001, data: {target: 'change', actions: [{name: 'add_note', lookup_data:[lookup_field.name], body_html_add_note0: '', identity: 'add_note0'}, {name: lookup_field.column_name, value: user1.id.to_s, field_type: lookup_field.field_type, setter: 'update_to_lf'}, {name: 'send_email_to', email_to: { user: [], cab: [], lookup_data: [lookup_field.name]}, email_subject: '', email_body: ''}, {name: 'responder_id', lookup_data: lookup_field.name}]} }
      @workflow.reload
      create_node(node_args, @workflow.main_event.id)
      @workflow.additional_config = { 1 => {c: 1, r: 1}, 40001 => {c: 2, r: 1} }
      @workflow.save
      @workflow.reload
      get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
    end

    it 'should not throw 5xx in change lookup field when field is deleted' do
      lookup_field = create_change_lookup_field
      user1 = add_test_agent(@account)
      user2 = add_test_agent(@account)
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
      create_event({wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{name: lookup_field.column_name, from: user1.id, to: user2.id, field_type: lookup_field.field_type }]}, flow: {}, label: "Single Lookup - #{Time.now.to_i}", additional_config: {}}, workflow.id)
      node_args = { label: 'Lookup Action', wf_node: 40001, data: {target: 'change', actions: [{name: 'add_note', lookup_data:[lookup_field.name], body_html_add_note0: '', identity: 'add_note0'}, {name: lookup_field.column_name, value: user1.id.to_s, field_type: lookup_field.field_type, setter: 'update_to_lf'}, {name: 'send_email_to', email_to: { user: [], cab: [], lookup_data: [lookup_field.name]}, email_subject: '', email_body: ''}, {name: 'responder_id', lookup_data: lookup_field.name}]} }
      workflow.reload
      create_node(node_args, workflow.main_event.id)
      workflow.additional_config = { 1 => {c: 1, r: 1}, 40001 => {c: 2, r: 1} }
      workflow.save
      workflow.reload
      get :node_info, format: :json, params: { id: workflow.id, wf_node: 40001, stage_id: 1 }
      assert_response(200)
    ensure
      lookup_field.destroy!
      workflow.destroy!
    end

    it 'should execute change workflow with change lookup field in action case1' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
      lookup_field = create_change_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], target: 'change', event_label: 'Change is created', node_label: 'Assign to agent', event: { name: 'itil_action', value: 'create' }, action: { name: 'owner_id', lookup_data: lookup_field.name  }}
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      Sidekiq::Testing.inline! do
        change = create_change(custom_field: { "#{lookup_field.name}" => user_id })
        change.reload
      end
      workflow.destroy
    end

   it 'should execute change workflow with change multi lookup field in action case1' do
    @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
    user_id = @account.agents.sample.user_id
    user_id1 = @account.agents.sample.user_id
    field_name = 'append___' << @ms_lookup_field.column_name
    workflow_hash = {
        name: 'workflow testing', description: 'workflow testing',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, target: 'change', events: [name: 'itil_action', value: 'create']},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } } , label: 'State impact',
          nodes: [
            filter_hash(20001, :any, 'change', "#{@ms_lookup_field.column_name}", 'includes_any', [user_id.to_s], Faker::Lorem.sentence(word_count: 1), @ms_lookup_field.field_type, :lookup_fields),
            action_hash(40001, 'change', 'Add options lookup field value', "#{field_name}", user_id1.to_s, @ms_lookup_field.field_type, :add_to_ms)
          ]
        }]
      }
    workflow = create_consolidated_workflow(workflow_hash)
    workflow.reload
    get :show, params: { id: workflow.id, module_type: 'change' }
    workflow.destroy
  end

  it 'should execute change workflow with change lookup field in condition/action' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
      Account.current.reload
      lookup_field = create_change_lookup_field
      agent_user_ids = @account.agents.map(&:user_id).uniq
      user_id = agent_user_ids[0]
      user_id1 = agent_user_ids[1] || agent_user_ids[0]
      workflow_hash = {
        name: 'workflow testing', description: 'workflow testing',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, target: 'change', events: [name: 'itil_action', value: 'create']},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } } , label: 'State impact',
          nodes: [
            filter_hash(20001, :any, 'change', "#{lookup_field.column_name}", 'includes_any', [user_id.to_s], Faker::Lorem.sentence(word_count: 1), lookup_field.field_type, :lookup_fields),
            action_hash(40001, 'change', 'set lookup field value', "#{lookup_field.column_name}", user_id1, lookup_field.field_type, :update_to_lf)
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      change = nil
      Sidekiq::Testing.inline! do
        change = create_change(custom_field: { "#{lookup_field.name}" => user_id })
        change.reload
      end
      change.reload
      expect(change.field_value(lookup_field.name, :id)).to be_eql(user_id1)
      change.destroy
    end

    it 'should execute ticket workflow with ticket lookup field in action case3' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
      Account.current.reload
      lookup_field = create_change_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], target: 'change', event_label: 'Change is created', node_label: 'send email to', event: { name: 'itil_action', value: 'create' }, action: { name: 'send_email_to', email_to: { lookup_data: [lookup_field.name]}, email_subject: Faker::Lorem.characters(number: 5), email_body: Faker::Lorem.characters(number: 30) } }
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      Sidekiq::Testing.inline! do
        change = create_change(custom_field: { "#{lookup_field.name}" => user_id })
        change.reload
      end
      change = @account.itil_changes.last
      workflow.destroy
      change.destroy
    end

    it 'should execute change workflow with change lookup field in action case4' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
      Account.current.reload
      lookup_field = create_change_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], target: 'change', event_label: 'Change is created', node_label: 'send approval mail', event: { name: 'itil_action', value: 'create' }, action: { name: 'send_approval_mail', lookup_data: [lookup_field.name]  }}
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      Sidekiq::Testing.inline! do
        change = create_change(custom_field: { "#{lookup_field.name}" => user_id })
        change.reload
      end
      workflow.destroy
    end

    it 'should execute change workflow with change lookup field in action case5' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
      Account.current.reload
      lookup_field = create_change_lookup_field
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], target: 'change', event_label: 'Change is created', node_label: 'add note', event: { name: 'itil_action', value: 'create' }, action: { name: 'add_note', lookup_data: [lookup_field.name], body_html_add_note0: "{{change.#{lookup_field.field_display_name}_id}}", identity: 'add_note0'  }}
      update_workflow(workflow, create_params)
      workflow.reload
      user_id = @account.agents.sample.user_id
      Sidekiq::Testing.inline! do
        change = create_change(custom_field: { "#{lookup_field.name}" => user_id })
        change.reload
      end
      change = @account.itil_changes.last
      workflow.destroy
      change.destroy
    end
  end

  describe '#Expression Node date' do
    it 'Set date field for custom text ' do
      custom_text = @account.change_fields.custom_fields.detect { |x| x.field_type == 'custom_text'  }
      if custom_text.blank?
        create_custom_field('change', {field_type: 'custom_text'})
        custom_text = @account.change_fields.custom_fields.detect { |x| x.field_type == 'custom_text'  }
      end
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
      field_alias = custom_text.name
      time_value = Time.zone.now
      placeholder_value = "{{change.#{@custom_date_field.name[0..@custom_date_field.name.rindex('_') - 1]}_iso}}"
      workflow_hash = {
         name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
         status: Workflow::STATES[:active], position: nil, module_id: 3, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
         events: [{
                    wf_node: 1, data: { events: [{ name: 'itil_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                    nodes: [
                      filter_exp_hash(20001, :exp, '3', Faker::Lorem.sentence(word_count: 1), '1 < 3'),
                      action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), field_alias, placeholder_value, 'custom_text')
                    ]
         }]
       }
      workflow = create_consolidated_workflow(workflow_hash)
      change = nil
      change = create_change
      Sidekiq::Testing.inline! do
        change.custom_field_attributes = { "#{@custom_date_field.name}" => time_value }
        change[:planned_end_date] = time_value
        change.save
        change.reload
      end
      change.destroy
      workflow.destroy
    end
  end

  context 'Impacted Services Wf conditions and actions' do
    it 'should trigger workflow when impacted services is added' do
      begin
        ci = @account.ci_types.services.config_items.create(name: Faker::Name.name)
        change = create_change
        wf_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
                     wf_node: 1, data: { events: [{ name: 'impacted_service_added' }] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       action_hash(40001, 'change', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
                     ]
                   }]
        }
        wf = create_consolidated_workflow(wf_hash)
        Sidekiq::Testing.inline! do
          change.update({ 'cmdb_requests_attributes' => { 'item_ids' => ci.id.to_s, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service] } })
          change.reload
        end
        change.reload
        expect(change.priority).to be_eql(Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      ensure
        ci.destroy
        change.destroy
        wf.destroy
      end
    end

    it 'should trigger workflow with impacted services condition' do
      begin
        config_item = @account.ci_types.services.config_items.create(name: Faker::Name.name)
        test_change = create_change
        workflow_hash = {
          name: 'Set impact as high when', description: 'impacted services added',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
          events: [{
                     wf_node: 1, data: { events: [{ name: 'impacted_service_added' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Set impact',
                     nodes: [
                       filter_hash(20001, :any, 'change', 'impacted_service_ids', 'includes_any', [config_item.id.to_s], Faker::Lorem.sentence(word_count: 1)),
                       action_hash(40001, 'change', 'set impact as high', 'impact', Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
                   }]
        }
        workflow = create_consolidated_workflow(workflow_hash)
        Sidekiq::Testing.inline! do
          test_change.update({ 'cmdb_requests_attributes' => { 'item_ids' => config_item.id.to_s, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service] } })
          test_change.reload
        end
        expect(test_change.reload.impact).to be_eql(Itil::ChangeConstants::IMPACT_KEYS_BY_TOKEN[:high])
      ensure
        workflow.destroy
        config_item.destroy
        test_change.destroy
      end
    end

    it 'should return impacted services condition in change' do
      begin
        wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
        allow(wf_automation_obj).to receive(:itil_dialog_search_cmdb_items_path).and_return('cmdb_items/itil_dialog_search')
        resp = wf_automation_obj.safe_send(:impacted_service_filter)
        expected = [{ name: :impacted_service_ids, value: I18n.t('itil.change.associated_impacted_services'), domtype: :autocomplete_multiple_select, operatortype: :multi_dropdown, choices: [], data_url: 'cmdb_items/itil_dialog_search' }]
        expect(resp.length).to eq(expected.length)
        expect(resp.first).to match(hash_including(expected.first.except(:value)))
      end
    end

    it 'should send approval mail to impacted service owners' do
      begin
        ci = @account.ci_types.services.config_items.create(name: Faker::Name.name)
        ci.agent = @account.agents.first.user
        ci.save
        @workflow1 = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
        @workflow1.reload
        put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
                      token: @workflow1.updated_at.to_i, data: { events: [{ name: 'priority', from: '--', to: '--' }] }.to_json }
        @workflow1.reload
        approval_hash = {}
        approval_hash['user_data'] = [Va::Action::IMPACTED_SERVICES_OWNERS]
        put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40001, stage_id: 1, prev_node: { id: 1 },
                     data: { 'target' => 'change', 'actions' => [{ name: 'send_approval_mail', value: approval_hash, approval_type: '1' }] }.to_json, c: 2, r: 1 }
        @workflow1.reload
        put :activate_deactivate, params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow1.id }
        @workflow1.update_dependencies
        @workflow1.reload
        Sidekiq::Testing.inline! do
          @change = create_change
          Current.wf_event_trigger_ids = nil
          @change.update({ 'cmdb_requests_attributes' => { 'item_ids' => ci.id.to_s, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service] } })
          @change.reload
          @change[:priority] = 4
          @change.save
          @change.reload
        end
        @change.reload
        @change.approvals.pluck(:member_id).should include(ci.agent_id)
      ensure
        @change.destroy
        @workflow1.destroy
        ci.destroy
      end
    end

    it 'should return send mail to impacted services owners in send email to changes' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      resp = wf_automation_obj.safe_send(:send_email_to_choices_changes)
      expect(resp[-1]).to eq([Va::Action::IMPACTED_SERVICES_OWNERS, I18n.t('js_translations.workflows.owners_of_impacted_services')])
    end

    it 'should send mail to owners of impacted services' do
      ci = @account.ci_types.services.config_items.create(name: Faker::Name.name)
      ci.agent = @account.agents.first.user
      ci.save
      @workflow1 = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
                    token: @workflow1.updated_at.to_i, data: { events: [{ name: 'priority', from: '--', to: '--' }] }.to_json }
      @workflow1.reload
      user_hash = { user: [Va::Action::IMPACTED_SERVICES_OWNERS], rg_list: [], sr_lookup_fields: {}, cab: [], lookup_data: [] }
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send mail to impacted services owners', wf_node: 40001, stage_id: 1, prev_node: { id: 1 },
                   data: { 'target' => 'change', 'actions' => [{ name: 'send_email_to', email_to: user_hash, email_subject: 'Subject', email_body: "Body" }] }.to_json, c: 2, r: 1 }
      @workflow1.reload
      put :activate_deactivate, params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow1.id }
      @workflow1.update_dependencies
      @workflow1.reload
      Sidekiq::Testing.inline! do
        @change = create_change
        Current.wf_event_trigger_ids = nil
        @change.update({ 'cmdb_requests_attributes' => { 'item_ids' => ci.id.to_s, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service] } })
        @change.reload
        @change[:priority] = 4
        @change.save
        @change.reload
      end
    end

    it 'should return custom fields for change module' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:module_type).and_return(:change)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      resp = wf_automation_obj.safe_send(:change_custom_fields)
      expect(resp).not_to be(nil)
    end

    it 'should return  msf choices for change module' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      msf_change_field = create_change_multiselect_dropdown_field
      allow(wf_automation_obj).to receive(:module_type).and_return(:change)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      resp = wf_automation_obj.safe_send(:msf_choices, msf_change_field)
      expect(resp).not_to be(nil)
      msf_change_field.delete
    end
  end

  context 'Workflow AutomatorActions' do
    before do
      allow_any_instance_of(Account).to receive(:current_account).and_return(Account.current)
      allow_any_instance_of(described_class).to receive(:msp_content_change).and_return('testing')
      @wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
    end

    it 'should fetch itil choices' do
      field = create_change_multiselect_dropdown_field
      special_case = [[''.freeze, 'none'], ['--'.freeze, 'any']]
      result = @wf_automation_obj.safe_send(:itil_choices, field, special_case, special_case)
      expect(result).not_to be_empty
    end
  end

  context 'ESM enabled Account Scenario' do

    # create workflows in global workspace
    it 'create workflow in global workspace and primary_workspace' do
      allow(@controller).to(receive(:check_privilege).and_return(true))
      allow(@controller).to(receive(:check_user_workspace).and_return(true))
      global_workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      global_workspace.make_current
      wf_name = Faker::Lorem.words(number: 10).join(' ')
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST[module_name], name: wf_name, validate: true, workspace_id: global_workspace.display_id })
      expect(workflow.workspace_id).to eql(global_workspace.display_id)

      # add a event
      put :event, format: :json , params: { id: workflow.id, wf_node: 1, label: 'Ticket is raised', c: 1, r: 1, token: workflow.updated_at.to_i, workspace_id: global_workspace.display_id, data: { events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
      expect(response.status).to eq(200)

      # check name for duplication
      get :check_name, params: {'q' => workflow.name, workspace_id: global_workspace.display_id }, format: :json
      expect(response.status).to eq(200)

      # fetch workflows from index page
      global_workflows = global_workspace.all_workflows.count
      get :index, format: :json, params: { workspace_id: global_workspace.display_id }
      global_count = JSON.parse(response.body).count
      expect(global_count).to eq(global_workflows)

      # create workflow in primary workspace
      wf_name2 = Faker::Lorem.words(number: 10).join(' ')
      primary_workspace = create_workspaces({name: 'IT', template_type: 1, display_id: 2, primary: 1})
      allow_any_instance_of(Admin::ChangeWorkflowsController).to receive(:fetch_current_workspace).and_return(primary_workspace)
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST[module_name], name: wf_name2, validate: true, workspace_id: primary_workspace.display_id })
      expect(workflow.workspace_id).to eql(primary_workspace.display_id)
      workflow.reload

      # add a event
      put :event, format: :json , params: { id: workflow.id, wf_node: 1, label: 'Ticket is raised', c: 1, r: 1, token: workflow.updated_at.to_i, workspace_id: primary_workspace.display_id, data: { events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
      expect(response.status).to eq(200)

      # check name for duplication
      get :check_name, params: {'q' => workflow.name, workspace_id: global_workspace.display_id }, format: :json
      expect(response.status).to eq(200)

      # fetch workflows from index page
      get :index, format: :json, params: { workspace_id: primary_workspace.display_id }
      expect(response.status).to eq(200)
    end
  end

  context 'Impacted Service in Asset Reader Node' do
    it 'should check impacted services field in asset reader in wf definition' do
      begin
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
        obj = Object.new.extend(Va::WfAutomationDefinition)
        allow(obj).to receive(:current_account).and_return(Account.current)
        allow(obj).to receive(:msp_content_change).and_return('test')
        result = obj.safe_send('change_readers_def', {})
        expect(result[:domtype][:NUMBER]).to include('impacted_service_ids')
        expect(result[:domtype][:AUTO_COMPLETE]).to include('impacted_service_ids')
      end
    end
  end

  it 'should return impacted services placeholder in change' do
    ph_object = Object.new.extend(Itil::PlaceHoldersHelper)
    result = ph_object.safe_send(:associated_impacted_services_placeholders, [])
    expect(result).to be_eql([['{{change.impacted_service_ids}}', I18n.t('itil.email_notifications.placeholders.impacted_service_ids'), I18n.t('itil.email_notifications.placeholders.impacted_service_ids'), 'impacted_service_ids'], ['{{change.impacted_service_names}}', I18n.t('itil.email_notifications.placeholders.impacted_service_names'), I18n.t('itil.email_notifications.placeholders.impacted_service_names'), 'impacted_service_names']])
  end

  it 'should return custom date placeholder in change' do
    date_field = create_custom_field('change', { field_type: 'custom_date' })
    name = date_field.name[0..date_field.name.rindex('_') - 1]
    expect(change_placeholders[:change_fields].detect { |f| date_field.name[0..date_field.name.rindex('_') - 1] == f[1] }[4][:nested]).to include(["{{change.#{name}_iso}}", "#{date_field.label} ISO", "#{date_field.label} ISO (Custom Field)", "change_#{name}_iso"])
  end

  it 'should not show the planned attributes placeholders' do
    begin
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
      placeholders = change_placeholders
      expect(placeholders[:change_fields]).not_to include(['{{change.planned_effort}}', I18n.t('change_fields.fields.planned_effort'), I18n.t('itil.email_notifications.placeholders.planned_effort', module: :Change), 'planned_effort' ])
    end
  end

  it 'should not show the planned attributes placeholders' do
    begin
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      placeholders = change_placeholders
      expect(placeholders[:change_fields]).to include(['{{change.planned_effort}}', I18n.t('change_fields.fields.planned_effort'), I18n.t('itil.email_notifications.placeholders.planned_effort', module: :Change), 'planned_effort' ])
    end
  end

  it 'should show the task dependency status placeholders when task_sequencing flag is enabled' do
    placeholders = change_placeholders
    expect(placeholders[:changes]).to include(['{{change.task_dependency_status}}', I18n.t("itil.email_notifications.placeholders.task_dependency_status"), I18n.t("itil.email_notifications.placeholders.task_dependency_status"), 'change_task_dependency_status'])
  end

  context 'Workflow routes' do

    it 'index page should return success' do
      wf_name = Faker::Lorem.words(number: 10).join(' ')
      parent_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST[module_name], name: wf_name, validate: true })
      child_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST[module_name], name: "#{wf_name}_child", validate: true, parent_id: parent_workflow.id })
      expect(child_workflow.name).to eq("#{wf_name}_child")

      get :index, format: :json
      expect(response.status).to eq(302)

      get :store_data, format: :json, params: {id: child_workflow.id}
      expect(response.status).to eq(200)

      global_workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      global_workspace.make_current
      allow_any_instance_of(Admin::ChangeWorkflowsController).to receive(:allowed_to_access?).and_return(true)
      allow_any_instance_of(Admin::ChangeWorkflowsController).to receive(:check_user_workspace).and_return(true)

      allow(Workspace).to receive(:current).and_return(global_workspace)
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST[module_name], name: wf_name, validate: true, workspace_id: global_workspace.display_id })
      expect(workflow.workspace_id).to eql(global_workspace.display_id)

      # redirect when workspace_id is not given.
      get :index, format: :json
      expect(response.status).to eq(302)

      get :index, format: :json, params: { workspace_id: global_workspace.display_id }
      expect(response.status).to eq(200)
    end

    it 'store date api should return success without eob and related tickets feature' do
      begin
        @account.features.related_tickets.destroy
        @account.features.employee_onboarding.destroy
        @account.features.offboarding.destroy
        @account.clear_account_features_cache
        wf_name = Faker::Lorem.words(number: 10).join(' ')
        parent_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST[module_name], name: wf_name, validate: true })
        child_workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST[module_name], name: "#{wf_name}_child", validate: true, parent_id: parent_workflow.id })
        expect(child_workflow.name).to eq("#{wf_name}_child")
        get :store_data, format: :json, params: {id: child_workflow.id}
        expect(response.status).to eq(200)
      ensure
        @account.reload
        @account.features.related_tickets.create
        @account.features.employee_onboarding.create
        @account.features.offboarding.create
        @account.clear_account_features_cache
      end
    end

    it 'test expr action should return success' do
      # validation false
      params = {"output_type" => "2", "exp_body" => "2+3", "title" => "2+3", "validate" => "false", "id" => "1"}
      post :test_expr_action, params: params, format: :json
      response_body = JSON.parse(response.body)
      expect(response_body['success']).to eq(true)

      # validation true
      params = {"output_type" => "2", "exp_body" => "2+3", "title" => "2+3", "validate" => "true", "id" => "1"}
      post :test_expr_action, params: params, format: :json
      response_body = JSON.parse(response.body)
      expect(response_body['success']).to eq(false)

      params = {"output_type" => "2", "exp_body" => "2+3", "title" => "2+3", "id" => "1"}
      allow_any_instance_of(Admin::ChangeWorkflowsController).to receive(:resolve_expression).and_raise(Liquid::StandardError)
      post :test_expr_action, params: params, format: :json
      expect(response.status).to eq(200)
    end

    it 'test reader_preview action should return success' do
      params = { all: {'0' => { name: 'text', operator: 'is', value: 'hello'}, '1' => { name: 'number', operator: 'is', value: '1'} }, evaluate_on: '3',
                 order_by: 'ASC', sort_by: 'bo_created_at', evaluate_type: 'custom_objects',
                 preview_code: 'ticket_284_60001', node_id: '60001', node_label_id: '1',
                 id: 1 }

      field_hash_stub = [
        {1 =>
         { 1 =>
           %w[bo_created_by bo_updated_by]
           }, "DATE_TIME" => %w[bo_created_at bo_updated_at], "NUMBER" => %w[bo_display_id number], "TEXT" => ["text"], "PARAGRAPH" => ["para"]
         },
        { "bo_created_by" => 1, "bo_updated_by" => 1, "bo_created_at" => "DATE_TIME", "bo_updated_at" => "DATE_TIME", "bo_display_id" => "NUMBER", "text" => "TEXT", "para" => "PARAGRAPH", "number" => "NUMBER", "cat" => %w[cat_dd1 cat_dd2 cat_dd3] },
        2155973,
        lego_entity_object
      ]

      allow_any_instance_of(Admin::ChangeWorkflowsController).to receive(:field_hash).and_return(field_hash_stub)
      allow_any_instance_of(Admin::ChangeWorkflowsController).to receive(:load_bo).and_return(lego_entity_object)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)

      # proper data
      post :reader_preview, params: params, format: :json
      expect(response.status).to eq(200)

      # no value present
      params[:all] = {'0' => { name: 'text', operator: 'is'} }
      post :reader_preview, params: params, format: :json
      expect(response.status).to eq(200)

      # wrong field name
      params[:all] = {'0' => { name: 'text_field', operator: 'is', value: 'hello'} }
      post :reader_preview, params: params, format: :json
      expect(response.status).to eq(200)

      # dummy lego enity

      local_entity = Lego::LegoEntity.new(dummy_lego_entity_data)
      local_entity_records = LegoRecords.new( { records: [] }, Lego::LegoRecord, local_entity.id.to_i )
      allow(Lego::LegoRecord).to receive(:where).and_return(local_entity_records)
      post :reader_preview, params: params, format: :json
      expect(response.status).to eq(200)

      # nested fields

      allow_any_instance_of(Admin::ChangeWorkflowsController).to receive(:field_hash).and_return(field_hash_stub)
      params[:all] = { '0' => {name: 'cat', operator: 'is', field_type: 'nested_field', value: '1', rule_type: 'nested_rule', nested_rules: { '0' => { name: 'sub_category', value: '2', column_name: 'sub_category'}, '1' => { name: 'item_category', value:'3', column_name: 'item_category'}}, nested_label: 'Hardware'}}
      post :reader_preview, params: params, format: :json
      expect(response.status).to eq(200)

      # empty lego enity
      allow_any_instance_of(Admin::ChangeWorkflowsController).to receive(:field_hash).and_return([false, false, false, nil])
      post :reader_preview, params: params, format: :json
      expect(response.status).to eq(200)
    end
  end

  context 'when CMDB Feature is not present' do
    it 'should return change_events_def without associated_asset_added' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:change)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)
      change_events_def_obj = wf_automation_obj.send(:change_events_def)
      expect(change_events_def_obj.any? { |f| f[0] == :associated_asset_added }).to be(false)
    end
  end

  context 'Change events def when Cmdb feature is enabled' do

    before(:each) do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)
    end

    it 'should return change_events_def with all events for D42 world when itam_powered_from_device42 is enabled' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:change)
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)

      change_events_def_obj = wf_automation_obj.send(:change_events_def)

      events_def = change_events_def_obj.collect { |f| f[0] }
      expected_events = [:associated_d42_asset_added, :associated_d42_device_added, :associated_d42_resource_added, :associated_d42_business_service_added, :impacted_d42_business_service_added]
      expect(expected_events.all? { |e| events_def.include?(e) }).to be(true)
    end

    it 'should not return events applicable for d42 world when itam_powered_from_device42 is not enabled' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:change)
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)

      change_events_def_obj = wf_automation_obj.send(:change_events_def)

      events_def = change_events_def_obj.collect { |f| f[0] }
      not_expected_events = [:associated_d42_asset_added, :associated_d42_device_added, :associated_d42_resource_added, :associated_d42_business_service_added, :impacted_d42_business_service_added]
      expect(not_expected_events.none? { |e| events_def.include?(e) }).to be(true)
      expect(events_def.any? { |f| f == :associated_asset_added }).to be(true)
    end

  end

  context 'When approvers are added' do
    it 'should update cc_email column' do
      change = create_change
      approvers = ["test1@freshservice.com", "test@freshservice.com"]
      # add the first approver
      change.add_approvers_to_cc([approvers[0]])
      expect(change.cc_email[:approvers_emails]).to match_array([approvers[0]])
      # add the same approver
      change.add_approvers_to_cc([approvers[0]])
      expect(change.cc_email[:approvers_emails]).to match_array([approvers[0]])
      # add the second approver
      change.add_approvers_to_cc([approvers[1]])
      expect(change.cc_email[:approvers_emails]).to match_array(approvers)
    end
  end

  context 'System trigger' do
    it 'should trigger workflow when priority is updated' do
      Account.current.features.system_trigger_workflow.create
       @account.all_workflows.where(module_id: 3).destroy_all
      change = create_change
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      sys_workflow_hash = {
          name: 'Change is updated', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: {performer: {system_type: [RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]]}, events: [{name: 'itil_action', value: 'update'}]} ,
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as medium', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium])
                       ]
                   }]
      }
      sys_workflow = create_consolidated_workflow(sys_workflow_hash)
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium])
    ensure
      Account.current.features.system_trigger_workflow.destroy
      workflow.destroy
      sys_workflow.destroy
    end

    it 'should trigger workflow when note is added' do
      Account.current.features.system_trigger_workflow.create
       @account.all_workflows.where(module_id: 3).destroy_all
      change = create_change

      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], target: 'change', event_label: 'Change is created', node_label: 'add note', event: { name: 'itil_action', value: 'update' }, action: { name: 'add_note', body_html_add_note0: "text is added", identity: 'add_note0'  }}
      update_workflow(workflow, create_params)
      workflow.reload

      sys_workflow_hash = {
          name: 'Note is added', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: {performer: {system_type: [RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]]}, events: [{name: 'note_type', value: '--'}]} ,
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      sys_workflow = create_consolidated_workflow(sys_workflow_hash)
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      Account.current.features.system_trigger_workflow.destroy
      workflow.destroy
      sys_workflow.destroy
    end
  end

  context 'Event Performer' do

    before_all do
      @account.features.system_trigger_workflow.create
      @account.all_workflows.where(module_id: 3).destroy_all
    end

    it 'should trigger workflow when agent is performer' do
      change = create_change
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:agent]}"}, events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      workflow.destroy
    end

    context 'when fst_migration is enabled' do
      before { Current::StatusPage.fst_data_migration! }

      it 'should not trigger workflow when agent is performer' do
        change = create_change
        change_impact_before_save = change.priority
        workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                     wf_node: 1,
                     data: { performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:agent]}"}, events: [{name: 'priority', from: '--', to: '--'}]},
                     flow: { 1 => 40001}, label: 'State impact',
                     nodes: [
                       action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
                   }]
        }
        workflow = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          Current.wf_event_trigger_ids = nil
          change.priority = 4
          change.save!
        end
        change.reload
        expect(change.impact).to eq(change_impact_before_save)
      ensure
        workflow.destroy
      end
    end

    it 'should trigger workflow when customer is performer' do
      change = create_change
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:customer]}"}, events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      # logged in as agent, workflow fails
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])

      change = create_change

      # logged in as customer, workflow succeed.
      Sidekiq::Testing.inline! do
        requester = Account.current.requesters.last
        log_in(requester)
        Current.wf_event_trigger_ids = nil
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      workflow.destroy
    end

    it 'should trigger workflow when excluded agent is performer' do
      change = create_change
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:excluded_agent]}"}, events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      # logged in as agent, workflow succeeds
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])

      change = create_change

      # logged in as customer, workflow fails.
      Sidekiq::Testing.inline! do
        requester = Account.current.requesters.last
        log_in(requester)
        Current.wf_event_trigger_ids = nil
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
    ensure
      workflow.destroy
    end

    it 'should trigger workflow when selected member is performer' do
      change = create_change
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:agent]}", members: [User.current.id]}, events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      workflow.destroy
    end
  end

  context 'Meta save' do
    it 'should trigger workflow for different saved changes for same property' do
      @account.all_workflows.where(module_id: 3).destroy_all
      change = create_change
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow(Current).to(receive(:wf_jid).and_return(SecureRandom.uuid))

      allow_any_instance_of(Itil::Change).to(receive(:system_trigger?).and_return(true))
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_locked = true
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_locked = nil
        change.priority = 2
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      workflow.destroy
    end

    it 'should not trigger workflow for same saved changes for same property' do
      @account.all_workflows.where(module_id: 3).destroy_all
      change = create_change
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow(Current).to(receive(:wf_jid).and_return(SecureRandom.uuid))

      allow_any_instance_of(Itil::Change).to(receive(:system_trigger?).and_return(true))
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_locked = true
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_locked = nil
        change.priority = 1
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
    ensure
      workflow.destroy
    end

    it 'should trigger workflow for different saved changes for different property' do
      @account.all_workflows.where(module_id: 3).destroy_all
      change = create_change
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow(Current).to(receive(:wf_jid).and_return(SecureRandom.uuid))

      allow_any_instance_of(Itil::Change).to(receive(:system_trigger?).and_return(true))
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_locked = true
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_locked = nil
        change.subject = Faker::Lorem.sentence(word_count: 2)
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      workflow.destroy
    end

    it 'should not trigger workflow when write file returns error' do
      @account.all_workflows.where(module_id: 3).destroy_all
      change = create_change
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow(Current).to(receive(:wf_jid).and_return(SecureRandom.uuid))

      allow_any_instance_of(Itil::Change).to(receive(:system_trigger?).and_return(true))
      allow(CloudAdapter::Storage).to(receive(:store).and_raise(StandardError))
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_locked = true
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])

    ensure
      workflow.destroy
    end

    it 'should not trigger workflow when read metadata fails' do
      @account.all_workflows.where(module_id: 3).destroy_all
      change = create_change
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow(Current).to(receive(:wf_jid).and_return(SecureRandom.uuid))
      allow_any_instance_of(Itil::Change).to(receive(:system_trigger?).and_return(true))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_locked = true
        change.priority = 4
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])

      allow_any_instance_of(Itil::Change).to(receive(:fetch_saved_changes).and_raise(StandardError))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_locked = nil
        change.subject = Faker::Lorem.sentence(word_count: 2)
        change.save!
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
    ensure
      workflow.destroy
    end
  end

  describe 'watcher' do
    context 'when ember change' do
      before(:each) do
        @wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
        allow(@wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(@wf_automation_obj).to receive(:module_type).and_return(:change)
        allow(@wf_automation_obj).to receive(:department_search_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
        allow(@wf_automation_obj).to receive(:msp_content_change).and_return('testing')
        allow(@wf_automation_obj).to receive(:task_fields).and_return('testing')
      end

      it 'should verify feature is present' do
        change_action_def_obj = @wf_automation_obj.send(:change_actions_def)
        expect(change_action_def_obj.any? { |f| f[:name] == :add_itil_watcher }).to be(true)
      end
    end

    context 'verify workflow actions' do
      before(:each) do
        @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
        @workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'] })
        @user_id = @account.agents.sample.user_id
      end

      it 'should verify add single watcher workflow execution flow' do
        create_params = { target: 'change', performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Change is reported', node_label: 'add itil watcher', event: { name: 'itil_action', value: 'create' }, action: { name: 'add_itil_watcher', value: @user_id }}
        update_workflow(@workflow, create_params)
        @workflow.reload
        Sidekiq::Testing.inline! do
          chan = create_change
          expect(chan.watchers.collect(&:user_id)).to be_eql([@user_id])
        end
      end

      it 'should verify add multiple watcher workflow execution flow' do
        user = add_test_agent(@account)
        watchers = [@user_id, user.id]
        create_params = { target: 'change', performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Change is reported', node_label: 'add itil watcher', event: { name: 'itil_action', value: 'create' }, action: { name: 'add_itil_watcher', value: watchers }}
        update_workflow(@workflow, create_params)
        @workflow.reload
        Sidekiq::Testing.inline! do
          chan = create_change
          expect(chan.watchers.collect(&:user_id)).to be_eql(watchers)
        end
      end

      it 'should verify watcher workflow execution flow if watchers is not sent' do
        create_params = { target: 'change', performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Change is reported', node_label: 'add itil watcher', event: { name: 'itil_action', value: 'create' }, action: { name: 'add_itil_watcher', value: nil }}
        update_workflow(@workflow, create_params)
        @workflow.reload
        Sidekiq::Testing.inline! do
          chan = create_change
          expect(chan.watchers.collect(&:user_id)).to be_eql([])
        end
      end
    end
  end

  context 'when external email is added in send email to action node' do
    it 'should be captured in system changes' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
      allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(Account.current.primary_email_config)
      global_workspace = create_workspaces({name: 'Global Settings', template_type: 0, display_id: 1})
      global_workspace.make_current
      change = create_change({requester_id: @agent.id, workspace_id: global_workspace.display_id})
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } }, workspace_id: global_workspace.display_id }).reload
      workflow.status = Workflow::STATES[:active]
      workflow.position = 1
      workflow.save!
      event = create_event({ wf_node: 1, label: 'Change is updated', flow: { 1 => 40001 }, data: { events: [{ name: 'itil_action', value: 'update' }] }, workspace_id: global_workspace.display_id }, workflow.id)
      email = Faker::Internet.email
      create_node({ label: 'send email to', wf_node: 40001, flow: {}, data: { target: 'change', actions: [{ name: 'send_email_to', email_to: { "external_emails" => email}, email_subject: Faker::Lorem.characters(number: 5), email_body: Faker::Lorem.characters(number: 30) }] } }, event.id)
      external_email_changes = { send_email_to: [{ users: [], cc_emails: {}, requester_groups: [], agent_groups: [], cabs: [], external_emails: [email], email_cc: { users: [], cc_emails: {}, requester_groups: [], agent_groups: [], cabs: [], external_emails: [] }, email_bcc: { users: [], cc_emails: {}, requester_groups: [], agent_groups: [], cabs: [], external_emails: [] } }] }
      expect_any_instance_of(Itil::Change).to receive(:system_changes=).with(construct_system_changes_args(change, workflow, event, external_email_changes)).at_least(:once)
      Sidekiq::Testing.inline! do
        change.priority = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        Current.wf_event_trigger_ids = nil
        change.save!
      end
    ensure
    end
  end

  context 'when email is not added in to emails column for send email to action node' do
    it 'should not be captured in system changes' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      allow_any_instance_of(Workspace).to receive(:sla_policies).and_return(Account.current.sla_policies)
      allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(Account.current.primary_email_config)
      global_workspace = create_workspaces({name: 'Global Settings', template_type: 0, display_id: 1})
      change = create_change({requester_id: @agent.id, workspace_id: global_workspace.display_id})
      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } }, workspace_id: global_workspace.display_id }).reload
      workflow.status = Workflow::STATES[:active]
      workflow.position = 1
      workflow.save!
      event = create_event({ wf_node: 1, label: 'Change is updated', flow: { 1 => 40001 }, data: { events: [{ name: 'itil_action', value: 'update' }] }, workspace_id: global_workspace.display_id }, workflow.id)
      create_node({ label: 'send email to', wf_node: 40001, flow: {}, data: { target: 'change', actions: [{ name: 'send_email_to', email_to: {}, email_subject: Faker::Lorem.characters(number: 5), email_body: Faker::Lorem.characters(number: 30) }] } }, event.id)
      external_email_changes = { send_email_to: [{ users: nil, cc_emails: nil, requester_groups: nil, cabs: [], external_emails: [] }] }
      expect_any_instance_of(Itil::Change).to receive(:system_changes=).with(construct_system_changes_args(change, workflow, event, external_email_changes)).never
      Sidekiq::Testing.inline! do
        change.priority = Itil::ChangeConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        Current.wf_event_trigger_ids = nil
        change.save!
      end
    ensure
    end
  end

  context 'Activation - Deactivation - update and central validation' do
    before(:each) do
      @workflow1 = create_workflow({ account_id: @account.id, module_id: 3 })
      @workflow1.reload
      put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Priority is changed from any to any ', c: 1, r: 1,
                                           token: @workflow1.updated_at.to_i, data: { events: [{ name: 'priority', from: '--', to: '--' }] }.to_json }
      @workflow1.reload
      cab_hash = {}
      cab_hash[cab.id] = cab.agents.ids
      put :node, format: :json, params: { id: @workflow1.id, token: @workflow1.updated_at.to_i, label: 'send approval mail', wf_node: 40_001, stage_id: 1, prev_node: { id: 1 },
                                          data: { 'target': 'change', 'actions': [{ name: 'send_approval_mail', value: cab_hash, approval_type: '1' }] }.to_json, c: 2, r: 1 }
      @workflow1.reload
    end

    it 'update activate column on activation - Flag enabled' do
      allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(false)
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
      expect(@workflow1.status).to eq(Workflow::STATES[:draft])
      expect(@workflow1.activated_at).to be_nil
      expect(@workflow1.activated_by).to be_nil
      expect(@workflow1.deactivated_by).to be_nil
      expect(@workflow1.deactivated_at).to be_nil

      put :activate_deactivate, params: { wf_base: { status: Workflow::STATES[:active] }, id: @workflow1.id }

      @workflow1.reload
      expect(@workflow1.status).to eq(Workflow::STATES[:active])
      expect(@workflow1.activated_at.present?).to be_truthy
      expect(@workflow1.activated_by).to eq(User.current.id)
      expect(@workflow1.deactivated_by).to be_nil
      expect(@workflow1.deactivated_at).to be_nil

      central_payload_keys = @workflow1.collect_properties_v2[:central_properties].keys
      %i[activated_at activated_by deactivated_at deactivated_by].each do |attribute|
        expect(central_payload_keys.include?(attribute)).to be_truthy
      end
    ensure
      @workflow1.destroy
    end
  end

  describe '#wf_params_hash' do
    context 'when devops_platform is enabled' do
      it 'should contain aggregate_conditions' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:itil_modules).and_return(true)
        allow_any_instance_of(Admin::WorkflowsController).to receive(:wf_params_hash).and_return({})
        response = Admin::ChangeWorkflowsController.new.safe_send(:wf_params_hash)
        expect(response[:aggregate_conditions][:work_item]).to contain_exactly([1, 'All Work Items'],
                                                                               [2, 'At least one'],
                                                                               [3, 'At most one'],
                                                                               [4, 'Specific Work Items'],
                                                                               [5, 'No Work Items'])
        expect(response[:aggregate_conditions][:pull_request]).to contain_exactly([1, 'All Pull Requests'],
                                                                                  [2, 'At least one'],
                                                                                  [3, 'At most one'],
                                                                                  [4, 'Specific Pull Requests'],
                                                                                  [5, 'No Pull Requests'])
      end
    end

    context 'when devops_platform is not enabled' do
      it 'should contain aggregate_conditions' do
        allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(false)
        allow_any_instance_of(Admin::WorkflowsController).to receive(:wf_params_hash).and_return({})
        response = Admin::ChangeWorkflowsController.new.safe_send(:wf_params_hash)
        expect(response).to_not have_key(:aggregate_conditions)
      end
    end
  end

  describe 'sub-conditions' do
    before(:each) do
      @conditions = {
        "any": [
          {
            "evaluate_on": "work_item",
            "name": "wk_status",
            "parent_value": "",
            "multilevel_key": "Work Item Fields",
            "multilevel_label": "Work Item Fields.Status",
            "operator": "contains",
            "value": "Plan",
            "aggregate_condition": "4",
            "subconditions": {
              "all": [
                {
                  "name": "wk_title",
                  "operator": "contains",
                  "value": "Test",
                  "evaluate_on": "work_item",
                  "multilevel_key": "Work Item Fields",
                  "multilevel_label": "Work Item Fields.title"
                },
                {
                  "name": "wk_project",
                  "operator": "does_not_contain",
                  "value": "Development",
                  "evaluate_on": "work_item",
                  "multilevel_key": "Work Item Fields",
                  "multilevel_label": "Work Item Fields.project"
                }
              ]
            }
          }
        ]
      }
    end

    describe '#edit_subconditions_data' do
      context 'when filter data is not present' do
        it 'should do nothing' do
          filter_hash = {}
          Admin::ChangeWorkflowsController.new.safe_send(:edit_subconditions_data, filter_hash)
          expect(filter_hash).to eq({})
        end
      end

      context 'when subcondition is not present in the filter data' do
        it 'should do nothing' do
          conditions = {
            "any": [
              {
                "evaluate_on": "work_item",
                "name": "wk_status",
                "parent_value": "",
                "multilevel_key": "Work Item Fields",
                "multilevel_label": "Work Item Fields.Status",
                "operator": "contains",
                "value": "Plan",
                "aggregate_condition": "4",
              }
            ]
          }
          filter_hash = conditions.deep_dup
          Admin::ChangeWorkflowsController.new.safe_send(:edit_subconditions_data, filter_hash)
          expect(filter_hash).to eq(conditions)
        end
      end

      context 'when subcondition is present in the filter data' do
        it 'should allow only specific keys in subconditions' do
          result = {
            "any": [
              {
                "evaluate_on": "work_item",
                "name": "wk_status",
                "parent_value": "",
                "multilevel_key": "Work Item Fields",
                "multilevel_label": "Work Item Fields.Status",
                "operator": "contains",
                "value": "Plan",
                "aggregate_condition": "4",
                "subconditions": {
                  "all": [
                    {
                      "name": "wk_title",
                      "operator": "contains",
                      "value": "Test"
                    },
                    {
                      "name": "wk_project",
                      "operator": "does_not_contain",
                      "value": "Development"
                    }
                  ]
                }
              }
            ]
          }
          filter_hash = @conditions.deep_dup
          Admin::ChangeWorkflowsController.new.safe_send(:edit_subconditions_data, filter_hash)
          expect(filter_hash).to eq(result)
        end
      end
    end

    describe '#decode_subconditions' do
      before(:each) do
        @result = {
          all: [
            {
              name: "wk_title", operator: "contains", value: "Test", evaluate_on: "work_item", multilevel_key: "Work Item Fields", multilevel_label: "Work Item Fields.title"
            },
            {
              name: "wk_project", operator: "does_not_contain", value: "Development", evaluate_on: "work_item", multilevel_key: "Work Item Fields", multilevel_label: "Work Item Fields.project"
            }
          ]
        }
      end

      context 'when subcondition is present' do
        it 'should symbolize all keys in subconditions' do
          filter_hash = {}
          filter_hash[:subconditions] = @conditions.deep_dup.deep_stringify_keys.first[1][0]['subconditions']
          Admin::ChangeWorkflowsController.new.safe_send(:decode_subconditions, filter_hash)
          expect(filter_hash[:subconditions]).to eq(@result)
        end
      end

      context 'when subcondition is not present' do
        it 'should do nothing' do
          filter_hash = @conditions.deep_dup.deep_stringify_keys.first[1][0].except('subconditions')
          Admin::ChangeWorkflowsController.new.safe_send(:decode_subconditions, filter_hash)
          expect(filter_hash['subconditions']).to be_nil
        end
      end
    end
  end

  context 'Should evaluate to true on execution of condition node configured with When a service approval is Requested ' do
    it 'Should evaluate to true on execution of condition node configured with When a service approval is Requested in change workflows' do
      approval_mail_wf = nil
      condition_wf = nil
      change = nil
      user = nil
      user = add_test_agent(@account).make_current
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{ name: 'itil_action', value: 'create' } ] },
                   flow: { 1 => 40001 }, label: 'Change is created',
                   nodes: [
                     { label: 'Send approval mail', wf_node: 40001, data: { target: 'change', actions: [{ name: 'send_approval_mail', value: { 'user_data' => [user.id] }, approval_type: '1' }] } }
                   ]
                 }
        ]
      }
      approval_mail_wf = create_consolidated_workflow(workflow_hash)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 2, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1' },
                                                                                                                             40001 => { c: '3', r: '1' }, 40002 => { c: '2', r: '2' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{ RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone] }" }, events: [{ name: 'itil_action', value: 'create' } ] },
                   flow: { 1 => 20001, 20001 => { 0 => 40001, 1 => 40002 } }, label: 'Change is created',
                   nodes: [
                     filter_hash(20001, :any, 'change', 'approval_status', 'is', '0', 'Change fields.when a service approval is requested', nil, nil, nil,
                                 { multilevel_key: 'Change Fields',  multilevel_label: 'Change Fields.Approval status', parent_value: '' }),
                     action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]),
                     action_hash(40002, 'risk', 'set risk as high', 'risk', Itil::ChangeConstants::RISK_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      condition_wf = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change = create_change
        change.save
        change.reload
      end
      change.reload
      expect(change.risk).to eq(Itil::ChangeConstants::RISK_KEYS_BY_TOKEN[:high])
      expect(change.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
    ensure
      condition_wf&.destroy
      approval_mail_wf&.destroy
      change&.destroy
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['change']).destroy_all
      user&.destroy
    end
  end

  context 'Should not trigger workflow if skip_workflow_execution_attribute is set' do
    it 'should not trigger' do
      @account.all_workflows.where(module_id: 3).destroy_all
      change = create_change
      approval = create_approval(approvable: change, member_id: @account.users.first.id, delegatee_id: @account.users.last.id)
      workflow_hash = {
        name: 'Approval status is changed from any to any', description: '',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { events: [{name: 'approval_status', from: '--', to: '--'}]},
                   flow: { 1 => 40001}, label: 'Approval status changed from Any to Any',
                   nodes: [
                     action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change.skip_workflow_execution = true
        change.set_approval_status(1, approval)
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
    ensure
      workflow.destroy
    end

    it 'should trigger' do
      @account.all_workflows.where(module_id: 3).destroy_all
      change = create_change
      approval = create_approval(approvable: change, member_id: @account.users.first.id, delegatee_id: @account.users.last.id)
      workflow_hash = {
        name: 'Approval status is changed from any to any', description: '',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { events: [{name: 'approval_status', from: '--', to: '--'}]},
                   flow: { 1 => 40001}, label: 'State impact',
                   nodes: [
                     action_hash(40001, 'change', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        change.skip_workflow_execution = nil
        change.set_approval_status(1, approval)
      end
      change.reload
      expect(change.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      workflow.destroy
    end
  end

  context 'Update approval status via workflow' do
    it 'Cancelling approvals in service fails' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow_any_instance_of(::Workflow::Exceptions::ExceptionHandler).to receive(:handle_grpc_failure).and_return(nil)
      @account.all_workflows.where(module_id: 3).destroy_all
      change = create_change
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['change'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{ name: 'itil_action', value: 'update' } ] },
                   flow: { 1 => 40001 }, label: 'Change is updated',
                   nodes: [
                     action_hash(40001, 'change', 'Update approval status', 'approval_status', ::Approval::Record::Base::APPROVAL_STATUS_ID_BY_KEY[:approved])
                   ]
                 }
        ]
      }
      create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        change.priority = 4
        change.save!
      end
    ensure
      change.destroy
      @account.all_workflows.where(module_id: 3).destroy_all
    end
  end

  describe '#module_type' do
    let(:controller) { Admin::ChangeWorkflowsController.new }

    it 'returns :change by default' do
      expect(controller.send(:module_type)).to eq(:change)
    end

    it 'returns the value of @overriden_module_type when defined' do
      controller.instance_variable_set(:@overriden_module_type, :ticket)
      expect(controller.send(:module_type)).to eq(:ticket)
    end

    it 'returns :change when @overriden_module_type is not defined' do
      controller.remove_instance_variable(:@overriden_module_type) if controller.instance_variable_defined?(:@overriden_module_type)
      expect(controller.send(:module_type)).to eq(:change)
    end
  end
end
