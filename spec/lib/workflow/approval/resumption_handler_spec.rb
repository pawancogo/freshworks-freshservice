# frozen_string_literal: false

require 'spec_helper'
require 'securerandom'

RSpec.describe Workflow::Approval::ResumptionHandler do
  include UsersHelper
  include ::Ticket::TicketsTestHelper
  include WorkflowsHelper
  include WorkflowV2ExecutionHelper

  before_all do
    ActsAsTenant.current_tenant = @account
    @user = add_test_agent(@account).make_current
    Account.current.all_workflows.where(module_id: 1).destroy_all
    @workflow = create_workflow
    @ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
  end

  before(:each) do
    Sidekiq::Worker.clear_all
  end

  def create_workflow
    workflow_hash = {
      name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
      status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
      events: [{ wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                 flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
                 nodes: [action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', @user.id.to_s)] },
               {
                 wf_node: 2, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
                 flow: { 2 => { 1 => 40002 } }, label: 'Approval', additional_config: { visible: 0, type: 1 },
                 nodes: [ action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]) ]
               }
      ]
    }
    create_consolidated_workflow(workflow_hash)
  end

  def map_wf_jid_approval_set_ids(hidden_event, wf_jid)
    redis_key = ::Itil::RedisKeys::WF_EXECUTION_LOCK % { account_id: Account.current.id, mod_type: @ticket.class.name.demodulize.downcase, mod_id: @ticket.display_id, wf_jid: wf_jid, event_id: hidden_event.id}
    BaseRedis.set_key(redis_key, "LOCKED")
  end

  def get_wf_jid_approval_sets_mapping(wf_jid, hidden_event_id)
    redis_key = ::Itil::RedisKeys::WF_EXECUTION_LOCK % { account_id: Account.current.id, mod_type: @ticket.class.name.demodulize.downcase, mod_id: @ticket.display_id, wf_jid: wf_jid, event_id: hidden_event_id}
    BaseRedis.get_key(redis_key)
  end

  def delete_wf_jid_approval_sets_mapping(wf_jid, hidden_event_id)
    redis_key = ::Itil::RedisKeys::WF_EXECUTION_LOCK % { account_id: Account.current.id, mod_type: @ticket.class.name.demodulize.downcase, mod_id: @ticket.display_id, wf_jid: wf_jid, event_id: hidden_event_id}
    BaseRedis.remove_key(redis_key)
  end

  def approval_sets_waiting_for_same_event(as_ids, as_statuses, he_id, wf_jid)
    approval_sets = []
    1.upto(as_ids.length) do |i|
      approval_sets << {'_model' => 'approval_set', 'config_type' => 1, 'created_at' => '2025-03-17T10:43:04Z', 'current_approval' => nil, 'id' => as_ids[i - 1], 'name' => 'test', 'status' => as_statuses[i - 1], 'updated_at' => '2025-03-17T10:43:13Z', 'user_id' => 2795, 'wf_event_id' => he_id, 'wf_jid' => wf_jid}
    end
    approval_sets
  end

  def approval_chain(approval_sets, ac_status, ticket_id = @ticket.id, config = ::Approval::Record::Base::APPROVAL_TYPE_ID_BY_KEY[:everyone])
    {'_model' => 'approval_chain', 'approvable_id' => ticket_id, 'approvable_type' => 'Helpdesk::Ticket', 'approval_sets' => approval_sets, 'config_type' => config, 'created_at' => '2025-03-17T10:43:04Z', 'id' => 1, 'level' => 1, 'status' => ac_status, 'updated_at' => '2025-03-17T10:43:12Z'}
  end

  def approval_set_ids(count)
    approval_set_ids = []
    1.upto(count) do |_i|
      approval_set_ids << SecureRandom.random_number(10000)
    end
    approval_set_ids
  end

  def update_hidden_event_proceed_when(type = Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
    hidden_event = @workflow.events.find_by(wf_node: 2)
    hidden_event.data[:proceed_when] = type
    hidden_event.save
    hidden_event
  end

  describe 'approval_chain is everyone' do
    context 'Workflow resumption condition - Every group approves' do
      it 'approval sets in requested state | workflow should not resume' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [0, 0, 0], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 0)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(0)
        end
        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).not_to be_nil

        # clean up redis key
        delete_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)
      end

      it 'approval sets in cancelled state | workflow should not resume' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [3, 3, 3], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 3)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(0)
        end
        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end

      it 'approval sets in approved state | workflow should resume in approved path' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 1, 1], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 1)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(1)
          expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(1)
        end
        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end

      it 'approval sets in approved state | gating key is deleted | workflow should not resume' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 1, 1], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 1)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(0)
        end
      end

      it 'one approval set is rejected | workflow should resume in rejected path' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 1, 2], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 2)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(1)
          expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(2)
        end
        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end
    end

    context 'Workflow resumption condition - Any group approves' do
      it 'approval sets in requested state | workflow should not resume' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:anyone])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [0, 0, 0], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 0)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(0)
        end
        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).not_to be_nil

        # clean up redis key
        delete_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)
      end

      it 'one approval set in approved state | workflow resumes in approved path' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:anyone])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 0, 0], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 1)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(1)
          expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(1)
        end
        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end

      it 'everyone rejected | workflow should resume in rejected path' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:anyone])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [2, 2, 2], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 2)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(1)
          expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(2)
        end
        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end
    end

    context 'Workflow resumption condition - Majority group approves' do
      it 'majority approved' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:majority])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 1, 0], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 1)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(1)
          expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(1)
        end

        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end

      it 'majority rejected' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:majority])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [2, 2, 0], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 2)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(1)
          expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(2)
        end

        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end

      it 'approved, rejected, requested' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:majority])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 2, 0], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 0)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(0)
        end
        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).not_to be_nil

        # clean up redis key
        delete_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)
      end
    end

    context 'Workflow resumption condition - First responder group approves' do
      it 'one approval group is approved - workflow should resume in approved path' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:first_responder])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 0, 0], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 1)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(1)
          expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(1)
        end

        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end

      it 'one approval group rejected - workflow should resume in rejected path' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:first_responder])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [2, 0, 0], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 2)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(1)
          expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(2)
        end

        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end

      it 'all requested' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:first_responder])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [0, 0, 0], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 0)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(0)
        end
        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).not_to be_nil

        # clean up redis key
        delete_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)
      end
    end

    context 'Workflow resumption condition - Entity Approval status' do
      it 'Approval chain is approved' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:approval_status])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 1, 1], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 1)
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(1)
          expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(1)
        end

        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end
    end
  end

  describe 'approval_chain is anyone' do
    context 'Workflow resumption condition - Any group approves' do
      it 'one approval set in approved state | workflow resumes in approved path' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:anyone])
        approval_set_ids = approval_set_ids(3)
        approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 5, 5], hidden_event.id, wf_jid)
        approval_chain = approval_chain(approval_sets, 1, @ticket.id, ::Approval::Record::Base::APPROVAL_TYPE_ID_BY_KEY[:anyone])
        # set redis key
        map_wf_jid_approval_set_ids(hidden_event, wf_jid)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
          resumption_handler.process_resumption_event
          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(1)
          expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(1)
        end
        expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
      end
    end
  end

  context 'Concurrent execution' do
    it 'one approval set in approved state | workflow resumes in approved path' do
      wf_jid = SecureRandom.hex
      hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:anyone])
      approval_set_ids = approval_set_ids(2)
      approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 5], hidden_event.id, wf_jid)
      approval_chain = approval_chain(approval_sets, 1, @ticket.id, ::Approval::Record::Base::APPROVAL_TYPE_ID_BY_KEY[:anyone])
      # set redis key
      map_wf_jid_approval_set_ids(hidden_event, wf_jid)

      allow(BaseRedis).to receive(:remove_key).with("WF_EXECUTION_LOCK:#{Account.current.id}:ticket:#{@ticket.display_id}:#{wf_jid}:#{hidden_event.id}").and_return(0)
      Sidekiq::Testing.fake! do
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
        resumption_handler.process_resumption_event
        approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
        expect(approval_event_execution_job.length).to be_eql(0)
      end

      # clean up redis key
      delete_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)
    end
  end

  context 'Approval set update payload with invalid data' do
    it 'payloads with no wf_event_id' do
      approval_set_ids = approval_set_ids(2)
      approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 1], nil, nil)
      approval_chain = approval_chain(approval_sets, 1)

      Sidekiq::Testing.fake! do
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
        resumption_handler.process_resumption_event
        approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
        expect(approval_event_execution_job.length).to be_eql(0)
      end
    end

    it 'payloads with wf_event_id but no wf_jid' do
      hidden_event = update_hidden_event_proceed_when
      approval_set_ids = approval_set_ids(2)
      approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 1], hidden_event.id, nil)
      approval_chain = approval_chain(approval_sets, 1)

      Sidekiq::Testing.fake! do
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
        resumption_handler.process_resumption_event
        approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
        expect(approval_event_execution_job.length).to be_eql(0)
      end
    end
  end

  context 'redis keys missing' do
    it 'gating key already deleted' do
      wf_jid = SecureRandom.hex
      hidden_event = update_hidden_event_proceed_when
      approval_set_ids = approval_set_ids(2)
      approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 5], hidden_event.id, wf_jid)
      approval_chain = approval_chain(approval_sets, 1)

      Sidekiq::Testing.fake! do
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
        resumption_handler.process_resumption_event
        approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
        expect(approval_event_execution_job.length).to be_eql(0)
      end
    end
  end

  context 'hidden event not available' do
    it 'hidden event available during execution and not during resumption' do
      wf_jid = SecureRandom.hex
      hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
      approval_set_ids = approval_set_ids(3)
      approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [0, 0, 0], hidden_event.id, wf_jid)
      approval_chain = approval_chain(approval_sets, 0)
      # set redis key
      map_wf_jid_approval_set_ids(hidden_event, wf_jid)

      allow(Workflow::WorkflowEvent).to receive(:find_by).and_return(nil)
      Sidekiq::Testing.fake! do
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
        resumption_handler.process_resumption_event
        approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
        expect(approval_event_execution_job.length).to be_eql(0)
      end
      expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
    end

    it 'hidden event soft deleted' do
      wf_jid = SecureRandom.hex
      hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
      approval_set_ids = approval_set_ids(3)
      approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [0, 0, 0], hidden_event.id, wf_jid)
      approval_chain = approval_chain(approval_sets, 0)
      # set redis key
      map_wf_jid_approval_set_ids(hidden_event, wf_jid)

      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:deleted).and_return(true)
      Sidekiq::Testing.fake! do
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
        resumption_handler.process_resumption_event
        approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
        expect(approval_event_execution_job.length).to be_eql(0)
      end
      expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
    end

    it 'fetching hidden event threw Mysql Error' do
      wf_jid = SecureRandom.hex
      hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
      approval_set_ids = approval_set_ids(3)
      approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [0, 0, 0], hidden_event.id, wf_jid)
      approval_chain = approval_chain(approval_sets, 0)
      # set redis key
      map_wf_jid_approval_set_ids(hidden_event, wf_jid)

      expect(NewRelic::Agent).to receive(:notice_error)
      allow(Workflow::WorkflowEvent).to receive(:find_by).and_raise(StandardError)
      Sidekiq::Testing.fake! do
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
        resumption_handler.process_resumption_event
        approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
        expect(approval_event_execution_job.length).to be_eql(0)
      end
      expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).not_to be_nil
    end
  end

  context 'User.current is nil' do
    it 'Approval job should be enqueued with params having user_id value as System user id' do
      wf_jid = SecureRandom.hex
      hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
      approval_set_ids = approval_set_ids(3)
      approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 1, 1], hidden_event.id, wf_jid)
      approval_chain = approval_chain(approval_sets, 1)
      # set redis key
      map_wf_jid_approval_set_ids(hidden_event, wf_jid)

      allow(User).to receive(:current).and_return(nil)
      Sidekiq::Testing.fake! do
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, Account.current.users.first.id)
        resumption_handler.process_resumption_event
        approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
        expect(approval_event_execution_job.length).to be_eql(1)
        expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(1)
      end
      expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
    end

    it 'Approval job should be enqueued with params having user_id value as nil if system_user_from_cache returns nil' do
      wf_jid = SecureRandom.hex
      hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
      approval_set_ids = approval_set_ids(3)
      approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 1, 1], hidden_event.id, wf_jid)
      approval_chain = approval_chain(approval_sets, 1)
      # set redis key
      map_wf_jid_approval_set_ids(hidden_event, wf_jid)

      allow_any_instance_of(Account).to receive(:system_user_from_cache).and_return(nil)
      allow(User).to receive(:current).and_return(nil)
      Sidekiq::Testing.fake! do
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, nil)
        resumption_handler.process_resumption_event
        approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
        expect(approval_event_execution_job.length).to be_eql(1)
        expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(1)
      end
      expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
    end

    it 'Approval job should be enqueued with params having user_id value as System user id' do
      wf_jid = SecureRandom.hex
      hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
      approval_set_ids = approval_set_ids(3)
      approval_sets = approval_sets_waiting_for_same_event(approval_set_ids, [1, 1, 1], hidden_event.id, wf_jid)
      approval_chain = approval_chain(approval_sets, 1)
      # set redis key
      map_wf_jid_approval_set_ids(hidden_event, wf_jid)

      allow(User).to receive(:current).and_return(nil)
      Sidekiq::Testing.fake! do
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, nil)
        resumption_handler.process_resumption_event
        approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
        expect(approval_event_execution_job.length).to be_eql(1)
        expect(approval_event_execution_job.first["args"].first["approval_sets_resumption_status"]).to be_eql(1)
      end
      expect(get_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)).to be_nil
    end
  end

  describe 'subflow functionality' do
    before(:each) do
      Account.current.enable_er_wf_execution_job_id!
      Account.current.enable_er_subflows!

      # Create actual subflow workflow using existing helper
      @subflow = subflow_with_hidden_events

      # Create main workflow with subflow node using existing helper
      @main_workflow = create_workflow

      # Configure subflow node in main workflow
      configure_subflow_node(@main_workflow.events.first, @subflow)
    end

    after(:all) do
      Account.current.clear_er_wf_execution_job_id!
      Account.current.clear_er_subflows!
    end

    context 'when er_subflows feature is enabled' do
      before(:each) do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
      end

      context 'subflow approval sets mapping' do
        it 'should create sf_jid_approval_sets_mapping when subflow approval sets are present' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)
          approval_sets = create_subflow_approval_sets(approval_set_ids, [1, 1], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 1)

          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)

          expect(resumption_handler.sf_jid_approval_sets_mapping).to be_present
          expect(resumption_handler.sf_jid_approval_sets_mapping[wf_jid]).to be_present
          expect(resumption_handler.sf_jid_approval_sets_mapping[wf_jid][subflow_node.id]).to be_present
          parsed_response = JSON.parse(resumption_handler.sf_jid_approval_sets_mapping[wf_jid][subflow_node.id][hidden_event.id].to_json)
          expect(parsed_response).to eq(JSON.parse(approval_sets.to_json))
        end

        it 'should skip approval sets without subflow_node_id in sf mapping' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)

          # Create mixed approval sets - some with subflow_node_id, some without
          approval_sets = []
          approval_sets << create_subflow_approval_sets([approval_set_ids[0]], [1], hidden_event.id, wf_jid, subflow_node.id).first
          approval_sets << approval_sets_waiting_for_same_event([approval_set_ids[1]], [1], hidden_event.id, wf_jid).first

          approval_chain = approval_chain(approval_sets, 1)

          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)

          # Only the one with subflow_node_id should be in sf mapping
          expect(resumption_handler.sf_jid_approval_sets_mapping[wf_jid][subflow_node.id]).to be_present
          expect(resumption_handler.sf_jid_approval_sets_mapping[wf_jid][subflow_node.id][hidden_event.id].length).to eq(1)
          expect(resumption_handler.wf_jid_approval_sets_mapping[wf_jid][hidden_event.id].length).to eq(1)
        end

        it 'should handle multiple subflow nodes for same workflow' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(4)

          # Create approval sets for different subflow nodes
          approval_sets = []
          approval_sets << create_subflow_approval_sets([approval_set_ids[0]], [1], hidden_event.id, wf_jid, subflow_node.id).first
          approval_sets << create_subflow_approval_sets([approval_set_ids[1]], [1], hidden_event.id, wf_jid, subflow_node.id).first
          approval_sets << create_subflow_approval_sets([approval_set_ids[2]], [1], hidden_event.id, wf_jid, subflow_node.id).first
          approval_sets << create_subflow_approval_sets([approval_set_ids[3]], [1], hidden_event.id, wf_jid, subflow_node.id).first

          approval_chain = approval_chain(approval_sets, 1)

          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)

          expect(resumption_handler.sf_jid_approval_sets_mapping[wf_jid][subflow_node.id]).to be_present
          expect(resumption_handler.sf_jid_approval_sets_mapping[wf_jid][subflow_node.id][hidden_event.id].length).to eq(4)
        end
      end

      context 'subflow resumption validation' do
        it 'should trigger subflow resumption when subflow approval sets are present' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)
          approval_sets = create_subflow_approval_sets(approval_set_ids, [1, 1], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 1)

          # Set subflow gating key
          map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)

          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(1)

            job_args = approval_event_execution_job.first["args"].first
            expect(job_args["subflow_node_id"]).to eq(subflow_node.id)
            expect(job_args["wf_event_id"]).to eq(hidden_event.id)
            expect(job_args["wf_jid"]).to eq(wf_jid)
          end

          # Clean up
          delete_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)
        end

        it 'should handle subflow resumption with different approval statuses' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(3)
          approval_sets = create_subflow_approval_sets(approval_set_ids, [1, 2, 0], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 2)

          map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)

          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(1)

            job_args = approval_event_execution_job.first["args"].first
            expect(job_args["approval_sets_resumption_status"]).to eq(2) # rejected status
          end

          delete_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)
        end

        it 'should not resume subflow when approval sets are in requested state' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)
          approval_sets = create_subflow_approval_sets(approval_set_ids, [0, 0], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 0)

          map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)

          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(0)
          end

          # Gating key should still be present
          expect(get_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)).not_to be_nil

          delete_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)
        end

        it 'should handle subflow resumption with cancelled approval sets' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)
          approval_sets = create_subflow_approval_sets(approval_set_ids, [3, 3], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 3)

          map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)

          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(0)
          end

          # Gating key should be deleted for cancelled sets
          expect(get_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)).to be_nil
        end
      end

      context 'subflow idempotency handling' do
        it 'should use subflow idempotency key for subflow resumption' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)
          approval_sets = create_subflow_approval_sets(approval_set_ids, [1, 1], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 1)

          # Don't set the gating key - should not resume
          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(0)
          end
        end

        it 'should handle subflow idempotency key deletion failure' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)
          approval_sets = create_subflow_approval_sets(approval_set_ids, [1, 1], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 1)

          map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)

          # Mock Redis deletion to return 0 (failure)
          allow(BaseRedis).to receive(:remove_key).and_return(0)

          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(0)
          end

          # Clean up
          delete_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)
        end
      end

      context 'mixed workflow and subflow scenarios' do
        it 'should handle both regular workflow and subflow approval sets' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(4)

          # Create mixed approval sets
          approval_sets = []
          approval_sets << create_subflow_approval_sets([approval_set_ids[0]], [1], hidden_event.id, wf_jid, subflow_node.id).first
          approval_sets << create_subflow_approval_sets([approval_set_ids[1]], [1], hidden_event.id, wf_jid, subflow_node.id).first
          approval_sets << approval_sets_waiting_for_same_event([approval_set_ids[2]], [1], hidden_event.id, wf_jid).first
          approval_sets << approval_sets_waiting_for_same_event([approval_set_ids[3]], [1], hidden_event.id, wf_jid).first

          approval_chain = approval_chain(approval_sets, 1)

          # Set both gating keys
          map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)
          map_wf_jid_approval_set_ids(hidden_event, wf_jid)

          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(2) # Both regular and subflow should resume

            # Check subflow job
            subflow_job = approval_event_execution_job.find { |job| job["args"].first["subflow_node_id"] == subflow_node.id }
            expect(subflow_job).to be_present

            # Check regular workflow job
            regular_job = approval_event_execution_job.find { |job| job["args"].first["subflow_node_id"].nil? }
            expect(regular_job).to be_present
          end

          # Clean up
          delete_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)
          delete_wf_jid_approval_sets_mapping(wf_jid, hidden_event.id)
        end
      end

      context 'subflow hidden event handling' do
        it 'should handle deleted hidden event for subflow' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)
          approval_sets = create_subflow_approval_sets(approval_set_ids, [1, 1], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 1)

          map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)

          # Soft delete the hidden event
          hidden_event.destroy!

          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(0)
          end

          # Gating key should be deleted
          expect(get_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)).to be_nil
        end

        it 'should handle missing hidden event for subflow' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)
          approval_sets = create_subflow_approval_sets(approval_set_ids, [1, 1], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 1)

          map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)

          # Delete the hidden event completely
          hidden_event.destroy

          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(0)
          end

          # Gating key should be deleted
          expect(get_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)).to be_nil
        end

        it 'should handle hidden_event_deleted? returning true and execute next statement (line 102)' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)
          approval_sets = create_subflow_approval_sets(approval_set_ids, [1, 1], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 1)

          map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)

          # Soft delete the hidden event to trigger hidden_event_deleted? check
          hidden_event.destroy!

          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            allow(resumption_handler).to receive(:clear_wf_event_from_approval_sets).and_return(true)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(0)
          end

          # Gating key should be deleted when hidden_event_deleted? returns true
          expect(get_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)).to be_nil
        end
      end

      context 'subflow approval set status transformation' do
        it 'should transform peer_responded status for subflow approval sets' do
          wf_jid = SecureRandom.hex
          subflow_node = @main_workflow.events.first.nodes.first
          hidden_event = @main_workflow.events.find_by(wf_node: 2)
          approval_set_ids = approval_set_ids(2)

          # Create approval sets with peer_responded status
          approval_sets = create_subflow_approval_sets(approval_set_ids, [5, 5], hidden_event.id, wf_jid, subflow_node.id)
          approval_chain = approval_chain(approval_sets, 1)

          map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)

          Sidekiq::Testing.fake! do
            resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
            resumption_handler.process_resumption_event

            approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
            expect(approval_event_execution_job.length).to be_eql(1)

            job_args = approval_event_execution_job.first["args"].first
            expect(job_args["approval_sets_resumption_status"]).to eq(1) # Should use approval_chain status
          end

          delete_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)
        end
      end
    end

    context 'when er_subflows feature is disabled' do
      before(:each) do
        Account.current.clear_er_subflows!
      end

      it 'should not create sf_jid_approval_sets_mapping' do
        wf_jid = SecureRandom.hex
        subflow_node = @main_workflow.events.first.nodes.first
        hidden_event = @main_workflow.events.find_by(wf_node: 2)
        approval_set_ids = approval_set_ids(2)
        approval_sets = create_subflow_approval_sets(approval_set_ids, [1, 1], hidden_event.id, wf_jid, subflow_node.id)
        approval_chain = approval_chain(approval_sets, 1)

        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)

        expect(resumption_handler.sf_jid_approval_sets_mapping).to be_nil
      end

      it 'should not trigger subflow resumption logic' do
        wf_jid = SecureRandom.hex
        subflow_node = @main_workflow.events.first.nodes.first
        hidden_event = @main_workflow.events.find_by(wf_node: 2)
        approval_set_ids = approval_set_ids(2)
        approval_sets = create_subflow_approval_sets(approval_set_ids, [1, 1], hidden_event.id, wf_jid, subflow_node.id)
        approval_chain = approval_chain(approval_sets, 1)

        map_subflow_gating_key(hidden_event, wf_jid, subflow_node.id)

        Sidekiq::Testing.fake! do
          resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain, @user.id)
          resumption_handler.process_resumption_event

          approval_event_execution_job = Sidekiq::Worker.jobs.select { |job| job["class"].eql?("Workflow::Callback::Processor::Approval") }
          expect(approval_event_execution_job.length).to be_eql(0)
        end

        # Clean up
        delete_subflow_gating_key(wf_jid, hidden_event.id, subflow_node.id)
      end
    end
  end

  describe 'loop-based workflows with iteration data' do
    before(:each) do
      Account.current.enable_er_wf_execution_job_id!
      Account.current.enable_er_subflows!
      Account.current.toggle_er_wf_loop_node!
    end

    after(:each) do
      Account.current.clear_er_wf_execution_job_id!
      Account.current.clear_er_subflows!
      Account.current.toggle_er_wf_loop_node!
    end

    context 'map_iteration_jid_to_approval_sets method' do
      it 'filters, sorts and maps approval sets with loop iteration data' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
        loop_node_id = 11001
        as_ids = approval_set_ids(3)

        approval_sets = create_loop_approval_sets(
          as_ids,
          [1, 1, 1],
          hidden_event.id,
          wf_jid,
          loop_node_id,
          [3, 1, 2]
        )

        approval_sets += approval_sets_waiting_for_same_event([SecureRandom.random_number(10000)], [1], hidden_event.id, wf_jid)

        approval_chain_hash = approval_chain(approval_sets, 1)
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain_hash, @user.id)

        mapping = resumption_handler.iteration_jid_approval_sets_mapping

        expect(mapping).to be_present
        expect(mapping[wf_jid]).to be_present
        expect(mapping[wf_jid][loop_node_id]).to be_present

        expect(mapping[wf_jid][loop_node_id].keys).to eq([1, 2, 3])

        total_sets = mapping[wf_jid][loop_node_id].values.sum { |h| h.values.flatten.length }
        expect(total_sets).to eq(3)
      end

      it 'handles loop approval sets with subflow_node_id' do
        wf_jid = SecureRandom.hex
        hidden_event = update_hidden_event_proceed_when(Workflow::Constants::WORKFLOW_RESUMPTION_TYPES_BY_TOKEN[:everyone])
        loop_node_id = 11001
        subflow_node_id = 50001
        as_ids = approval_set_ids(2)

        approval_sets = create_loop_approval_sets(
          as_ids,
          [1, 1],
          hidden_event.id,
          wf_jid,
          loop_node_id,
          [1, 1],
          subflow_node_id
        )
        approval_chain_hash = approval_chain(approval_sets, 1)
        resumption_handler = Workflow::Approval::ResumptionHandler.new(@ticket, approval_chain_hash, @user.id)

        mapping = resumption_handler.iteration_jid_approval_sets_mapping

        expect(mapping).to be_present
        expect(mapping[wf_jid]).to be_present
        expect(mapping[wf_jid][loop_node_id]).to be_present
        expect(mapping[wf_jid][loop_node_id][1][subflow_node_id][hidden_event.id].length).to eq(2)
      end
    end
  end
end
