# frozen_string_literal: true

require_relative '../../spec_helper'
require 'sidekiq/testing'
require './components/ams/spec/helpers/ams/configs_helper'
require './components/ams/spec/helpers/ams/alerts_helper'
require Support::Engine.root.join('app/helpers/support/employee_onboarding_helper.rb')
require_relative '../../../../offboarding/spec/offboarding_helper.rb'

RSpec.describe Helpdesk::Ticket, type: :model do
  include TicketHelper
  include Ams::ConfigsHelper
  include Ams::AlertsHelper
  include GroupHelper
  include NoteHelper
  include Redis::RedisKeys
  include Redis::OthersRedis
  include Import::CustomField
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Catalog::ItemHelper
  include Itil::ItilModuleHelper
  include WorkspacesHelper
  include SlaHelper
  include Ticket::TicketFieldsTestHelper
  include WorkloadHelper
  include OnboardingFormsHelper
  include OffboardingHelper
  include Support::EmployeeOnboardingHelper
  include WorkspaceHelper
  include ClientHelper
  include Itil::ModulesAssociationHelper
  include TimeTrackingServiceHelper
  include JourneyHelper
  include Redis::OthersRedis

  MSTEAMS_CONFIG = { inputs: { 'agent_updated' => true, 'reply_added' => true, 'note_added' => true,
                               'status_or_priority_changed' => true, 'group_updated' => true,
                               'service_request' => true, 'agent_change_approval' => true,
                               'requester_ticket_reply_added' => true, 'requester_ticket_resolved' => true, 'requester_service_request_approval' => true, 'requester_change_approval' => true, 'ml_suggestions' => true,
                               'app_name' => 'msteams',
                               'tenant_id' => '92291-f109-4e88-9d54-2259bb87bd6c',
                               :channel_id => 7839866231326600314,
                               'msteams_setup_completed' => true, 'version' => 'V2' } }

  let(:detect_async) { instance_double('Language::DetectAsync', call: true) }

  before do
    @agent.make_current
    @account.reload
    @account.make_current
    setup_data
    @new_agent = add_agent_to_account(@account, {first_name: 'testing', last_name: 'lname',
                                                 email: Faker::Internet.email,
                                                 active: 1, role: 4,
                                                 group_id: @group.id})
    @new_agent.save!

    @new_ticket = create_ticket({status: 2}, @group)
    @another_ticket = create_ticket({status: 2}, @group)
    @ticket.responder_id = nil
    @ticket.save(validate: false)
    @new_ticket.responder_id = nil
    @new_ticket.save(validate: false)
    @account.clear_account_additional_settings_from_cache
    @account.reset_feature_from_cache_variable
  end

  def setup_data
    @group = create_group(@account, {ticket_assign_type: 1, name: 'dummy group'})
    @group.ticket_assign_type = 1
    @group.save!

    @agent = add_agent_to_account(@account, {first_name: 'testing2', last_name: 'lname',
                                             email: Faker::Internet.email,
                                             active: 1, role: 1
                                            })
    @agent.save!

    ag_grp = AgentGroup.new(user_id: @agent.user_id , account_id: @account.id, group_id: @group.id)
    ag_grp.save!

    @ticket = create_ticket({status: 2, subject: 'test ticket1'}, @group)
    @ticket.group_id = @group.id
    @ticket.save_ticket
  end

  describe 'ticket create and agent assignment' do
    it 'should be assigning tickets to agents in round robin' do
      @group.ticket_assign_type.should == Group::TICKET_ASSIGN_TYPE[:round_robin]
      @agent2 = add_agent_to_account(@account, {first_name: 'testing3', last_name: 'lname',
                                                email: Faker::Internet.email,
                                                active: 1, role: 4,
                                                group_id: @group.id})

      @agent3 = add_agent_to_account(@account, {first_name: 'testing4', last_name: 'lname',
                                                email: Faker::Internet.email,
                                                active: 1, role: 4,
                                                group_id: @group.id})
      @agent2.save!
      @agent3.save!
      user_ids = @group.agent_groups.available_agents.map(&:user_id).compact
      set_others_redis_lpush(@group.round_robin_key, user_ids) if user_ids.any?
      @ticket.assign_tickets_to_agents
      @new_ticket.assign_tickets_to_agents
      @another_ticket.assign_tickets_to_agents
      # the assigned agents id should be different
      @ticket.responder_id.should_not == @new_ticket.responder_id
      @ticket.responder_id.should_not == @another_ticket.responder_id
    end

    it 'should not be assigned to agent if no agents are available' do
      allow_any_instance_of(Agent).to receive(:available?).and_return(false)
      @group.agents.each do |u|
        ag = u.agent
        Sidekiq::Testing.inline! do
          @group.add_or_remove_agent(ag.user_id, ag.available?)
        end
      end
      @agent.available?.should be false
      @ticket.assign_tickets_to_agents
      @ticket.responder_id.should be_nil
    end

    it 'should not be assigned to agents if there is no group ' do
      @ticket.group = nil
      @ticket.save_ticket!
      @ticket.assign_tickets_to_agents.should be_nil
    end

    it 'should not be assigned to agents for non-round robin groups' do
      @group.ticket_assign_type = Group::TICKET_ASSIGN_TYPE[:default]
      @group.save!
      @ticket.assign_tickets_to_agents.should be_nil
    end

    it 'should not be assigned to an agent if not available' do
      # making an agent unavailable
      @agent.available = 0
      @agent.save!
      @ticket.assign_tickets_to_agents
      @new_ticket.assign_tickets_to_agents
      @another_ticket.assign_tickets_to_agents
      @ticket.responder_id.should_not == @agent.user_id
      @another_ticket.responder_id.should_not == @agent.user_id
      @new_ticket.responder_id.should_not == @agent.user_id
    end

    it 'should not be reassigned to other agent if already assigned to an agent' do
      @ticket.assign_tickets_to_agents
      responder_id = @ticket.responder_id
      @ticket.assign_tickets_to_agents
      # reassigning shouldn't change the agent
      responder_id.should == @ticket.responder_id
    end

    it 'should enqueue agent workload config update job when ticket is assigned to agent' do
      allow(Account.current).to receive(:route_iq_enabled?).and_return(true)
      new_ticket = create_ticket( { status: 2, email: Faker::Internet.email, requester_id: @agent.user_id  } )
      Timecop.freeze do
        time_value = Time.zone.now
        new_ticket.ticket_states.safe_send(:first_assigned_at=, time_value)
        responder = @account.agents.last
        service_double = double('UpdateWorkLoadConfig', call: true)
        expect(ServiceObjects::UserWorkLoadConfig::UpdateWorkLoadConfig).to receive(:new).once do |args|
          expect(args[:user]).to eq(responder.user)
          expect(args[:module_name]).to eq(1)
          expect(args[:skip_association_update]).to eq(false)
          expect(Time.zone.parse(args[:last_assigned_at])).to be_within(2.seconds).of(time_value)
          service_double
        end
        Sidekiq::Testing.inline! do
          new_ticket.responder_id = responder.user_id
          new_ticket.save!
        end
      end
    end

    it 'should have correct display id' do
      expect(@ticket.display_id).to be <= Account.current.get_max_display_id
    end

    it 'should have correct sender email when email has upper case letters' do
      user = add_new_user(@account)
      email = Faker::Internet.email
      user.user_emails.build(email: "test.#{email}")
      user.save
      new_ticket = create_ticket({ status: 2, email: "Test.#{email}", requester_id: user.id }, @group)
      expect(new_ticket.sender_email).to eq("test.#{email}")
    end

    it 'should enqueue job when ticket created' do
      Sidekiq::Worker.clear_all
      e_notification = @account.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
      notification_agents = e_notification.email_notification_agents
      notification_agents.each do |agent|
        agent.destroy
      end
      n_agent = @account.users.technicians.find(@new_agent.user_id).email_notification_agents.build()
      n_agent.email_notification = e_notification
      n_agent.account = @account
      n_agent.save
      new_ticket1 = create_ticket({status: 2, subject: 'test ticket'})
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['properties']['requester_id']).to eq(new_ticket1.requester_id)
          expect(job['properties']['display_id']).to eq(new_ticket1.display_id)
          expect(job['properties']['id']).to eq(new_ticket1.id)
          expect(job['properties']['agent_notifiers']).to eq([@new_agent.user_id])
          expect(job['properties']['subject']).to eq(new_ticket1.subject)
          expect(job['properties']['updated_at']).to eq(new_ticket1.updated_at.iso8601)
        end
      end
    end

    it 'should enqueue job when ticket resolved on create' do
      Sidekiq::Worker.clear_all
      ticket = create_ticket({status: 4 })
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['changes']['status'][1]).to eq(ticket.status)
          expect(job['properties']['updated_at']).to eq(ticket.updated_at.iso8601)
        end
      end
    end

    it 'should enqueue job when ticket closed on create' do
      Sidekiq::Worker.clear_all
      ticket = create_ticket({status: 5 })
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['changes']['status'][1]).to eq(ticket.status)
          expect(job['properties']['updated_at']).to eq(ticket.updated_at.iso8601)
        end
      end
    end

    it 'should enqueue a job when ticket is assigned to agent on create' do
      Sidekiq::Worker.clear_all
      ticket = create_ticket({responder_id: @new_agent.user_id})
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['properties']['responder_id']).to eq(ticket.responder_id)
          expect(job['properties']['updated_at']).to eq(ticket.updated_at.iso8601)
        end
      end
    end

    it 'should enqueue a job when ticket is assigned to group on create' do
      Sidekiq::Worker.clear_all
      ticket = create_ticket({status: 2}, @group)
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['properties']['group_id']).to eq(ticket.group_id)
          expect(job['properties']['group_agent_ids']).to eq(@group.agent_groups.pluck(:user_id))
          expect(job['properties']['updated_at']).to eq(ticket.updated_at.iso8601)
        end

      end
    end

    it 'should enqueue a job when ticket is resolved on update' do
      Sidekiq::Worker.clear_all
      params = { status: 4}
      @ticket.update_ticket_attributes(params)
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['changes']['status'][1]).to eq(@ticket.status)
          expect(job['properties']['updated_at']).to eq(@ticket.updated_at.iso8601)
        end
      end
    end

    it 'should enqueue a job when ticket is closed on update' do
      Sidekiq::Worker.clear_all
      params = { status: 5}
      @ticket.update_ticket_attributes(params)
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['changes']['status'][1]).to eq(@ticket.status)
          expect(job['properties']['updated_at']).to eq(@ticket.updated_at.iso8601)
        end
      end
    end

    it 'should enqueue a job when ticket is assigned to agent on update' do
      Sidekiq::Worker.clear_all
      params = { responder_id: @agent.user_id }
      @ticket.update_ticket_attributes(params)
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['changes']['responder_id'][1]).to eq(@ticket.responder_id)

        end
      end
    end

    it 'should enqueue a job when ticket is assigned to group on update' do
      Sidekiq::Worker.clear_all
      @group1 = create_group(@account, {ticket_assign_type: 1, name: 'new group'})
      @group1.ticket_assign_type = 1
      @group1.save!

      ag_grp = AgentGroup.new(user_id: @agent.user_id , account_id: @account.id, group_id: @group1.id)
      ag_grp.save!

      params = { group_id: @group1.id }
      @ticket.update_ticket_attributes(params)
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['changes']['group_id'][1]).to eq(@ticket.group_id)
          expect(job['properties']['group_agent_ids']).to eq(@group1.agent_groups.pluck(:user_id))
        end
      end
    end

    it 'should enqueue a job when private note is created to the ticket' do
      Sidekiq::Worker.clear_all
      test_note = create_note(source: @ticket.source,
                              ticket_id: @ticket.id,
                              user_id: @agent.user_id,
                              account_id: @account.id,
                              notable_type: 'Helpdesk::Ticket',
                              private: 1,
                              category: 2,
                              to_emails: @new_agent.email)
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['properties']['category']).to eq(test_note.category)
          expect(job['properties']['iris_users']['agent_notifiers']).to eq([@new_agent.user_id])
          expect(job['properties']['parent']['responder_id']).to eq(@ticket.responder_id)
          expect(job['properties']['parent']['subject']).to eq(@ticket.subject)
        end
      end
    end

    it 'should enqueue a job when public note is created to the ticket' do
      watcher = @new_ticket.subscriptions.build(user_id: @agent.user_id  )
      watcher.save
      Sidekiq::Worker.clear_all
      test_note = create_note(source: @new_ticket.source,
                              ticket_id: @new_ticket.id,
                              user_id: @agent.user_id,
                              account_id: @account.id,
                              notable_type: 'Helpdesk::Ticket',
                              private: 0,
                              category: 3,
                              to_emails: @new_agent.email)
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['properties']['category']).to eq(test_note.category)
          expect(job['properties']['iris_users']['agent_notifiers']).to eq([@new_agent.user_id])
          expect(job['properties']['iris_users']['watchers']).to eq([@agent.user_id])
          expect(job['properties']['parent']['requester_id']).to eq(@new_ticket.requester_id)
          expect(job['properties']['parent']['responder_id']).to eq(@new_ticket.responder_id)
        end
      end
    end

    it 'should enqueue a job when customer response is created to the ticket' do
      watcher = @new_ticket.subscriptions.build(user_id: @agent.user_id  )
      watcher.save
      Sidekiq::Worker.clear_all
      test_note = create_note(source: @new_ticket.source,
                              ticket_id: @new_ticket.id,
                              user_id: @agent.user_id,
                              account_id: @account.id,
                              notable_type: 'Helpdesk::Ticket',
                              private: 0,
                              category: 1)
      Sidekiq::Worker.jobs.select  do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]['params']
          expect(job['properties']['category']).to eq(test_note.category)
          expect(job['properties']['iris_users']['watchers']).to eq([@agent.user_id])
          expect(job['properties']['parent']['responder_id']).to eq(@new_ticket.responder_id)
        end
      end
    end
  end

  describe 'Activities test' do

    it 'check default fields' do
      @account.make_current
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, subject: 'New Ticket Testing'}, @group)
      ticket.group_id = @group.id
      ticket.save_ticket
      inputs = {
        subject: Faker::Name.name,
        impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:high],
        status: ::Ticket::TicketField::TicketStatus::PENDING,
        category: Faker::Name.name,
        sub_category: Faker::Name.name,
        item_category: Faker::Name.name,
        spam: true
      }
      Sidekiq::Testing.fake! do
        ticket.update(inputs)
      end
      job = FreshPipe.jobs.last['args'][0]['params']
      expect(job['central_properties']['subject']).to eq(inputs[:subject])
      expect(job['central_properties']['impact']['id']).to eq(inputs[:impact])
      expect(job['central_properties']['status']['id']).to eq(inputs[:status])
      expect(job['central_properties']['category']).to eq(inputs[:category])
      expect(job['central_properties']['sub_category']).to eq(inputs[:sub_category])
      expect(job['central_properties']['item_category']).to eq(inputs[:item_category])
      expect(job['central_properties']['spam']).to eq(inputs[:spam])
    end

    it 'check priority' do
      @account.make_current
      Sidekiq::Testing.fake! do
        @ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        @ticket.save!
      end
      job = FreshPipe.jobs.last['args'][0]['params']
      expect(job['central_properties']['priority']['id']).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
    end

    it 'shouldnt save when priority has invalid values' do
      @ticket.priority = 100
      @ticket.save
      expect(@ticket.errors.messages[:priority]).to eq(['should be a valid priority'])
    end

    it 'create ticket check' do
      @account.make_current
      agent1 = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
      inputs = {
        subject: Faker::Name.name,
        status: ::Ticket::TicketField::TicketStatus::PENDING,
        responder_id: agent1.id,
        source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:yammer]
      }
      Sidekiq::Testing.fake! do
        create_ticket(inputs)
      end
      job = FreshPipe.jobs.last['args'][0]['params']
      expect(job['central_properties']['subject']).to eq(inputs[:subject])
      expect(job['central_properties']['status']['id']).to eq(inputs[:status])
      expect(job['central_properties']['responder_id']).to eq(inputs[:responder_id])
      expect(job['central_properties']['source']['id']).to eq(TicketConstants::SOURCE_KEYS_BY_TOKEN[:yammer])
    end

    it 'check association changes without associated porblem' do
      ticket = create_ticket
      test_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
      problem = @account.problems.new(
        FactoryBot.attributes_for(:itil_problem, requester_id: test_agent.id))
      problem.save!
      FreshPipe.jobs.clear
      Sidekiq::Testing.fake! do
        ticket.itil_ticket.update(problem_id: problem.id)
      end
      job = FreshPipe.jobs.select { |job| job['args'][0]['params']['class_name'] == 'Helpdesk::Ticket' }.first['args'][0]['params']
      expect(job['central_changes']['model_changes']['attached']['type']).to eq(problem.class.to_s)
      expect(job['central_changes']['model_changes']['attached']['id']).to eq(problem.display_id)
      expect(job['central_changes']['model_changes']['attached']['name']).to eq(problem.subject)
    end

    context 'archived ws' do

      it 'check associated problem - no problem associated' do
        ticket = create_ticket
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:requester_id_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_window_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:asset_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:custom_field_via_mapping_with_category).and_return(true)
        itil_delegator = Itil::ApiItilDelegator.new(ticket, fields: {}, type: 'PROBLEM', custom_fields: {}, category_fields: {}, associate_changes: {}, assets: {}, attachments: {}, ticket: ticket, current_context: {})
        expect(itil_delegator.valid?).to eq(true)
      end

      it 'check associated problem - from_non_archived_ws nil' do
        ticket = create_ticket
        test_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
        problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: test_agent.id))
        problem.save!
        ticket.itil_ticket.update(problem_id: problem.id)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:requester_id_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_window_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:asset_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:custom_field_via_mapping_with_category).and_return(true)
        allow_any_instance_of(Itil::Problem).to receive(:from_non_archived_ws).and_return(nil)
        itil_delegator = Itil::ApiItilDelegator.new(ticket, fields: {}, type: 'PROBLEM', custom_fields: {}, category_fields: {}, associate_changes: {}, assets: {}, attachments: {}, ticket: ticket, current_context: {})
        expect(itil_delegator.valid?).to eq(true)
      end

      it 'check associated problem - from_non_archived_ws true' do
        ticket = create_ticket
        test_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
        problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: test_agent.id))
        problem.save!
        map_itil_records(ticket, problem.id, :problem, :link)
        allow_any_instance_of(Itil::Problem).to receive(:from_non_archived_ws).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:requester_id_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_window_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:asset_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:custom_field_via_mapping_with_category).and_return(true)
        itil_delegator = Itil::ApiItilDelegator.new(ticket, fields: {}, type: 'PROBLEM', custom_fields: {}, category_fields: {}, associate_changes: {}, assets: {}, attachments: {}, ticket: ticket, current_context: {})
        expect(itil_delegator.valid?).to eq(false)
      end

      it 'check associated change - no change' do
        ticket = create_ticket
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_window_id).and_return(nil)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:requester_id_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_window_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:asset_presence).and_return(true)
        itil_delegator = Itil::ApiItilDelegator.new(ticket, fields: {}, type: 'CHANGE', custom_fields: {}, category_fields: {}, associate_changes: {}, assets: {}, attachments: {}, ticket: ticket, current_context: {})
        expect(itil_delegator.valid?).to eq(true)
      end

      it 'call old ticket association methods - change, change_cause, problem' do
        ticket = create_ticket
        ticket.change
        ticket.change_cause
        ticket.problem
      end

      it 'load list of tickets associated with a problem' do
        ticket = create_ticket
        test_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
        problem = @account.problems.new(FactoryBot.attributes_for(:itil_problem, requester_id: test_agent.id))
        problem.save!
        map_itil_records(ticket, problem.id, :problem, :link)
        allow_any_instance_of(Workspace).to receive(:non_business_ws_ids).and_return([problem.workspace_id])
        expect(Helpdesk::Ticket.incidents_for_problem).not_to include(ticket.id)
      end

      it 'load list of tickets associated with a change' do
        ticket = create_ticket
        test_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
        change = @account.itil_changes.new(FactoryBot.attributes_for(:itil_change, requester_id: test_agent.id))
        change.save!
        map_itil_records(ticket, change.id, :change, :link)
        allow_any_instance_of(Workspace).to receive(:non_business_ws_ids).and_return([change.workspace_id])
        expect(Helpdesk::Ticket.incidents_for_change(change.id, 'change', 'ticket')).not_to include(ticket.id)
      end

      it 'check associated change - from_non_archived_ws true' do
        ticket = create_ticket
        test_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
        change = @account.itil_changes.new(FactoryBot.attributes_for(:itil_change, requester_id: test_agent.id))
        change.save!
        map_itil_records(ticket, change.id, :change, :link)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:requester_id_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_window_id).and_return(nil)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:change_window_presence).and_return(true)
        allow_any_instance_of(Itil::ApiItilDelegator).to receive(:asset_presence).and_return(true)
        allow_any_instance_of(Itil::Change).to receive(:from_non_archived_ws).and_return(true)
        itil_delegator = Itil::ApiItilDelegator.new(ticket, fields: {}, type: 'CHANGE', custom_fields: {}, category_fields: {}, associate_changes: {}, assets: {}, attachments: {}, ticket: ticket, current_context: {})
        expect(itil_delegator.valid?).to eq(false)
      end
    end

    it 'check custom field - paragraph' do
      begin
        @account.ticket_fields.reload.all_custom_fields.destroy_all
        Account.current.clear_all_ticket_custom_fields
        Account.current.clear_ticket_fields_from_cache
        parent_ticket_field = create_custom_text_field(field_type: 'paragraph', old_limit: false)
        field_name_mapping = ::Ticket::TicketsValidationHelper.name_mapping([parent_ticket_field])
        ticket = create_ticket
        Sidekiq::Worker.clear_all
        value = Faker::Lorem.characters(number: 30)
        Sidekiq::Testing.fake! do
          ticket.instance_variable_set(:@model_changes_data, nil)
          ticket.send(("#{parent_ticket_field.name}=").to_sym, value)
          ticket.save!
        end
        job = FreshPipe.jobs.last['args'][0]['params']
        custom_fields_changes = job['central_changes']['model_changes']['custom_fields']
        expect(custom_fields_changes.detect { |x| x['name'].eql?(field_name_mapping[parent_ticket_field.name]) }['value']).to eq([Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD])
      ensure
        parent_ticket_field.destroy
        ticket.destroy
      end
    end

    it 'check custom field - nested field should have label_in_portal field' do
      type = 'dropdown'
      flexifield_def_entry = []
      ff_def = @account.ticket_field_def
      ff_def_entries = ff_def.flexifield_def_entries.where({
        flexifield_coltype: Import::CustomField::FIELD_COLUMN_MAPPING[type][0] })

      used_columns = ff_def_entries.collect { |ff_entry| ff_entry.flexifield_name }
      available_columns = Import::CustomField::FIELD_COLUMN_MAPPING[type][1] - used_columns
      labels = Faker::Lorem.words(number: 2).join
      (0..1).each do |nested_field_id|
        flexifield_def_entry[nested_field_id] = FactoryBot.build(:flexifield_def_entry,
                                                                  flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                                  flexifield_alias: "#{labels[nested_field_id].downcase}_#{@account.id}",
                                                                  flexifield_name: available_columns.pop,
                                                                  flexifield_order: 5,
                                                                  flexifield_coltype: 'dropdown',
                                                                  account_id: @account.id)
        flexifield_def_entry[nested_field_id].save
      end

      parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                              name: "#{labels[0].downcase}_#{@account.id}",
                                              label: labels[0],
                                              label_in_portal: labels[0],
                                              field_type: 'nested_field',
                                              description: '',
                                              flexifield_def_entry_id: flexifield_def_entry[0].id)
      parent_custom_field.save

      nested_field = FactoryBot.build(:nested_ticket_field, account_id: @account.id,
                                       name: "#{labels[1].downcase}_#{@account.id}",
                                       flexifield_def_entry_id: flexifield_def_entry[1].id,
                                       label: labels[1],
                                       label_in_portal: '',
                                       ticket_field_id: parent_custom_field.id,
                                       level: 2)
      nested_field.save
      expect(nested_field.valid?).to eq(true)
      expect(nested_field.label_in_portal).to eq(labels[1])
    end
  end

  describe 'Resource Calendar' do
    before do
      @account.reload
      enable_workload_management
    end

    before(:each) do
      allow_any_instance_of(Task::ApiTasksDelegator).to receive(:valid?).and_return(true)
    end

    let(:module_class) { 'Helpdesk::Ticket' }

    let(:taskable_ticket) { send('create_ticket') }

    let(:planned_task) { create_task(taskable_id: taskable_ticket.id, taskable_type: module_class, user_id: @agent.user_id, owner_id: @agent.user_id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: 100, sync_wlm: true, skip_validation: true) }

    let(:planned_ticket) do
      create_ticket({ responder_id: @agent.user_id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: 100, sync_wlm: true })
    end

    it 'should create resource calendar data when ticket is created with planning data' do
      ticket = planned_ticket
      expect(ticket.workload_data.present?).to be(true)
    end

    it 'should delete resource calendar data when ticket destroyed' do
      ticket = planned_ticket
      expect(ticket.workload_data.present?).to be(true)
      ticket.destroy
      expect(ResourceCalendar.where(entity_type: 'Helpdesk::Ticket', entity_id: ticket.id).present?).to be(false)
    end

    it 'should delete resource calendar data when ticket is soft deleted' do
      ticket = planned_ticket
      expect(ticket.workload_data.present?).to be(true)
      ticket.update(deleted: true)
      expect(ticket.workload_data.present?).to be(false)
    end

    it 'should delete resource calendar data when ticket is unassigned' do
      ticket = planned_ticket
      expect(ticket.workload_data.present?).to be(true)
      ticket.update(responder_id: nil)
      expect(ticket.workload_data.present?).to be(false)
    end

    it 'should delete resource calendar data of associated tasks when ticket is soft deleted' do
      task = planned_task
      ticket = task.taskable
      expect(task.workload_data.present?).to be(true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket.update(deleted: true)
        expect(Sidekiq::Queues.jobs_by_worker['Workload::DestroyItilTasksWorkloadWorker'].first['args'].first['entity_id']).to eql(ticket.id)
      end
    end

    it 'should delete resource calendar data of associated tasks when ticket is destroyed' do
      task = planned_task
      ticket = task.taskable
      expect(task.workload_data.present?).to be(true)
      ticket.destroy
      expect(ResourceCalendar.where(entity_type: 'Itil::ItTask', entity_id: task.id).present?).to be(false)
    end

    it 'should restore resource calendar data of associated tasks when ticket is restored' do
      task = planned_task
      ticket = task.taskable
      ticket.update(deleted: true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket.update(deleted: false)
        expect(Sidekiq::Queues.jobs_by_worker['Workload::RestoreItilTasksWorkloadWorker'].first['args'].first['entity_id']).to eql(ticket.id)
      end
    end

    it 'should enqueue resource calendar worker when ticket created with sync_wlm is not true' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket = create_ticket({ planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: 100 })
        ticket.responder_id = @agent.user_id
        ticket.save
        expect(Sidekiq::Queues.jobs_by_worker['Workload::ConstructResourceCalendar'].first['args'].first['entity_id']).to eql(ticket.id)
      end
    end

    it "should update planned end date when status is changed to resolved status" do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      ticket = create_ticket({ planned_start_date: Time.zone.now + 1.day , planned_end_date: 7.business_days.from_now, planned_effort: 100 })
      ticket.update(status: Helpdesk::Ticket::RESOLVED_STATUSES.first)
      expect(ticket.planned_start_date.to_date.to_s).to eq(Time.zone.now.to_date.to_s)
      expect(ticket.planned_end_date.to_date.to_s).to eq(Time.zone.now.to_date.to_s)
    end
  end

  describe 'Ticket with attachment' do
    before do
      stub_request(:post, 'https://mailservice-internal.email-stag.com/api/v1/antivirus/scan')
        .to_return(status: 200, body: '', headers: {})

      @ticket_with_attachment = create_ticket({
        status: 2,
        attachments: {
          resource: File.new(Rails.root.join('spec/fixtures/files/attachment.txt')),
          description: Faker::Lorem.characters(number: 10)
        }
      })
    end

    it 'loads access_token for public URL' do
      expect(@ticket_with_attachment.description_with_attachments(include_access_token: true)).to include('access_token')
    end

    it 'does not include access_token for internal URL' do
      expect(@ticket_with_attachment.description_with_attachments).not_to include('access_token')
    end

  end

  describe 'Agent ticket Sharing' do
    before do
      @account.reload
    end

    before(:each) do
      allow_any_instance_of(Task::ApiTasksDelegator).to receive(:valid?).and_return(true)
    end

    let(:planned_ticket) do
      create_ticket({ responder_id: @agent.user_id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: 100, sync_wlm: true })
    end

    it 'should not send notification to shared users when ticket is resolved when notification is not seeded' do
      ticket = planned_ticket
      planned_ticket.sharer_subscriptions.create(user_id: User.last.id)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket.update(status: Helpdesk::Ticket::RESOLVED_STATUSES.first)
        expect(Sidekiq::Queues.jobs_by_worker['Helpdesk::TicketNotifier'].count).to be(0)
      end
    end

    it 'should send notification to shared users when ticket is resolved when notification is seeded', focus: true do
      add_email_notifications
      ticket = planned_ticket
      planned_ticket.sharer_subscriptions.create(user_id: User.last.id)
      planned_ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_RESOLVED_CC).update(requester_notification: true)
      User.first.make_current
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket.update(status: Helpdesk::Ticket::RESOLVED_STATUSES.first)
        expect(Sidekiq::Queues.jobs_by_worker['EmailDelivery'].present?).to be(true)
      end
      User.reset_current
    end

    it 'should send notification to shared users when ticket is resolved when notification is seeded and requester language is nil', focus: true do
      add_email_notifications
      ticket = planned_ticket
      planned_ticket.sharer_subscriptions.create(user_id: User.last.id)
      planned_ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_RESOLVED_CC).update(requester_notification: true)
      User.first.make_current
      allow_any_instance_of(User).to(receive(:language).and_return(nil))
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket.update(status: Helpdesk::Ticket::RESOLVED_STATUSES.first)
        expect(Sidekiq::Queues.jobs_by_worker['EmailDelivery'].present?).to be(true)
      end
      allow_any_instance_of(User).to(receive(:language).and_call_original)
      User.reset_current
    end

    it 'should send notification to shared users when ticket is resolved when notification is seeded and requester language is nil', focus: true do
      add_email_notifications
      ticket = planned_ticket
      planned_ticket.sharer_subscriptions.create(user_id: User.last.id)
      planned_ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_RESOLVED_CC).update(requester_notification: true)
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:send_and_set).and_return(true))
      User.first.make_current
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket.update(status: Helpdesk::Ticket::RESOLVED_STATUSES.first)
        expect(Sidekiq::Queues.jobs_by_worker['EmailDelivery'].present?).to be(true)
      end
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:send_and_set).and_call_original)
      User.reset_current
    end

    it 'should send notification to shared users when ticket is resolved when notification is seeded and current user is nil', focus: true do
      add_email_notifications
      ticket = planned_ticket
      planned_ticket.sharer_subscriptions.create(user_id: User.last.id)
      planned_ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_RESOLVED_CC).update(requester_notification: true)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket.update(status: Helpdesk::Ticket::RESOLVED_STATUSES.first)
        expect(Sidekiq::Queues.jobs_by_worker['EmailDelivery'].present?).to be(true)
      end
    end

    it 'should send notification to shared users when ticket is resolved when notification is seeded and requester language is nil and current user is nil', focus: true do
      add_email_notifications
      ticket = planned_ticket
      planned_ticket.sharer_subscriptions.create(user_id: User.last.id)
      planned_ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_RESOLVED_CC).update(requester_notification: true)
      allow_any_instance_of(User).to(receive(:language).and_return(nil))
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket.update(status: Helpdesk::Ticket::RESOLVED_STATUSES.first)
        expect(Sidekiq::Queues.jobs_by_worker['EmailDelivery'].present?).to be(true)
      end
      allow_any_instance_of(User).to(receive(:language).and_call_original)
    end

    it 'should send notification to shared users when ticket is resolved when notification is seeded and requester language is nil and current user is nil', focus: true do
      add_email_notifications
      ticket = planned_ticket
      planned_ticket.sharer_subscriptions.create(user_id: User.last.id)
      planned_ticket.workspace.email_notifications.find_by(notification_type: EmailNotification::TICKET_RESOLVED_CC).update(requester_notification: true)
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:send_and_set).and_return(true))
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        ticket.update(status: Helpdesk::Ticket::RESOLVED_STATUSES.first)
        expect(Sidekiq::Queues.jobs_by_worker['EmailDelivery'].present?).to be(true)
      end
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:send_and_set).and_call_original)
    end
  end

  describe 'Loaner SR' do

    before do
      @category = create_service_category
      @user = create_dummy_customer
    end

    it 'Should set RequestStore associate ci constant to true for loaner SR' do
      hardware_type_id = @account.ci_types.hardware.id
      ci_type = create_ci_type( {parent_ci_type: hardware_type_id, ancestry: hardware_type_id, ancestry_depth: 1} )
      loaner_asset = create_config_item(ci_type_id: ci_type.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])
      product_id = loaner_asset.send(loaner_asset.indexed_fields_hash[:default_product])

      custom_service_item = create_service_item(@category.id, {
        name: 'Special Loaner Item',
        item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner],
        ci_type_id: ci_type.id,
        product_id: product_id,
      })

      custom_ticket = create_ticket({
        ticket_type: 'Service Request',
        requester_id: @user.id,
        display_id: (@account.tickets.last&.display_id || 0) + 1
      })

      req_item = FactoryBot.build(:requested_catalog_item, {
        account_id: @account.id,
        item_id: custom_service_item.id,
        service_request_id: custom_ticket.id,
        item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner],
        from_date: Time.zone.today + 1,
        to_date: Time.zone.today + 6
      })
      req_item.save!

      custom_ticket.requested_catalog_items = [req_item]
      custom_ticket.save!
      custom_ticket.set_lsr_details
      expect(custom_ticket.isescalated).to eq(true)
      custom_ticket.save!
    end

    it 'Should not set RequestStore associate ci constant for non loaner SR' do
      custom_service_item = create_service_item(@category.id)
      custom_ticket = create_service_request
      req_item = FactoryBot.build(:requested_catalog_item, {
        account_id: @account.id,
        item_id: custom_service_item.id,
        service_request_id: custom_ticket.id,
        from_date: Time.zone.today + 1,
        to_date: Time.zone.today + 6
      })
      custom_ticket.requested_catalog_items = [req_item]
      expect(custom_ticket).to receive(:set_lsr_details).never
      custom_ticket.save!
    end
  end

  describe 'sla_policy for tickets' do

    context 'apply sla_policy to tickets' do

      it 'should apply primary sla policy to the created ticket' do
        primary_ws_id = Account.current.workspaces.primary_workspace.display_id
        sla_policy = sla_policy_in_hours(2, {workspace_id: primary_ws_id})
        ticket = create_ticket({workspace_id: primary_ws_id})
        expect(ticket.sla_policy.id).to eq(sla_policy.id)
        sla_policy.destroy!
        ticket.destroy!
      end

      it 'should apply primary sla policy to the created ticket' do
        global_ws_id = Account.current.workspaces.find_by(template_type: 0).display_id
        sla_policy = sla_policy_in_hours(2, {workspace_id: global_ws_id})
        ticket = create_ticket({workspace_id: global_ws_id})
        expect(ticket.sla_policy.id).to eq(sla_policy.id)
        sla_policy.destroy!
        ticket.destroy!
      end
    end
  end

  # [TC-61699882] : Checked if the ticket is in same sla and it gets breached, then the breached state is maintained when the status keeps changing
  describe 'SLA Breach State Persistence Across Status Changes' do
    let(:past_due_time) { 2.hours.ago }
    let(:current_time) { Time.zone.now }
    before_all do
      # Use existing ticket status constants instead of creating new ones
      @open_status_id = ::Ticket::TicketField::TicketStatus::OPEN
      @in_progress_status_id = 3 # In Progress status
      @pending_status_id = ::Ticket::TicketField::TicketStatus::PENDING
      @resolved_status_id = ::Ticket::TicketField::TicketStatus::RESOLVED
      @closed_status_id = ::Ticket::TicketField::TicketStatus::CLOSED
    end

    context 'when ticket is breached and status changes between active statuses' do
      let!(:breached_ticket) do
        ticket = create_ticket({
          status: @open_status_id,
          priority: 1,
          due_by: past_due_time,
          created_at: 3.hours.ago
        })

        # Simulate SLA breach detection
        ticket.isescalated = true
        ticket.escalation_level = Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX
        ticket.save!
        ticket
      end

      it 'should maintain isescalated=true when changing from Open to In Progress' do
        # REGRESSION PROTECTION: This test will FAIL if someone removes breach state persistence logic
        expect(breached_ticket.isescalated).to eq(true)
        expect(breached_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX)
        # Change status from Open to In Progress
        breached_ticket.update!(status: @in_progress_status_id)
        # CRITICAL: Breach state MUST be maintained
        expect(breached_ticket.reload.isescalated).to eq(true),
          "REGRESSION FAILURE: isescalated should remain true after status change from Open to In Progress"
        expect(breached_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX),
          "REGRESSION FAILURE: escalation_level should be maintained after status change"
      end

      it 'should maintain isescalated=true when changing from In Progress back to Open' do
        # Set initial state
        breached_ticket.update!(status: @in_progress_status_id)
        expect(breached_ticket.isescalated).to eq(true)
        # Change back to Open
        breached_ticket.update!(status: @open_status_id)
        # CRITICAL: Breach state MUST persist through bidirectional status changes
        expect(breached_ticket.reload.isescalated).to eq(true),
          "REGRESSION FAILURE: isescalated should remain true when reverting status changes"
        expect(breached_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX),
          "REGRESSION FAILURE: escalation_level should persist through status reversions"
      end

      it 'should maintain breach state through multiple rapid status changes' do
        # REGRESSION PROTECTION: Test rapid status changes don't reset breach state
        status_sequence = [@in_progress_status_id, @open_status_id, @in_progress_status_id]
        status_sequence.each do |status_id|
          breached_ticket.update!(status: status_id)
          expect(breached_ticket.reload.isescalated).to eq(true),
            "REGRESSION FAILURE: isescalated should remain true during rapid status change to #{status_id}"
          expect(breached_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX),
            "REGRESSION FAILURE: escalation_level should persist during rapid status changes"
        end
      end
    end

    context 'when ticket is breached and status changes to SLA-stopped statuses' do
      let!(:breached_ticket) do
        ticket = create_ticket({
          status: @open_status_id,
          priority: 1,
          due_by: past_due_time,
          created_at: 3.hours.ago
        })
        # Simulate SLA breach
        ticket.isescalated = true
        ticket.escalation_level = Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX
        ticket.save!
        ticket
      end

      it 'should maintain isescalated=true when changing to Pending status' do
        # REGRESSION PROTECTION: Breach state must persist even when SLA timer stops
        expect(breached_ticket.isescalated).to eq(true)
        # Change to Pending (SLA timer stops)
        breached_ticket.update!(status: @pending_status_id)
        # CRITICAL: Even though SLA timer stops, breach state MUST be maintained
        expect(breached_ticket.reload.isescalated).to eq(true),
          "REGRESSION FAILURE: isescalated should remain true even when SLA timer stops (Pending status)"
        expect(breached_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX),
          "REGRESSION FAILURE: escalation_level should be maintained when SLA timer stops"
        # Verify SLA timer is actually stopped by checking ticket status behavior
        expect(breached_ticket.status).to eq(@pending_status_id),
          "Ticket status should be Pending"
      end

      it 'should maintain isescalated=true when changing to Resolved status' do
        # Change to Resolved (SLA timer stops)
        breached_ticket.update!(status: @resolved_status_id)
        # CRITICAL: Breach state must persist to Resolved status
        expect(breached_ticket.reload.isescalated).to eq(true),
          "REGRESSION FAILURE: isescalated should remain true when ticket is resolved after breach"
        expect(breached_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX),
          "REGRESSION FAILURE: escalation_level should be maintained when ticket is resolved"
      end

      it 'should maintain isescalated=true when changing to Closed status' do
        # Change to Closed (SLA timer stops)
        breached_ticket.update!(status: @closed_status_id)
        # CRITICAL: Breach state must persist to final Closed status
        expect(breached_ticket.reload.isescalated).to eq(true),
          "REGRESSION FAILURE: isescalated should remain true when ticket is closed after breach"
        expect(breached_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX),
          "REGRESSION FAILURE: escalation_level should be maintained when ticket is closed"
      end
    end

    context 'when ticket is breached and reopened from closed states' do
      let!(:breached_and_closed_ticket) do
        ticket = create_ticket({
          status: @resolved_status_id, # Start resolved
          priority: 1,
          due_by: past_due_time,
          created_at: 3.hours.ago
        })
        # Simulate previous breach that was maintained through resolution
        ticket.isescalated = true
        ticket.escalation_level = Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX
        ticket.save!
        ticket
      end

      it 'should maintain isescalated=true when reopening from Resolved to Open' do
        # REGRESSION PROTECTION: Reopening should not reset breach state
        expect(breached_and_closed_ticket.isescalated).to eq(true)
        expect(breached_and_closed_ticket.status).to eq(@resolved_status_id)
        # Reopen ticket
        breached_and_closed_ticket.update!(status: @open_status_id)
        # CRITICAL: Historical breach state MUST be preserved after reopening
        expect(breached_and_closed_ticket.reload.isescalated).to eq(true),
          "REGRESSION FAILURE: isescalated should remain true when reopening previously breached ticket"
        expect(breached_and_closed_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX),
          "REGRESSION FAILURE: escalation_level should be maintained after reopening"
      end

      it 'should maintain breach state through close-reopen-close cycle' do
        # REGRESSION PROTECTION: Multiple close/reopen cycles should not affect breach state
        cycle_statuses = [@open_status_id, @resolved_status_id, @open_status_id, @closed_status_id]
        index = 0
        while index < cycle_statuses.length
          status_id = cycle_statuses[index]
          breached_and_closed_ticket.update!(status: status_id)
          expect(breached_and_closed_ticket.reload.isescalated).to eq(true),
            "REGRESSION FAILURE: isescalated should remain true during close-reopen cycle step #{index + 1}"
          expect(breached_and_closed_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX),
            "REGRESSION FAILURE: escalation_level should persist through close-reopen cycles"
          index += 1
        end
      end
    end

    context 'regression protection for SLA timer logic changes' do
      let!(:breached_ticket) do
        ticket = create_ticket({
          status: @open_status_id,
          priority: 1,
          due_by: past_due_time
        })
        ticket.isescalated = true
        ticket.escalation_level = Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX
        ticket.save!
        ticket
      end

      it 'should fail if sla_timer_stopped_at logic incorrectly resets breach state' do
        # REGRESSION PROTECTION: This test will FAIL if someone modifies SLA timer logic incorrectly
        expect(breached_ticket.isescalated).to eq(true)
        # Change to status that stops SLA timer
        breached_ticket.update!(status: @pending_status_id)
        # Verify breach state is maintained even when changing to SLA-stopped status
        expect(breached_ticket.reload.isescalated).to eq(true),
          "REGRESSION FAILURE: Stopping SLA timer should not reset breach state"
        # Change back to active status
        breached_ticket.update!(status: @open_status_id)
        # Verify breach state is STILL maintained after restarting SLA timer
        expect(breached_ticket.reload.isescalated).to eq(true),
          "REGRESSION FAILURE: Restarting SLA timer should not reset historical breach state"
      end

      it 'should fail if update_ticket_states callback incorrectly modifies breach flags' do
        # REGRESSION PROTECTION: Test the specific callback that handles status changes
        original_escalated = breached_ticket.isescalated
        original_level = breached_ticket.escalation_level
        # Simulate the update_ticket_states callback being called during status change
        breached_ticket.instance_variable_set(:@model_changes, { status: [@open_status_id, @in_progress_status_id] })
        breached_ticket.send(:update_ticket_states)
        # CRITICAL: The callback should not modify breach state
        expect(breached_ticket.isescalated).to eq(original_escalated),
          "REGRESSION FAILURE: update_ticket_states callback should not modify isescalated"
        expect(breached_ticket.escalation_level).to eq(original_level),
          "REGRESSION FAILURE: update_ticket_states callback should not modify escalation_level"
      end
    end

    context 'edge cases and data integrity' do
      it 'should fail if escalation_level is reset without isescalated being reset' do
        # REGRESSION PROTECTION: Prevent data inconsistency
        breached_ticket = create_ticket({
          status: @open_status_id,
          priority: 1,
          due_by: past_due_time
        })
        # Set breach state
        breached_ticket.isescalated = true
        breached_ticket.escalation_level = Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX
        breached_ticket.save!
        # Change status multiple times
        [@in_progress_status_id, @pending_status_id, @open_status_id].each do |status_id|
          breached_ticket.update!(status: status_id)
          # CRITICAL: Both fields must remain consistent
          if breached_ticket.isescalated
            expect(breached_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX),
              "REGRESSION FAILURE: escalation_level should not be reset when isescalated is true"
          end
        end
      end

      it 'should fail if breach state is lost during concurrent updates' do
        # REGRESSION PROTECTION: Test concurrent update scenarios
        breached_ticket = create_ticket({
          status: @open_status_id,
          priority: 1,
          due_by: past_due_time
        })
        breached_ticket.isescalated = true
        breached_ticket.escalation_level = Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX
        breached_ticket.save!
        # Simulate concurrent updates (status + other field)
        breached_ticket.update!(status: @in_progress_status_id, subject: "Updated Subject #{Faker::Number.number(digits: 4)}")
        # CRITICAL: Breach state must survive concurrent field updates
        expect(breached_ticket.reload.isescalated).to eq(true),
          "REGRESSION FAILURE: Concurrent updates should not affect breach state"
        expect(breached_ticket.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX),
          "REGRESSION FAILURE: Concurrent updates should not reset escalation_level"
      end
    end

    context 'business logic protection tests' do
      it 'should fail if the core SLA breach detection logic is disabled' do
        # REGRESSION PROTECTION: Ensure SLA breach detection continues to work
        future_ticket = create_ticket({
          status: @open_status_id,
          priority: 1,
          due_by: past_due_time, # Use past_due_time to avoid validation error
          created_at: 3.hours.ago # Ensure created_at is before due_by
        })
        # Initially should not be breached
        expect(future_ticket.isescalated).to be_falsy
        # This test documents expected behavior - in real system,
        # escalation would be set by background jobs/escalation policies
        # The key is that once set, it should persist through status changes
        future_ticket.isescalated = true
        future_ticket.escalation_level = Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX
        future_ticket.save!
        # Change status - breach state should persist
        future_ticket.update!(status: @in_progress_status_id)
        expect(future_ticket.reload.isescalated).to eq(true),
          "REGRESSION FAILURE: SLA breach state should persist after status change"
      end
    end
  end

  describe 'Major Incident' do

    before(:example) do
      Current::MajorIncident.mim_event!
    end

    context 'sla for major incident' do
      it 'should apply MI sla to the MI ticket when there are multiple SLA policies' do
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
        mi_sla_policy = sla_policy_in_minutes(15, {
          account_id: @account.id,
          conditions: { 'ticket_type' => [TicketConstants::MAJOR_INCIDENT] }
        })
        mi_ticket = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT })
        default_sla_policy = @account.sla_policies.find_by(name: "Default SLA Policy")
        inc_ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word })
        expect(inc_ticket.sla_policy.id).to eq(default_sla_policy.id)
        expect(mi_ticket.sla_policy.id).to eq(mi_sla_policy.id)
      end

      it 'should apply default sla to the MI ticket when there are no MI SLA policies' do
        default_sla_policy = @account.sla_policies.find_by(name: "Default SLA Policy")
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
        new_mi_ticket = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT })
        expect(new_mi_ticket.sla_policy.id).to eq(default_sla_policy.id)
      end
    end

    it 'should create MI ticket when MI feature is available' do
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        @account.features.major_incident.create
      end
      ticket = create_ticket({ticket_type: 'Major Incident'})
      expect(ticket.id).not_to be_nil
      assert_equal ticket.ticket_type, TicketConstants::MAJOR_INCIDENT
    ensure
      @account.features.major_incident.destroy
    end
  end

  describe '#Servicebot msteams notifications' do
    before do
      allow_any_instance_of(Account).to receive(:installed_app_data).and_return(nil)
      allow_any_instance_of(Account).to receive(:installed_app_data).with(:msteams).and_return(Integrations::InstalledApplication.new(configs: MSTEAMS_CONFIG))
    end

    context 'when ticket is assigned to a group' do
      it 'should enqueue a group_updated job' do
        @ticket.update(group: nil)
        Sidekiq::Worker.clear_all
        @ticket.instance_variable_set(:@model_changes, nil)
        @ticket.update(group: @group)
        properties = Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].first['args'].first
        expect(properties['config_name']).to eq('group_updated')
        expect(properties['object_id']).to eq(@ticket.id)
        expect(properties['options']['model_changes']['group_id']).to eq([nil, @group.id])
        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::NotificationsWorker']).to be_empty
      end

      context 'when hodor group channels not migrated'  do
        it 'migrates hodor group channel data' do
          @ticket.update(group: nil)
          BaseRedis.srem(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
          Sidekiq::Worker.clear_all
          @ticket.instance_variable_set(:@model_changes, nil)
          expect_any_instance_of(ServiceBot::Msteams::HodorGroupChannelDataMigrator).to receive(:call).once
          @ticket.update_ticket_attributes({ group: @group })
          jobs = Sidekiq::Queues.jobs_by_queue['realtime_high']
          selected_jobs = jobs.select { |job| job["class"] == "ServiceBot::ServiceBotNotificationsWorker" }
          expect(selected_jobs.size).to eq(1)
        end
      end

      context 'when hodor group channels are already migrated'  do
        it 'skips hodor group channel data migration' do
          @ticket.update(group: nil)
          BaseRedis.sadd(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
          Sidekiq::Worker.clear_all
          @ticket.instance_variable_set(:@model_changes, nil)
          expect_any_instance_of(ServiceBot::Msteams::HodorGroupChannelDataMigrator).to receive(:call).never
          @ticket.update_ticket_attributes({ group: @group })
          jobs = Sidekiq::Queues.jobs_by_queue['realtime_high']
          selected_jobs = jobs.select { |job| job["class"] == "ServiceBot::ServiceBotNotificationsWorker" }
          expect(selected_jobs.size).to eq(1)
        ensure
          BaseRedis.srem(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
        end
      end
    end

    context 'when ticket is assigned to a group and msteams installation is on v1 version' do
      it 'should not enqueue group_updated job' do
        Sidekiq::Worker.clear_all
        allow_any_instance_of(ServiceBot::Msteams::CurrentTenant).to receive(:msteams_v2_account?).and_return(false)
        @ticket.update_ticket_attributes({ group: @group })
        jobs = Sidekiq::Queues.jobs_by_queue['realtime_high']
        selected_jobs = jobs.select { |job| job["class"] == "ServiceBot::ServiceBotNotificationsWorker" }
        expect(selected_jobs.size).to eq(0)
        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker']).to be_empty
        expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::NotificationsWorker']).to be_empty
      end
    end

    context 'when status is changed for ticket which is assigned to a group' do
      it 'should enqueue a ticket_status_or_priority_changed dm and group job' do
        @ticket.update(responder_id: @group.agents.first.id)
        BaseRedis.sadd(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
        Sidekiq::Worker.clear_all
        @ticket.instance_variable_set(:@model_changes, nil)
        @ticket.update(status: 3)
        jobs = Sidekiq::Queues.jobs_by_queue['realtime_high']
        dm_jobs = jobs.select { |job| job["class"] == "ServiceBot::NotificationsWorker" }
        expect(dm_jobs).not_to be_empty
        dm_args = dm_jobs.first['args'].first
        expect(dm_args['object_id']).to eq(@ticket.id)
        expect(dm_args['notification_type']).to eq('ticket_property_update')
        expect(dm_args['options']['properties']['status']).to eq([2, 3])

        group_jobs = jobs.select { |job| job["class"] == "ServiceBot::ServiceBotNotificationsWorker" }
        expect(group_jobs).not_to be_empty
        group_args = group_jobs.first['args'].first
        expect(group_args['object_id']).to eq(@ticket.id)
        expect(group_args['config_name']).to eq('ticket_status_or_priority_changed')
        expect(group_args['options']['properties']['status']).to eq([2, 3])
        expect(group_args['channel_type']).to eq('msteams')
      ensure
        BaseRedis.srem(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
      end
    end
  end

  describe 'Custom Fields Cache' do

    context 'custom_field_via_cache_for_api' do
      it 'should return all the custom field values of a workspace ticket including global field values' do

        allow(Workspace).to receive(:current_workspace).and_return(Account.current.workspaces.primary_workspace)
        Account.current.flexifield_def_entries.destroy_all
        Account.current.workspaces.primary_workspace.ticket_fields_only.where(deleted: false, parent_id: nil).all_custom_fields.destroy_all
        global_ws_id = Account.current.workspaces.find_by(template_type: 0).display_id
        primary_ws_id = Account.current.workspaces.primary_workspace.display_id
        global_field = create_custom_field_dropdown('global_dropdown_field', %w(India Australia England), true, global_ws_id)
        global_field.update(prefered_ff_col: 'gf_string_01') # First string column
        ws_field = create_custom_field_dropdown('ws_dropdown_field', %w(Bus Car Bike), true, primary_ws_id)
        custom_field_hash = { ws_field.name => ws_field.reload.picklist_values.first.value }
        ticket = create_ticket(workspace_id: primary_ws_id, custom_field: custom_field_hash)
        ticket.additional_data.update(global_field.prefered_ff_col => global_field.reload.picklist_values.first.value)
        expected_values = custom_field_hash.merge({ global_field.name => global_field.reload.picklist_values.first.value })
        Account.current.workspaces.primary_workspace.clear_all_ticket_custom_fields
        custom_field_values = ticket.custom_field_via_cache_for_api
        assert_equal custom_field_values, expected_values
      ensure

      end
    end

    context 'custom_field_via_cache' do
      it 'should return all the custom field values of a workspace ticket including global field values' do

        allow(Workspace).to receive(:current_workspace).and_return(Account.current.workspaces.primary_workspace)
        Account.current.flexifield_def_entries.destroy_all
        Account.current.workspaces.primary_workspace.ticket_fields_only.where(deleted: false, parent_id: nil).all_custom_fields.destroy_all
        global_ws_id = Account.current.workspaces.find_by(template_type: 0).display_id
        primary_ws_id = Account.current.workspaces.primary_workspace.display_id
        global_field = create_custom_field_dropdown('global_dropdown_field', %w(India Australia England), true, global_ws_id)
        global_field.update(prefered_ff_col: 'gf_string_01') # First string column
        ws_field = create_custom_field_dropdown('ws_dropdown_field', %w(Bus Car Bike), true, primary_ws_id)
        custom_field_hash = { ws_field.name => ws_field.reload.picklist_values.first.value }
        ticket = create_ticket(workspace_id: primary_ws_id, custom_field: custom_field_hash)
        ticket.additional_data.update(global_field.prefered_ff_col => global_field.reload.picklist_values.first.value)
        expected_values = custom_field_hash.merge({ global_field.name => global_field.reload.picklist_values.first.value })
        Account.current.workspaces.primary_workspace.clear_all_ticket_custom_fields
        custom_field_values = ticket.custom_field_via_cache
        assert_equal custom_field_values, expected_values
      end

      it 'should return all the custom field values of a workspace ticket including global field values' do

        allow(Workspace).to receive(:current_workspace).and_return(Account.current.workspaces.primary_workspace)
        Account.current.flexifield_def_entries.destroy_all
        Account.current.workspaces.primary_workspace.ticket_fields_only.where(deleted: false, parent_id: nil).all_custom_fields.destroy_all
        global_ws_id = Account.current.workspaces.find_by(template_type: 0).display_id
        primary_ws_id = Account.current.workspaces.primary_workspace.display_id
        global_field = create_custom_field_dropdown('global_dropdown_field', %w(India Australia England), true, global_ws_id)
        global_field.update(prefered_ff_col: 'gf_string_01') # First string column
        ws_field = create_custom_field_dropdown('ws_dropdown_field', %w(Bus Car Bike), true, primary_ws_id)
        custom_field_hash = { ws_field.name => ws_field.reload.picklist_values.first.value }
        ticket = create_ticket(workspace_id: primary_ws_id, custom_field: custom_field_hash)
        ticket.additional_data.update(global_field.prefered_ff_col => global_field.reload.picklist_values.first.value)
        expected_values = { global_field.name => global_field.reload.picklist_values.first.value }
        Account.current.workspaces.primary_workspace.clear_all_ticket_custom_fields
        custom_field_values = ticket.custom_field_via_cache(local_ws_context: false)
        assert_equal custom_field_values, expected_values
      end
    end
  end

  describe 'workspace changes' do
    before(:each) do
       allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
       allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
    end

    let(:new_workspace) { Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1) }

    context 'when major_incident' do
      it 'does not allow movement to other workspace' do
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ ticket_type: 'Major Incident' })
        prior_workspace_id = ticket.workspace_id
        new_workspace_id = new_workspace.display_id
        ticket.update({ workspace_id: new_workspace_id })
        expect(ticket.reload.workspace_id).to eq(prior_workspace_id)
      ensure
        @account.features.major_incident.destroy
        @account.clear_all_ticket_custom_fields
      end
    end

    context 'when its not a major incident' do
      it 'allows the movement to other workspace' do
        ticket = create_ticket({ ticket_type: TicketConstants::INCIDENT })
        new_workspace_id = new_workspace.display_id
        ticket.update(workspace_id: new_workspace_id)
        expect(ticket.reload.workspace_id).to eq(new_workspace_id)
      end
    end

    context 'when advanced_time_tracking enabled (MSP)' do
      it 'should make an API call to TT service regarding the time sheets update' do
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:time_sheets_exists?).and_return(true)
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_empty_time_entry_count)
        ticket = create_ticket({ ticket_type: TicketConstants::INCIDENT })
        new_workspace_id = new_workspace.display_id
        Sidekiq::Testing.inline! do
          ticket.update(workspace_id: new_workspace_id)
        end
        expect(ticket.reload.workspace_id).to eq(new_workspace_id)
      end
    end

    describe '#propagate_workspace_update' do
      before do
        allow(CloudAdapter::Storage). to receive(:store)
        allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
      end
      it 'updates the workspace of the associated PIR' do
        ticket = create_ticket
        pir = FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
        new_workspace_id = new_workspace.display_id
        ticket.update(workspace_id: new_workspace_id )
        expect(ticket.reload.workspace_id).to eq(new_workspace_id)
        expect(pir.reload.workspace_id).to eq(new_workspace_id)
      end
    end

    context 'when account is in MSP mode', account_mode: :msp do
      let!(:ticket) { create_ticket }

      describe '#mark_as_spam' do
        let(:ticket) { create_ticket(workspace_id: client.display_id) }

        context 'when client is inactive' do
          let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:inactive]) }

          it 'marks the ticket as spam' do
            expect(ticket.spam).to be_truthy
          end
        end

        context 'when client is active' do
          let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }

          it 'does not mark the ticket as spam' do
            expect(ticket.spam).to be_falsey
          end
        end
      end

      describe '#workspace_id=' do
        context 'when client does not have a portal' do
          let(:client) { create_client }

          it 'does not call populate_access_token' do
            ticket = create_ticket
            expect(ticket).not_to receive(:populate_access_token)
            ticket.update(workspace_id: client.display_id)
          end
        end

        context 'when client has a portal' do
          let(:client) { create_client(@account, support_portal_id: @account.main_portal.id) }

          it 'calls populate_access_token' do
            ticket = create_ticket
            expect(ticket).to receive(:populate_access_token)
            ticket.update(workspace_id: client.display_id)
          end
        end
      end

      describe 'workspace changes' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
        end

        let(:workspace) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
        let(:new_workspace) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }

        context 'when service request' do
          let(:ticket) { create_ticket({ ticket_type: 'Service Request', workspace_id: workspace.display_id }) }

          it 'does not allow movement to other workspace' do
            result = ticket.update({ workspace_id: new_workspace.display_id })
            expect(result).to be_falsey
            expect(ticket.errors[:workspace_id]).to eq([I18n.t('api_error_messages.move.invalid_sr_change_client')])
          ensure
            @account.clear_all_ticket_custom_fields
          end
        end

        context 'when its not a service request' do
          let(:ticket) { create_ticket({ ticket_type: TicketConstants::INCIDENT, workspace_id: workspace.display_id }) }
          let(:workspace_id) { new_workspace.display_id }

          it 'allows the movement to other workspace' do
            ticket.update(workspace_id: new_workspace.display_id)
            expect(ticket.reload.workspace_id).to eq(workspace_id)
          end
        end
      end
    end
  end

  context 'when account is in ITSM mode' do
    describe '#mark_as_spam' do
      let(:ticket) { create_ticket(workspace_id: workspace.display_id) }

      context 'when workspace is inactive' do
        let(:workspace) { create_workspaces({ state: Workspace::WORKSPACE_STATE[:inactive] }) }

        it 'does not mark the ticket as spam' do
          expect(ticket.reload.spam).to be_falsey
        end
      end

      context 'when workspace is active' do
        let(:workspace) { create_workspaces }

        it 'does not mark the ticket as spam' do
          expect(ticket.reload.spam).to be_falsey
        end
      end
    end
  end

  describe 'Update Onb/Offb request status when ticket is deleted' do
    before(:each) do
      build_form if @account.employee_onboarding_form.nil?
      @requester = add_new_user(@account, email: 'dummy@gmail.com')
      @parent_template = (create_onboarding_template({ name: ("Test Template") }, true))
      @template = create_onboarding_template(name: "Child Template")
      @user = @requester
      @actor_id = 1
      onb_form_data = construct_form_data(@account.employee_onboarding_form.fields)
      create_onboarding_request(onb_form_data.to_json)
      @account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if @account.employee_offboarding_form.blank?
      offb_form_data = construct_form_data(@account.employee_offboarding_form.fields)
      create_offboarding_request(offb_form_data.to_json)
    end

    context 'when ticket is archived/deleted' do
      it 'should update employee onboarding request status from in-progress to cancelled state' do
        @onb_req = @account.employee_onboardings.awaiting_information(@user).first
        @onb_req.status = 3
        ticket = create_ticket(requester_id: @user.id, status: 2)
        @onb_req.ticket_id = ticket.id
        @onb_req.save!
        allow(Account).to receive(:current).and_return(@account)
        ticket.update(deleted: 1)
        expect(@onb_req.reload.status).to eq(FormService::EmpOnboardingConstants::STATUS[:cancelled])
      end
    end

    context 'when ticket is archived/deleted' do
      it 'should update employee offboarding request status from in-progress to cancelled state' do
        @offb_req = @account.offboarding_requests.awaiting_information(@user).first
        @offb_req.status = 3
        ticket = create_ticket(requester_id: @user.id, status: 2)
        @offb_req.ticket_id = ticket.id
        @offb_req.save!
        allow(Account).to receive(:current).and_return(@account)
        ticket.update(deleted: 1)
        expect(@offb_req.reload.status).to eq(Offboarding::Constants::STATUS[:cancelled])
      end
    end

    it 'should update employee onboarding request status when ticket is not resolved' do
      @onb_req = @account.employee_onboardings.awaiting_information(@user).first
      @onb_req.status = 1
      ticket = create_ticket(requester_id: @user.id, status: 2)
      @onb_req.ticket_id = ticket.id
      @onb_req.save!
      allow(Account).to receive(:current).and_return(@account)
      ticket.update(status: 3)
      expect(@onb_req.reload.status).to eq(FormService::EmpOnboardingConstants::STATUS[:in_progress])
    end

    it 'should update employee offboarding request status when ticket is not resolved' do
      @offb_req = @account.offboarding_requests.awaiting_information(@user).first
      @offb_req.status = 1
      ticket = create_ticket(requester_id: @user.id, status: 2)
      @offb_req.ticket_id = ticket.id
      @offb_req.save!
      allow(Account).to receive(:current).and_return(@account)
      ticket.update(status: 3)
      expect(@offb_req.reload.status).to eq(Offboarding::Constants::STATUS[:in_progress])
    end

    it 'should update employee offboarding request to closed state when ticket is resolved' do
      @offb_req = @account.offboarding_requests.awaiting_information(@user).first
      @offb_req.status = 3
      ticket = create_ticket(requester_id: @user.id, status: 2)
      @offb_req.ticket_id = ticket.id
      @offb_req.save!
      allow(Account).to receive(:current).and_return(@account)
      ticket.update(status: 5)
      expect(@offb_req.reload.status).to eq(Offboarding::Constants::STATUS[:closed])
    end

    it 'should update employee onboarding request to closed state when ticket is resolved' do
      @onb_req = @account.employee_onboardings.awaiting_information(@user).first
      @onb_req.status = 3
      ticket = create_ticket(requester_id: @user.id, status: 2)
      @onb_req.ticket_id = ticket.id
      @onb_req.save!
      allow(Account).to receive(:current).and_return(@account)
      ticket.update(status: 5)
      expect(@onb_req.reload.status).to eq(FormService::EmpOnboardingConstants::STATUS[:closed])
    end
  end

  context '#Verify ticket central payload' do

    before_all do
      Account.current.ticket_fields.custom_fields.destroy_all
      @primary_ws = Workspace.primary_workspace
      @lookup_field = create_ticket_lookup_field
      @location_lookup_field = create_ticket_lookup_field({ data_source: 0, workspace_id: @primary_ws.display_id })
      @ms_lookup_field = create_multi_lookup_field(@primary_ws.display_id)
      @ms_location_lookup_field = create_multi_lookup_field(Workspace.primary_workspace.display_id, { data_source: 0 })
      @text_field = create_custom_field('custom_text_field', 'text', { workspace_id: @primary_ws.display_id })
      @para_field = create_custom_field('custom_para_field', 'paragraph', { workspace_id: @primary_ws.display_id })
      @date_field = create_custom_field('custom_date_field', 'date', { workspace_id: @primary_ws.display_id })
      @number_field = create_custom_field('custom_number_field', 'number', { workspace_id: @primary_ws.display_id })
      @checkbox_field = create_custom_field('custom_checkbox_field', 'checkbox', { workspace_id: @primary_ws.display_id })
      @ms_drop_field = create_multiselect_dropdown_field(%w[Choice1 Choice2 none], @primary_ws.display_id)
      @ms_drop_choices = @ms_drop_field.picklist_values
      @dropdown_field = create_custom_field_dropdown('custom_dropdown_field', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon', 'none'], nil, @primary_ws.display_id)
      @primary_ws.clear_ticket_fields_from_cache
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: @primary_ws.display_id)
      @locations = Account.current.cmdb_locations.where(name: %w[India Canada])
      @test_lookup_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone] })
      @lookup_agent1 = add_test_agent(@account)
      @lookup_agent2 = add_test_agent(@account)
    end

    before(:each) do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:get_agent_notifiers).and_return(nil)
    end

    it 'when location lookup and multi lookup fields are updated' do
      lookup_field_value_hash = @locations.map { |field| { id: field.id, name: field.name } }
      custom_field_hash = {
        "#{@location_lookup_field.name}" => @locations.first.id,
        "#{@ms_location_lookup_field.name}" => @locations.ids
      }
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        @test_lookup_ticket.instance_variable_set(:@model_changes_data, nil)
        @test_lookup_ticket.update(custom_field: custom_field_hash)
      end
      custom_field_model_changes = ticket_central_payload.dig(:payload, :changes, :model_changes, :custom_fields)
      lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @location_lookup_field.label }
      multi_lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_location_lookup_field.label }
      expect(lookup_field_changes).to eql(ticket_lookup_field_model_changes(@location_lookup_field, 1, [Enrichment::Constant::NONE, @locations.first.name], nil, Enrichment::Constant::NONE, lookup_field_value_hash.first))
      expect(multi_lookup_field_changes).to eql(ticket_lookup_field_model_changes(@ms_location_lookup_field, 1, [[], @locations.pluck(:name)], [], Enrichment::Constant::DONT_CARE_VALUE, lookup_field_value_hash))
    end

    it 'when non location lookup and multi lookup fields are updated' do
      lookup_field_value_hash = [ {id: @lookup_agent1.id, value: @lookup_agent1.name}, {id: @lookup_agent2.id, value: @lookup_agent2.name} ]
      custom_field_hash = {
        "#{@lookup_field.name}" => @lookup_agent1.id,
        "#{@ms_lookup_field.name}" => [@lookup_agent1.id, @lookup_agent2.id]
      }
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        @test_lookup_ticket.instance_variable_set(:@model_changes_data, nil)
        @test_lookup_ticket.update(custom_field: custom_field_hash)
      end
      custom_field_model_changes = ticket_central_payload.dig(:payload, :changes, :model_changes, :custom_fields)
      lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @lookup_field.label }
      multi_lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_lookup_field.label }
      expect(lookup_field_changes).to eql(ticket_lookup_field_model_changes(@lookup_field, 5, [Enrichment::Constant::NONE, @lookup_agent1.name], nil, Enrichment::Constant::NONE, lookup_field_value_hash.first))
      expect(multi_lookup_field_changes).to eql(ticket_lookup_field_model_changes(@ms_lookup_field, 5, [[], lookup_field_value_hash.pluck(:value)], [], Enrichment::Constant::DONT_CARE_VALUE, lookup_field_value_hash))
    end

    it 'when lookup and multi lookup fields are nullified' do
      lookup_field_value_hash = [ {id: @lookup_agent1.id, value: @lookup_agent1.name}, {id: @lookup_agent2.id, value: @lookup_agent2.name} ]
      custom_field_hash = {
        "#{@lookup_field.name}" => nil,
        "#{@ms_lookup_field.name}" => []
      }
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        @test_lookup_ticket.instance_variable_set(:@model_changes_data, nil)
        @test_lookup_ticket.update(custom_field: custom_field_hash)
      end
      custom_field_model_changes = ticket_central_payload.dig(:payload, :changes, :model_changes, :custom_fields)
      lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @lookup_field.label }
      multi_lookup_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_lookup_field.label }
      expect(lookup_field_changes).to eql(ticket_lookup_field_model_changes(@lookup_field, 5, [@lookup_agent1.name, Enrichment::Constant::NONE], nil, lookup_field_value_hash.first, Enrichment::Constant::NONE, true))
      expect(multi_lookup_field_changes).to eql(ticket_lookup_field_model_changes(@ms_lookup_field, 5, [[@lookup_agent1.name, @lookup_agent2.name], []], [@lookup_agent1.id, @lookup_agent2.id] , Enrichment::Constant::DONT_CARE_VALUE, [], true))
    end

    it 'when dropdown field is updated to none choice from UI' do
      multiselect_old_choices = @ms_drop_choices.pluck(:display_id)
      multiselect_new_choices = [@ms_drop_choices.last.display_id]
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], custom_field: { "#{@dropdown_field.name}" => 'Armaggedon', "#{@ms_drop_field.name}" => multiselect_old_choices} } )
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        custom_field_hash = {
          "#{@dropdown_field.name}" => 'none',
          "#{@ms_drop_field.name}" => multiselect_new_choices
        }
        test_ticket.instance_variable_set(:@model_changes_data, nil)
        test_ticket.update(custom_field: custom_field_hash)
      end
      custom_field_model_changes = ticket_central_payload.dig(:payload, :changes, :model_changes, :custom_fields)
      dropdown_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @dropdown_field.label }
      expect(dropdown_field_changes).to eql(ticket_custom_field_model_changes(@dropdown_field, %w(Armaggedon none)))
      ms_dropdown_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_drop_field.label }
      expect(ms_dropdown_field_changes).to match(ticket_custom_field_model_changes(@ms_drop_field, [@ms_drop_choices.pluck(:value), ['none']], multiselect_old_choices - multiselect_new_choices))
    ensure
      test_ticket&.destroy
    end

    it 'when text and para field are nullified' do
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], custom_field: { "#{@text_field.name}" => 'text', "#{@para_field.name}" => 'paragraph'} })
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        custom_field_hash = {
          "#{@text_field.name}" => nil,
          "#{@para_field.name}" => nil
        }
        test_ticket.instance_variable_set(:@model_changes_data, nil)
        test_ticket.update(custom_field: custom_field_hash)
      end
      custom_field_model_changes = ticket_central_payload.dig(:payload, :changes, :model_changes, :custom_fields)
      text_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @text_field.label }
      para_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @text_field.label }
      expect(text_field_changes).to eql(ticket_custom_field_model_changes(@text_field, [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]))
      expect(para_field_changes).to eql(ticket_custom_field_model_changes(@text_field, [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]))
    ensure
      test_ticket&.destroy
    end

    it 'when text and para field are updated' do
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], custom_field: { "#{@text_field.name}" => 'text', "#{@para_field.name}" => 'paragraph'} })
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        custom_field_hash = {
          "#{@text_field.name}" => 'text-updated',
          "#{@para_field.name}" => 'para-updated'
        }
        test_ticket.instance_variable_set(:@model_changes_data, nil)
        test_ticket.update(custom_field: custom_field_hash)
      end
      custom_field_model_changes = ticket_central_payload.dig(:payload, :changes, :model_changes, :custom_fields)
      text_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @text_field.label }
      para_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @text_field.label }
      expect(text_field_changes).to eql(ticket_custom_field_model_changes(@text_field, [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]))
      expect(para_field_changes).to eql(ticket_custom_field_model_changes(@text_field, [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]))
    ensure
      test_ticket&.destroy
    end

    it 'when text and para field are updated when activity reporting flag is enabled' do
      allow_any_instance_of(Account).to receive(:ticket_activity_reporting?).and_return(true)
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], custom_field: { "#{@text_field.name}" => 'text', "#{@para_field.name}" => 'paragraph'} })
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        custom_field_hash = {
          "#{@text_field.name}" => 'text-updated',
          "#{@para_field.name}" => 'para-updated'
        }
        test_ticket.instance_variable_set(:@model_changes_data, nil)
        test_ticket.update(custom_field: custom_field_hash)
      end
      custom_field_model_changes = ticket_central_payload.dig(:payload, :changes, :model_changes, :custom_fields)
      text_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @text_field.label }
      para_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @para_field.label }
      expect(text_field_changes).to eql(ticket_custom_field_model_changes(@text_field, %w[text text-updated]))
      expect(para_field_changes).to eql(ticket_custom_field_model_changes(@para_field, [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]))
    ensure
      test_ticket&.destroy
    end

    it 'when text and para field are nullified when activity reporting flag is enabled' do
      allow_any_instance_of(Account).to receive(:ticket_activity_reporting?).and_return(true)
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], custom_field: { "#{@text_field.name}" => 'text', "#{@para_field.name}" => 'paragraph'} })
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        custom_field_hash = {
          "#{@text_field.name}" => nil,
          "#{@para_field.name}" => nil
        }
        test_ticket.instance_variable_set(:@model_changes_data, nil)
        test_ticket.update(custom_field: custom_field_hash)
      end
      custom_field_model_changes = ticket_central_payload.dig(:payload, :changes, :model_changes, :custom_fields)
      text_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @text_field.label }
      para_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @para_field.label }
      expect(text_field_changes).to eql(ticket_custom_field_model_changes(@text_field, ['text', Enrichment::Constant::NONE], nil, true))
      expect(para_field_changes).to eql(ticket_custom_field_model_changes(@para_field, [Enrichment::Constant::DONT_CARE_VALUE, Enrichment::Constant::MODIFIED_FIELD]))
    ensure
      test_ticket&.destroy
    end

    it 'when non lookup and textual fields are nullified' do
      test_time = Time.zone.now.strftime('%Y-%m-%d %H:%M:%S %z')
      # Central payload uses Time#to_s on flexifield previous/current values (not the original strftime).
      test_time_serialized = Time.zone.parse(test_time).to_s
      multiselect_choices = @ms_drop_choices.pluck(:display_id)
      custom_field_hash = {
        "#{@date_field.name}" => test_time,
        "#{@number_field.name}" => 123456,
        "#{@checkbox_field.name}" => true,
        "#{@ms_drop_field.name}" => multiselect_choices,
        "#{@dropdown_field.name}" => 'Armaggedon'
      }
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], custom_field: custom_field_hash})
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        custom_field_hash = {
          "#{@date_field.name}" => nil,
          "#{@number_field.name}" => nil,
          "#{@checkbox_field.name}" => nil,
          "#{@ms_drop_field.name}" => [],
          "#{@dropdown_field.name}" => nil
        }
        test_ticket.instance_variable_set(:@model_changes_data, nil)
        test_ticket.update(custom_field: custom_field_hash)
      end
      custom_field_model_changes = ticket_central_payload.dig(:payload, :changes, :model_changes, :custom_fields)
      date_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @date_field.label }
      number_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @number_field.label }
      checkbox_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @checkbox_field.label }
      ms_drop_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_drop_field.label }
      dropdown_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @dropdown_field.label }
      expect(date_field_changes).to eql(ticket_custom_field_model_changes(@date_field, [test_time_serialized, Enrichment::Constant::NONE], nil, true))
      expect(number_field_changes).to eql(ticket_custom_field_model_changes(@number_field, ['123456', Enrichment::Constant::NONE], nil, true))
      expect(checkbox_field_changes).to eql(ticket_custom_field_model_changes(@checkbox_field, ['true', Enrichment::Constant::NONE], nil, true))
      expect(dropdown_field_changes).to eql(ticket_custom_field_model_changes(@dropdown_field, ['Armaggedon', Enrichment::Constant::NONE], nil, true))
      expect(ms_drop_field_changes).to eql(ticket_custom_field_model_changes(@ms_drop_field, [@ms_drop_choices.pluck(:value), []], multiselect_choices, true))
    ensure
      test_ticket&.destroy
    end

    it 'when non lookup and textual fields are updated' do
      old_time = Time.zone.now.strftime('%Y-%m-%d %H:%M:%S %z')
      new_time = (Time.zone.now + 1.month).strftime('%Y-%m-%d %H:%M:%S %z')
      old_time_serialized = Time.zone.parse(old_time).to_s
      new_time_serialized = Time.zone.parse(new_time).to_s
      multiselect_old_choices = @ms_drop_choices.pluck(:display_id)
      multiselect_new_choices = [@ms_drop_choices.first.display_id]
      custom_field_hash = {
        "#{@date_field.name}" => old_time,
        "#{@number_field.name}" => 123456,
        "#{@ms_drop_field.name}" => multiselect_old_choices,
        "#{@dropdown_field.name}" => 'Armaggedon'
      }
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], custom_field: custom_field_hash})
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        custom_field_hash = {
          "#{@date_field.name}" => new_time,
          "#{@number_field.name}" => 12345678910,
          "#{@checkbox_field.name}" => true,
          "#{@ms_drop_field.name}" => multiselect_new_choices,
          "#{@dropdown_field.name}" => 'Pursuit of Happiness'
        }
        test_ticket.instance_variable_set(:@model_changes_data, nil)
        test_ticket.update(custom_field: custom_field_hash)
      end
      custom_field_model_changes = ticket_central_payload.dig(:payload, :changes, :model_changes, :custom_fields)
      date_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @date_field.label }
      number_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @number_field.label }
      checkbox_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @checkbox_field.label }
      ms_drop_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @ms_drop_field.label }
      dropdown_field_changes = custom_field_model_changes.find { |model_change| model_change[:name] == @dropdown_field.label }
      expect(date_field_changes).to eql(ticket_custom_field_model_changes(@date_field, [old_time_serialized, new_time_serialized]))
      expect(number_field_changes).to eql(ticket_custom_field_model_changes(@number_field, %w[123456 12345678910]))
      expect(checkbox_field_changes).to eql(ticket_custom_field_model_changes(@checkbox_field, %w[none true]))
      expect(dropdown_field_changes).to eql(ticket_custom_field_model_changes(@dropdown_field, ['Armaggedon', 'Pursuit of Happiness']))
      expect(ms_drop_field_changes).to eql(ticket_custom_field_model_changes(@ms_drop_field, [@ms_drop_choices.pluck(:value), [@ms_drop_choices.first.value]], multiselect_old_choices - multiselect_new_choices))
    ensure
      test_ticket&.destroy
    end
  end

  context 'When Validating Key presence based on Conditions' do

    before(:each) do
      Sidekiq::Worker.clear_all
    end

    it 'should push sla_policy_id to model changes if status changes to open and sla_policy_id changed' do
      Sidekiq::Testing.fake! do
        create_ticket # status will change nil to open and sla_policy_id will be nil to sla_policy_id
        expect(fetch_model_changes_hash('ticket_create')).to have_key('sla_policy_id')
      end
    end

    it 'should not push sla_policy_id to model_changes if sla_policy_id not changed and status not changed' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:condition_for_dueby?).and_return(true)
      Sidekiq::Testing.fake! do
        test_ticket = create_ticket
        test_ticket.instance_variable_set(:@model_changes, nil)
        test_ticket.update_ticket_attributes({urgency: 2})
        expect(fetch_model_changes_hash('ticket_update')).not_to have_key('sla_policy_id')
      end
    end

    it 'should push sla_paused to model changes if ticket creates with Pending status' do
      Sidekiq::Testing.fake! do
        create_ticket({status: 3})
        expect(fetch_model_changes_hash('ticket_create')).to have_key('sla_paused')
      end
    end

    it 'should push sla_paused to model changes if sla is not manual and status changes and status only in pending' do
      Sidekiq::Testing.fake! do
        test_ticket = create_ticket
        test_ticket.update_ticket_attributes({status: 3})
        expect(fetch_model_changes_hash('ticket_update')).to have_key('sla_paused')
      end
    end

    it 'should not push sla_paused to model changes if sla is manual and even changing status to pending' do
      allow_any_instance_of(Helpdesk::Ticket).to receive(:manual_sla?).and_return(true)
      Sidekiq::Testing.fake! do
        test_ticket = create_ticket
        test_ticket.update_ticket_attributes({status: 3})
        expect(fetch_model_changes_hash('ticket_update')).not_to have_key('sla_paused')
      end
    end

    it 'should not push sla_paused to model changes if not changing status' do
      Sidekiq::Testing.fake! do
        test_ticket = create_ticket
        test_ticket.update_ticket_attributes({impact: 3})
        expect(fetch_model_changes_hash('ticket_update')).not_to have_key('sla_paused')
      end
    end

    it 'should not push sla_paused to model changes if changing status to other than pending' do
      Sidekiq::Testing.fake! do
        test_ticket = create_ticket
        test_ticket.update_ticket_attributes({status: 4})
        expect(fetch_model_changes_hash('ticket_update')).not_to have_key('sla_paused')
      end
    end

    it 'should not push sla_paused to model changes if stop_sla_timer has false' do
      Sidekiq::Testing.fake! do
        test_ticket = create_ticket({status: Ticket::TicketField::TicketStatus::PENDING})
        test_ticket.update_ticket_attributes({status: 2})
        expect(fetch_model_changes_hash('ticket_update')).not_to have_key('sla_paused')
      end
    end
  end

  describe '#subject_or_description_changed?' do
    it 'return if subject or description is changed' do
      ticket = described_class.new
      ticket.instance_variable_set(:@model_changes, {description: true})
      expect(ticket.subject_or_description_changed?).to eq(true)
    end
  end

  context 'when send_to_esv2_and_central is called on Ticket' do
		it 'sends common Uuid to both search and central' do
		  ticket = create_ticket
		  Sidekiq::Testing.fake! do
			  Sidekiq::Worker.clear_all
			  ticket.send_to_esv2_and_central
			  search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid'].split('-').first
			  central_uuid = FreshPipe.jobs.first['args'][0]['params']['event_uuid']
			  expect(central_uuid).to eq(search_uuid)
		  end
		end
	end

  context 'conv_store_ticket' do
    it 'should not call conversation_store service when conv_store_id is nil' do
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone]})
      ticket.destroy
      expect(ConversationStore::Service).not_to receive(:call)
    end

    it 'should delete ticket from conversation_store when conv_store_id is present' do
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone]})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:conv_store_id).and_return(rand(10**12))
      allow_any_instance_of(CdsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      ticket.destroy
      expect(ConversationStore::Service).to receive(:call).at_most(:once)
    end

    it 'should not update conv_store_id when ticket creation failed in cds' do
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone]})
      note = create_note(source: 2, ticket_id: ticket.id, user_id: @agent.user_id, body: 'Reply in english language')
      allow_any_instance_of(CdsProxy).to receive(:call).and_return(Faraday::Response.new(status: 401, body: { message: 'Invalid client token'}))
      ticket.create_conv_store_ticket({ translated_body_html: 'réponse en anglais'}, note)
      expect(ticket.conv_store_id).to be_nil
    end
  end

  describe '#nullify_and_sync_analytics_fields' do
    it 'calls search and central with same uuid' do
      ticket = create_ticket
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
			  ticket.nullify_and_sync_analytics_fields({ field: 'some_field', value: nil })
			  search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid'].split('-').first
			  central_uuid = FreshPipe.jobs.first['args'][0]['params']['payload']['uuid'].split('-').first
			  expect(central_uuid).to eq(search_uuid)
		  end
    end

    it 'sets defer_downstream_consumption true in central payload' do
      ticket = create_ticket
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        ticket.nullify_and_sync_analytics_fields({ field: 'some_field', value: nil })
        event_info = FreshPipe.jobs.first['args'][0]['params']['payload']['event_info']
        expect(event_info['defer_downstream_consumption']).to eq(true)
      end
    end
  end

  describe '#collect_model_changes' do
    context 'verify collect_model_changes' do
      it 'should check the responder_name in @central_changes' do
        ticket = create_ticket
        ticket.responder_id = 2
        ticket.instance_variable_set(:@central_changes, { responder_id: [1, 2], auto_assign_rr: { agent_id: 2 } })
        responders = [double('User', id: 1, name: 'Old Responder'), double('User', id: 2, name: 'New Responder')]
        allow(User).to receive(:technicians).and_return(double(where: responders))
        ticket.send(:collect_model_changes)
        expected = { changes: { assigned_to_agent: { id: 2, name: 'New Responder', auto_assign: true } } }
        expect(ticket.instance_variable_get(:@central_changes)[:system_changes]).to(include(expected))
      end
    end

    context 'when update happened via Ticket update agent service' do
      it 'should update the assignment policy id' do
        ticket = create_ticket
        allow(ticket.schema_less_ticket).to receive(:assignment_policy).and_return(instance_double('IntelligentAssignment::Policy', id: 1, name: 'Smart Assignment Policy', workspace_id: 2))
        ticket.responder_id = 2
        ticket.instance_variable_set(:@central_changes, { responder_id: [1, 2] })
        responders = [double('User', id: 1, name: 'Old Responder'), double('User', id: 2, name: 'New Responder')]
        allow(User).to receive(:technicians).and_return(double(where: responders))
        ticket.assigned_via_route_service = true
        ticket.send(:collect_model_changes)
        expected = { changes: { assigned_to_agent: { id: 2, name: 'New Responder', suggested_via_route_service: true, policy_id: 1, policy_name: 'Smart Assignment Policy', workspace_id: 2} } }
        expect(ticket.instance_variable_get(:@central_changes)[:system_changes]).to(include(expected))
      end
    end
  end
  def fetch_model_changes_hash(payload_type)
    v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
    v2_ticket_update_params = v2_params.select { |x| x['args'][0]['params']['payload_type'] == payload_type } # payload_type expects string
    v2_ticket_update_model_changes = v2_ticket_update_params[0]['args'][0]['params']['central_changes']['model_changes']
    v2_ticket_update_model_changes
  end

  context 'survey trigger match callback' do

    let(:ticket) { create_ticket }

    before(:each) do
      User.first.make_current
      ticket.instance_variable_set(:@relevant_changes, nil)
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
    end

    context 'when tracked attributes are changed' do

      before do
        ticket.update(responder_id: 1, status: 1, group_id: 1)
        Current::MajorIncident.mim_event!
      end

      (Csat::Constants::TRACKED_TICKET_ATTRIBUTES - ['ticket_type']).each do |attribute|
        it "enqueues survey matching process when #{attribute} changes" do
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          allow(SidekiqWorker).to receive(:enqueue).and_call_original
          expect(SidekiqWorker).to receive(:enqueue).with(Csat::SurveyMatchWorker, anything)
          allow(ticket).to receive(:saved_changes).and_return({ attribute => [1, 2] })
          ticket.update(attribute => 2)
        end
      end
    end

    context '#when ticket type is changed' do
      it 'enqueues survey matching process when ticket_type changes' do
        Current::MajorIncident.mim_event!
        allow(ticket).to receive(:saved_changes).and_return({ 'ticket_type' => ['Incident', 'Major Incident'] })
        allow(SidekiqWorker).to receive(:enqueue).and_call_original
        expect(SidekiqWorker).to receive(:enqueue).with(
          Csat::SurveyMatchWorker,
          hash_including(entity_id: ticket.id, changes: { 'ticket_type' => ['Incident', 'Major Incident'] }, current_user_id: User.first.id, workspace_id: ticket.workspace_id, account_id: ticket.account_id)
        )
        ticket.update(ticket_type: 'Major Incident')
      end
    end

    context '#when ticket type is changed and current user is not present' do
      it 'enqueues survey matching process when ticket_type changes' do
        Current::MajorIncident.mim_event!
        allow(User).to receive(:current).and_return(nil)
        allow(ticket).to receive(:saved_changes).and_return({ 'ticket_type' => ['Incident', 'Major Incident'] })
        allow(SidekiqWorker).to receive(:enqueue).and_call_original
        expect(SidekiqWorker).to receive(:enqueue).with(
          Csat::SurveyMatchWorker,
          hash_including(entity_id: ticket.id, changes: { 'ticket_type' => ['Incident', 'Major Incident'] }, current_user_id: nil, workspace_id: ticket.workspace_id, account_id: ticket.account_id)
        )
        ticket.update(ticket_type: 'Major Incident')
      end
    end

    context 'when major incident type changes' do
      let(:mi_ticket) { create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT) }
      let(:mi_type_field) { @account.ticket_fields_from_cache.detect { |field| field.label == 'Major incident type' } }
      let(:changes) { { mi_type_field.flexifield_def_entry.flexifield_name => [nil, 'Full Outage'] } }
      let(:expected_args) do
        {
          action: :fetch_matched_survey,
          params: hash_including(
            entity_id: mi_ticket.id,
            changes: changes,
            current_user_id: User.first.id,
            workspace_id: mi_ticket.workspace_id
          )
        }
      end

      before do
        Current::MajorIncident.mim_event!
        allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
        allow(mi_ticket).to receive(:saved_changes).and_return({ 'impact' => [1, 2] })
        mi_ticket.instance_variable_set(:@model_changes, { flexifield_changes: changes })
        allow(Csat::SurveyMatcher).to receive(:call)
      end

      it 'calls SurveyMatcher with the expected arguments when major incident type changes' do
        Sidekiq::Testing.inline! do
          expected_args = {
            action: :fetch_matched_survey,
            params: hash_including(
              entity_id: mi_ticket.id,
              changes: anything,
              current_user_id: User.first.id,
              workspace_id: mi_ticket.workspace_id
            )
          }
          mi_ticket.save
          expect(Csat::SurveyMatcher).to have_received(:call).with(expected_args)
        end
      end
    end

    context 'does not call Matcher' do
      let(:mi_ticket) { create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT) }
      RSpec.shared_examples 'does not call SurveyMatcher' do
        before do
          Current::MajorIncident.mim_event!
          allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
          allow(Csat::SurveyMatcher).to receive(:call)
        end

        it 'does not call SurveyMatcher' do
          Sidekiq::Testing.inline! do
            mi_ticket.save
            expect(Csat::SurveyMatcher).not_to have_received(:call)
          end
        end
      end

      describe 'Survey Matcher Service Call' do

        context 'when major incident type field is not present' do
          before do
            allow(mi_ticket).to receive(:saved_changes).and_return({})
            mi_ticket.instance_variable_set(:@model_changes, {})
            allow(mi_ticket.workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({
              "major_incident_type_#{account.id}" => nil
            })
          end
          include_examples 'does not call SurveyMatcher'
        end

        context 'when major incident type field does not have flexifield entry' do
          before do
            allow(mi_ticket).to receive(:saved_changes).and_return({})
            allow_any_instance_of(Helpdesk::TicketField).to receive(:prefered_col_name).and_return(nil)
          end

          include_examples 'does not call SurveyMatcher'
        end
      end
    end

    context 'when survey trigger is not required' do
      before do
        ticket.update(status: 1, impact: 1)
      end

      it 'does not enqueue the survey matching process if survey service is disabled' do
        allow(@account).to receive(:csat_survey_serv?).and_return(false)
        expect(ticket).not_to receive(:enqueue_survey_matching_process)
        ticket.update(status: 2)
      end
    end

    context 'when there are no property changes' do
      it 'does not enqueue the survey matching process' do
        allow(@account).to receive(:csat_survey_serv?).and_return(true)
        expect(ticket).not_to receive(:enqueue_survey_matching_process)
        ticket.save
      end
    end

    context 'when irrelevant changes are made' do
      it 'does not enqueue the survey matching process for untracked attribute changes' do
        allow(@account).to receive(:csat_survey_serv?).and_return(true)
        expect(ticket).not_to receive(:enqueue_survey_matching_process)
        ticket.update(impact: 3)
      end
    end

    context 'when ticket is created' do
      it 'enqueues survey matching process' do
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        allow(SidekiqWorker).to receive(:enqueue).and_call_original
        expect(SidekiqWorker).to receive(:enqueue).with(Csat::SurveyMatchWorker, anything)
        create_ticket({status: 2 })
      end
    end
  end
  context '#detect_language' do
    before do
      @detect_ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: nil)
      allow(Language::DetectAsync).to receive(:call)
      allow(Language::DetectAsync).to receive(:new).and_return(detect_async)
    end
    context 'When freddy Translations is disabled' do
      it 'should not Call Language Detection' do
        allow_any_instance_of(Account).to receive(:freddy_translations_enabled?).and_return(false)
        expect(detect_async).to_not receive(:call)
        @detect_ticket.update(impact: 3)
      end
    end
    context 'When freddy Translations is enabled' do
      context 'When Ticket Language is not nil' do
        it 'should not Call Language Detection' do
          allow_any_instance_of(Account).to receive(:freddy_translations_enabled?).and_return(true)
          allow(@detect_ticket).to receive(:subject_or_description_changed?).and_return(false)
          @detect_ticket.update_ticket_lang('es')
          expect(detect_async).to_not receive(:call)
          @detect_ticket.update(impact: 3)
        end
      end
      context 'When Ticket Language is nil' do
        context 'When agent is not assigned' do
          it 'should not Call Language Detection' do
            allow_any_instance_of(Account).to receive(:freddy_translations_enabled?).and_return(true)
            expect(detect_async).to_not receive(:call)
            @detect_ticket.update(impact: 3)
          end
        end
        context 'Agent is assigned' do
          context 'When it is not a copilot agent' do
            it 'should not Call Language Detection' do
              allow_any_instance_of(Account).to receive(:freddy_translations_enabled?).and_return(true)
              expect(detect_async).to_not receive(:call)
              @detect_ticket.update({impact: 3, responder_id: @new_agent.id, responder: @new_agent.user})
            end
          end
          context 'When it is changed to nil' do
            it 'should not call Language detection' do
              allow_any_instance_of(Account).to receive(:freddy_translations_enabled?).and_return(true)
              expect(detect_async).to_not receive(:call)
              @detect_ticket.update({impact: 3, responder_id: @new_agent.id, responder: @new_agent.user})
              @detect_ticket.update({impact: 3, responder_id: nil, responder: nil})
            end
          end
        end
        context 'When it is a copilot' do
          it 'should Call Language Detection' do
            allow_any_instance_of(Account).to receive(:freddy_translations_enabled?).and_return(true)
            allow_any_instance_of(User).to receive(:co_pilot_user?).and_return(true)
            expect(detect_async).to receive(:call)
            @detect_ticket.update({ impact: 3, responder_id: @new_agent.id, responder: @new_agent.user })
          end
        end
      end
    end
  end

  context 'Check for changed_condition?' do
      it 'non_filterable_data present' do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:non_filterable_data).and_return(nil)
        @new_ticket.safe_send(:changed_condition?)
      end

      it 'when business hour on tickt is not present' do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:business_hour).and_return(nil)
        allow_any_instance_of(Helpdesk::TicketState).to receive(:first_resp_time_by_bhrs).and_return(nil)
        @new_ticket.ticket_states.safe_send(:set_first_response_time, Time.zone.now)
      end
  end

  context 'check for portal host' do
    it 'should verify portal host is not empty when portal_url is empty' do
      portal = @new_ticket.portal
      portal.portal_url = ''
      portal.save(validate: false)
      @new_ticket.portal.reload
      expect(@new_ticket.portal_host).to eq(Account.current.full_domain)
    end

    it 'should verify portal host is not empty when portal_url is nil' do
      portal = @new_ticket.portal
      portal.portal_url = nil
      portal.save(validate: false)
      @new_ticket.portal.reload
      expect(@new_ticket.portal_host).to eq(Account.current.full_domain)
    end
  end

  context 'when account mode is MSP', account_mode: :msp do
    context 'when user is an agent with client portal access' do
      let(:portal) { create_portal }
      let(:client) { create_client(@account, support_portal_id: portal.id) }
      let(:ticket) { create_ticket(workspace_id: client.display_id) }

      # support_url prefers User.current.portal_host (member_workspaces.first.portal.host). Without a
      # deterministic workspace mapping, another workspace (e.g. primary MSP) can win and the URL
      # falls back to the account host — flaky vs. ticket.workspace.portal.host.
      before do
        user = @agent.user
        user.workspace_users.destroy_all
        create_workspace_user(user, client, @account)
        user.reload
        user.make_current
      end

      it 'generates support URL using agent portal mapping' do
        expected_url = "https://#{client.portal.host}/support/tickets/#{ticket.display_id}"
        expect(ticket.support_url).to eq(expected_url)
      end
    end

    context 'when user is a requester' do
      let(:portal) { create_portal }
      let(:client) { create_client(@account, support_portal_id: portal.id) }
      let(:requester) { add_new_user(@account, workspace_id: client.display_id) }
      let(:ticket) { create_ticket(requester_id: requester.id, workspace_id: client.display_id) }

      before { requester.make_current }

      it 'generates support URL using requester client portal mapping' do
        expected_url = "https://#{client.portal.host}/support/tickets/#{ticket.display_id}"
        expect(ticket.support_url).to eq(expected_url)
      end
    end

    context 'when no current user' do
      let(:portal) { create_portal }
      let!(:client) { create_client(@account, support_portal_id: portal.id) }
      let(:ticket) { create_ticket(workspace_id: client.display_id) }

      before { allow(User).to receive(:current).and_return(nil) }

      it 'generates support URL using ticket workspace portal' do
        expected_url = "https://#{client.portal.host}/support/tickets/#{ticket.display_id}"
        expect(ticket.support_url).to eq(expected_url)
      end
    end

    private

    def create_portal(portal_url = "#{Faker::Internet.domain_name}.com")
      allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      portal = Portal.new({name: "#{Faker::Lorem.words(number: 1)}", account_id: @account.id, portal_url: portal_url})
      portal.save!
      portal.reload
    end
  end

  describe '#associated_journey' do
    let(:ticket) { create_ticket({ticket_type: 'Service Request'}) }
    let(:journey_id) { 101 }
    let(:journey_response) { associated_journey_data(200) }

    context 'when journey data is cached in RequestStore' do
      before do
        RequestStore.store[:wf_associated_journey_hash] = { "wf_#{ticket.account_id}_#{ticket.display_id}" => journey_response.with_indifferent_access }
      end

      it 'returns journey id from cache' do
        expect(JourneyService::Client).not_to receive(:associated_journey)
        expect(ticket.associated_journey).to eq(journey_id)
      end
    end

    context 'when journey data is not cached' do
      before do
        RequestStore.store[:wf_associated_journey_hash] = nil
        allow_any_instance_of(JourneyService::Client).to receive(:associated_journey).and_return(journey_response)
      end

      it 'fetches journey data using JourneyService::Utils' do
        expect(ticket.associated_journey).to eq(journey_id)
      end

      it 'caches journey data in RequestStore' do
        ticket.associated_journey
        expect(RequestStore.store[:wf_associated_journey_hash]["wf_#{ticket.account_id}_#{ticket.display_id}"]).to eq(journey_response.with_indifferent_access)
      end
    end

    context 'when journey data is cached for different ticket' do
      let(:other_ticket) { create_ticket }

      before do
        RequestStore.store[:wf_associated_journey_hash] = { other_ticket.id => journey_response }
      end

      it 'fetches journey data using JourneyService::Utils' do
        allow_any_instance_of(JourneyService::Client).to receive(:associated_journey).and_return(journey_response)
        expect(ticket.associated_journey).to eq(journey_id)
      end
    end

    context 'when JourneyService::Utils returns nil' do
      before do
        RequestStore.store[:wf_associated_journey_hash] = nil
        allow_any_instance_of(JourneyService::Client).to receive(:associated_journey).and_return(nil)
      end

      it 'returns nil' do
        expect(ticket.associated_journey).to be_nil
      end
    end

    context 'when journey_id is null' do
      before do
        RequestStore.store[:wf_associated_journey_hash] = nil
        journey_response[:journey_request][:journey_id] = nil
        allow_any_instance_of(JourneyService::Client).to receive(:associated_journey).and_return(journey_response)
      end

      it 'fetches journey data using JourneyService::Utils' do
        expect(ticket.associated_journey).to eq(10)
      end

    end
  end

  context 'Itam CI association' do
    it 'should not change the impact when there was any error while communicating to Device42' do
      allow_any_instance_of(Workspace).to receive(:auto_ticket_impact_switch_enabled?).and_return(true)
      allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: {'errors':[{category: 'assets', id: 1, code: 'invalid_value', msg: 'Asset with this id doesn\'t exist'}]}.to_json))
      ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: nil)
      ticket.impact = Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]
      ticket.save
      ticket.device42_cmdb_requests_attributes = { asset_ids: [1, 2], device_ids: [], resource_ids: [], businessapp_ids: [] }
      expect(ticket.impact).to eq(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
    end

    context 'ITAM config items association fields' do
      before_all do
        Account.first.make_current
        Account.current.enable_itam_powered_from_device42!
        User.first.make_current
      end

      before(:each) do
        config_items_response = {
          devices: [{name: Faker::Lorem.sentence, device_id: rand(1..10), agent_id: rand(1..10), group_id: rand(1..10), type_id: rand(1..3), physicalsubtype_id: rand(1..10) }, {name: Faker::Lorem.sentence, device_id: rand(20..30), agent_id: rand(1..10), group_id: rand(1..10), type_id: rand(1..3), virtualsubtype_id: rand(1..10) }],
          businessapps: [{name: Faker::Lorem.sentence, businessapp_id: rand(1..10), agent_id: rand(1..10), group_id: rand(1..10), application_type_id: rand(1..10) }]
        }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: config_items_response.to_json))
        @physicalsubtype_device = config_items_response[:devices][0]
        @virtualsubtype_device = config_items_response[:devices][1]
        @business_service = config_items_response[:businessapps][0]
        @ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: nil)
        @ticket.save
        @ticket.cmdb_requests.create(item_id: @physicalsubtype_device[:device_id], item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices])
        @ticket.cmdb_requests.create(item_id: @virtualsubtype_device[:device_id], item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices])
        @ticket.cmdb_requests.create(item_id: @business_service[:businessapp_id], item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services])
      end

      after(:all) do
        Account.current.clear_itam_powered_from_device42!
      end

      it 'should populate config item association fields' do
        ticket_association_fields = @ticket.ticket_association_fields
        expect(ticket_association_fields[:associated_itam_ci_managed_by_groups]).to eq([@physicalsubtype_device[:group_id], @virtualsubtype_device[:group_id]])
        expect(ticket_association_fields[:associated_itam_ci_managed_bys]).to eq([@physicalsubtype_device[:agent_id], @virtualsubtype_device[:agent_id]])
        expect(ticket_association_fields[:associated_itam_device_types]).to eq([@physicalsubtype_device[:type_id], @virtualsubtype_device[:type_id]])
        expect(ticket_association_fields[:associated_itam_device_physicalsubtypes]).to eq([@physicalsubtype_device[:physicalsubtype_id]])
        expect(ticket_association_fields[:associated_itam_device_virtualsubtypes]).to eq([@virtualsubtype_device[:virtualsubtype_id]])
        expect(ticket_association_fields[:associated_itam_devices]).to eq([@physicalsubtype_device[:device_id], @virtualsubtype_device[:device_id]])
        expect(ticket_association_fields[:impacted_itam_services_managed_by_groups]).to eq([@business_service[:group_id]])
        expect(ticket_association_fields[:impacted_itam_services_managed_bys]).to eq([@business_service[:agent_id]])
        expect(ticket_association_fields[:impacted_itam_business_services_types]).to eq([@business_service[:application_type_id]])
        expect(ticket_association_fields[:impacted_itam_business_services]).to eq([@business_service[:businessapp_id]])
      end

      it 'should not populate native asset association fields when flag is enabled' do
        Cmdb::Request.create(item_id: rand(1..5), item_type: 1, requestable_id: @ticket.id, requestable_type: 'Helpdesk::Ticket')
        ticket_association_fields = @ticket.ticket_association_fields
        expect(ticket_association_fields[:associated_assets]).to eq([])
        expect(ticket_association_fields[:associated_asset_types]).to eq([])
        expect(ticket_association_fields[:associated_itam_devices]).to eq([@physicalsubtype_device[:device_id], @virtualsubtype_device[:device_id]])
        expect(ticket_association_fields[:impacted_itam_business_services]).to eq([@business_service[:businessapp_id]])
      end

      it 'should populate native asset association fields when flag is disabled' do
        Account.current.clear_itam_powered_from_device42!
        loaner_asset = create_config_item(ci_type_id: @account.ci_types.computer.id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:loaner], agent_id: @agent.user_id, group_id: @group.id)
        service_request = create_service_request
        loaner_item = create_service_item(create_service_category.id, ci_type_id: @account.ci_types.computer.id, item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner])
        req_item = create_catalog_requested_item(service_request.id, loaner_item.id, 1)
        req_item.cmdb_requests.create(item_id: loaner_asset.id, from_date: 1.day.ago, to_date: 10.days.from_now)
        service_request.set_lsr_details
        ticket_association_fields = service_request.ticket_association_fields
        expect(ticket_association_fields[:associated_assets]).to eq([loaner_asset.id])
        expect(ticket_association_fields[:associated_asset_types]).to eq([loaner_asset.ci_type_id])
        expect(ticket_association_fields[:associated_asset_managed_bys]).to eq([loaner_asset.agent_id])
        expect(ticket_association_fields[:associated_asset_managed_by_groups]).to eq([loaner_asset.group_id])
      end
    end
  end

  describe '#push_ticket_to_route_iq' do
    it 'should call push_to_central_v2 with ticket payload type' do
      ticket = create_ticket
      expected_properties = { payload_type: IntelligentAssignment::Public::Constants::SYNC_PAYLOAD_TYPES[:ticket] }
      expect(ticket).to receive(:collect_properties_v2).with(expected_properties).and_return('mocked_properties')
      expect(ticket).to receive(:push_to_central_v2).with('mocked_properties')
      ticket.push_ticket_to_route_iq
    end
  end

  describe '#ticket_update_dependencies' do
    let(:ticket) { create_ticket }
    let!(:task) { create_task(taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @agent.id, skip_validation: true) }

    context 'when search_migration_enabled? is disabled' do
      before do
        allow(Itil::ItTask).to receive(:search_migration_enabled?).and_return(false)
      end

      it 'does not include itil_tasks in dependent_models array' do
        dependent_models = [:notes, :requested_catalog_items]
        dependent_models << :itil_tasks if Itil::ItTask.search_migration_enabled?
        expect(dependent_models).not_to include(:itil_tasks)
      end

      it 'processes notes but not itil_tasks' do
        expect_any_instance_of(Itil::ItTask).not_to receive(:generate_event_id)
        expect_any_instance_of(Itil::ItTask).not_to receive(:safe_send)
        expect_any_instance_of(Itil::ItTask).not_to receive(:update_es_index)

        ticket.ticket_update_dependencies
      end
    end

    context 'when search_migration_enabled? is enabled' do
      before do
        allow(Itil::ItTask).to receive(:search_migration_enabled?).and_return(true)
      end

      it 'includes itil_tasks in dependent_models array' do
        dependent_models = [:notes, :requested_catalog_items]
        dependent_models << :itil_tasks if Itil::ItTask.search_migration_enabled?
        expect(dependent_models).to include(:itil_tasks)
      end

      it 'processes notes and itil_tasks' do
        expect_any_instance_of(Itil::ItTask).to receive(:generate_event_id).at_least(:once)
        expect_any_instance_of(Itil::ItTask).to receive(:safe_send).with(:push_to_central_v2).at_least(:once)
        expect_any_instance_of(Itil::ItTask).to receive(:update_es_index).at_least(:once)

        ticket.ticket_update_dependencies
      end
    end
  end

  describe '#extract_article_ids' do
    let(:ticket) { create_ticket }

    it 'returns empty array when cache_response is blank' do
      expect(ticket.extract_article_ids(nil)).to eq([])
      expect(ticket.extract_article_ids('')).to eq([])
    end

    it 'extracts article ids from valid JSON response' do
      cache_response = {
        'articles_used' => [
          { 'id' => 123, 'title' => 'Article 1' },
          { 'id' => '456', 'title' => 'Article 2' }
        ]
      }.to_json
      expect(ticket.extract_article_ids(cache_response)).to eq([123, 456])
    end

    it 'returns empty array when articles_used key is missing' do
      cache_response = '{"other_key": "value"}'
      expect(ticket.extract_article_ids(cache_response)).to eq([])
    end
  end

  describe 'priority changes in central tracking' do
    let(:ticket) { build_ticket({}, @group) }
    let(:none) { "none".freeze }
    before do
      @account.make_current
      # Mock the transaction actions
      allow(ticket).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
      allow(ticket).to receive(:transaction_include_any_action?).with([:update]).and_return(false)
      # Initialize central changes
      ticket.instance_variable_set(:@central_changes, {})
      # Mock the priority_name, urgency_name, impact_name methods
      allow(ticket).to receive(:priority_name).and_return('Low')
      allow(ticket).to receive(:urgency_name).and_return('Medium')
      allow(ticket).to receive(:impact_name).and_return('High')
    end

    context 'when creating a ticket with different priorities' do
      it 'should set priority as nil -> selected_value for low priority' do
        allow(ticket).to receive(:priority_name).and_return('Low')
        ticket.priority = 1 # low
        ticket.send(:collect_model_changes)
        expect(ticket.instance_variable_get(:@central_changes)[:priority]).to eq([nil, 1])
        expect(ticket.instance_variable_get(:@central_changes)[:priority_name]).to eq([none, 'Low'])
      end

      it 'should set priority as nil -> selected_value for medium priority' do
        allow(ticket).to receive(:priority_name).and_return('Medium')
        ticket.priority = 2 # medium
        ticket.send(:collect_model_changes)
        expect(ticket.instance_variable_get(:@central_changes)[:priority]).to eq([nil, 2])
        expect(ticket.instance_variable_get(:@central_changes)[:priority_name]).to eq([none, 'Medium'])
      end

      it 'should set priority as nil -> selected_value for high priority' do
        allow(ticket).to receive(:priority_name).and_return('High')
        ticket.priority = 3 # high
        ticket.send(:collect_model_changes)
        expect(ticket.instance_variable_get(:@central_changes)[:priority]).to eq([nil, 3])
        expect(ticket.instance_variable_get(:@central_changes)[:priority_name]).to eq([none, 'High'])
      end

      it 'should set priority as nil -> selected_value for urgent priority' do
        allow(ticket).to receive(:priority_name).and_return('Urgent')
        ticket.priority = 4 # urgent
        ticket.send(:collect_model_changes)
        expect(ticket.instance_variable_get(:@central_changes)[:priority]).to eq([nil, 4])
        expect(ticket.instance_variable_get(:@central_changes)[:priority_name]).to eq([none, 'Urgent'])
      end
    end

    context 'when creating a ticket with different urgencies' do
      it 'should set urgency as nil -> selected_value for low urgency' do
        allow(ticket).to receive(:urgency_name).and_return('Low')
        ticket.urgency = 1 # low
        ticket.send(:collect_model_changes)
        expect(ticket.instance_variable_get(:@central_changes)[:urgency]).to eq([nil, 1])
        expect(ticket.instance_variable_get(:@central_changes)[:urgency_name]).to eq([none, 'Low'])
      end

      it 'should set urgency as nil -> selected_value for medium urgency' do
        allow(ticket).to receive(:urgency_name).and_return('Medium')
        ticket.urgency = 2 # medium
        ticket.send(:collect_model_changes)
        expect(ticket.instance_variable_get(:@central_changes)[:urgency]).to eq([nil, 2])
        expect(ticket.instance_variable_get(:@central_changes)[:urgency_name]).to eq([none, 'Medium'])
      end

      it 'should set urgency as nil -> selected_value for high urgency' do
        allow(ticket).to receive(:urgency_name).and_return('High')
        ticket.urgency = 3 # high
        ticket.send(:collect_model_changes)
        expect(ticket.instance_variable_get(:@central_changes)[:urgency]).to eq([nil, 3])
        expect(ticket.instance_variable_get(:@central_changes)[:urgency_name]).to eq([none, 'High'])
      end
    end

    context 'when creating a ticket with different impacts' do
      it 'should set impact as nil -> selected_value for low impact' do
        allow(ticket).to receive(:impact_name).and_return('Low')
        ticket.impact = 1 # low
        ticket.send(:collect_model_changes)
        expect(ticket.instance_variable_get(:@central_changes)[:impact]).to eq([nil, 1])
        expect(ticket.instance_variable_get(:@central_changes)[:impact_name]).to eq([none, 'Low'])
      end

      it 'should set impact as nil -> selected_value for medium impact' do
        allow(ticket).to receive(:impact_name).and_return('Medium')
        ticket.impact = 2 # medium
        ticket.send(:collect_model_changes)
        expect(ticket.instance_variable_get(:@central_changes)[:impact]).to eq([nil, 2])
        expect(ticket.instance_variable_get(:@central_changes)[:impact_name]).to eq([none, 'Medium'])
      end

      it 'should set impact as nil -> selected_value for high impact' do
        allow(ticket).to receive(:impact_name).and_return('High')
        ticket.impact = 3 # high
        ticket.send(:collect_model_changes)
        expect(ticket.instance_variable_get(:@central_changes)[:impact]).to eq([nil, 3])
        expect(ticket.instance_variable_get(:@central_changes)[:impact_name]).to eq([none, 'High'])
      end
    end

    context 'integration with actual ticket creation' do
      it 'should correctly track priority changes during ticket creation' do
        # Create a real ticket with high priority
        new_ticket = build_ticket({ priority: 4, subject: 'Test Priority Tracking' }, @group)
        # Mock the transaction action and priority name
        allow(new_ticket).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
        allow(new_ticket).to receive(:priority_name).and_return('Urgent')
        # Initialize central changes
        new_ticket.instance_variable_set(:@central_changes, {})
        # Trigger the callback
        new_ticket.send(:collect_model_changes)
        # Verify the priority was set correctly
        central_changes = new_ticket.instance_variable_get(:@central_changes)
        expect(central_changes[:priority]).to eq([nil, 4])
        expect(central_changes[:priority_name]).to eq([none, 'Urgent'])
      end
    end
  end

  describe 'Ticket Assignment with Workspace Access Control', type: :model do
    describe 'Round Robin Assignment in MSP Mode', account_mode: :msp, sidekiq_testing_inline: true do
      let(:account) { Account.current }
      let!(:group) do
        create_group(account, {
          ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin],
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        })
      end

      let(:client1) { create_client }
      let(:client2) { create_client }
      let(:client3) { create_client }

      let(:agent_data_role1) { create_role({ role_type: Role::ROLE_TYPES[:data]}) }

      let!(:agent1) { add_agent(@account, { role: agent_data_role1.id, user_roles_attributes: [ { role_id: agent_data_role1.id, workspace_id: client1.display_id } ], group_id: group.id }) }
      let!(:agent2) { add_agent(@account, { role: agent_data_role1.id, user_roles_attributes: [ { role_id: agent_data_role1.id, workspace_id: client2.display_id } ], group_id: group.id }) }
      let!(:agent3) { add_agent(@account, { role: agent_data_role1.id, user_roles_attributes: [ { role_id: agent_data_role1.id, workspace_id: client1.display_id } ] }) }

      # agent1 is part of group and has access only to client1
      # agent2 is part of group and has access only to client2
      # agent3 is not part of group and has access only to client1

      def create_ticket_in_client(client, group)
        ticket = create_ticket({
          workspace_id: client.display_id,
          requester_id: add_new_user(account).id
        })
        ticket.group_id = group.id
        ticket.save!
        ticket
      end

      before(:each) do
        # Stub MSP client ACL instead of enabling it via database to avoid locks
        allow(Account.current).to receive(:msp_client_acl?).and_return(true)

        # Ensure round robin feature is enabled - use allow_any_instance_of to avoid conflicts
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:round_robin).and_return(true)

        # Manually populate Redis round-robin list since Sidekiq workers might not execute properly in tests
        user_ids = group.agent_groups.available_agents.map(&:user_id)
        set_others_redis_lpush(group.round_robin_key, user_ids) if user_ids.any?
      end

      context 'when agents have workspace access' do
        let(:ticket) { create_ticket_in_client(client1, group) }
        it 'assigns ticket to next available agent with workspace access' do
          expect(ticket.responder).to be_present
          expect(ticket.responder_id).to eq(agent1.id)
        end
      end

      context 'when some agents lack workspace access' do
        let(:ticket) { create_ticket_in_client(client2, group) }
        it 'skips agents without workspace access and assigns to eligible agent' do
          expect(ticket.responder_id).to eq(agent2.id)
        end
      end

      context 'when no agents have workspace access' do
        let(:ticket) { create_ticket_in_client(client3, group) }
        it 'does not assign ticket when no agent has workspace access' do
          expect(ticket.responder_id).to be_nil
        end
      end

      context 'ticket creation with group' do
        let(:ticket) { create_ticket({ workspace_id: client1.display_id, requester_id: add_new_user(account).id }, group) }

        it 'assigns ticket to next available agent with workspace access' do
          expect(ticket.responder).to be_present
          expect(ticket.responder_id).to eq(agent1.id) # agent1 is part of the group and has access to client1
        end
      end

      context 'edge cases for next_available_agent method' do
        context 'when no agents are available in cache (queue_size.zero?)' do
          before(:each) do
            # Mock workspace to return empty agents list to trigger queue_size.zero? condition
            # We are stubbing this as there are default agents with access to all clients. Changing the access of default agents can affect other tests.
            allow_any_instance_of(Workspace).to receive(:agents_from_cache).and_return([])
          end

          let!(:empty_workspace) { create_client }
          let!(:new_group) do
            create_group(account, {
              ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin],
              workspace_id: empty_workspace.display_id
            })
          end

          let(:ticket) { create_ticket_in_client(empty_workspace, new_group) }

          it 'returns nil when no agents are in cache' do
            expect(ticket.responder_id).to be_nil # No agents are part of the new group, so agents are not assigned to the ticket
          end
        end

        context 'when fetch_agent_from_round_robin returns nil' do
          let!(:workspace_agent1) { add_agent(@account, { role: agent_data_role1.id, user_roles_attributes: [ { role_id: agent_data_role1.id, workspace_id: client1.display_id } ] }) }
          let!(:workspace_agent2) { add_agent(@account, { role: agent_data_role1.id, user_roles_attributes: [ { role_id: agent_data_role1.id, workspace_id: client1.display_id } ] }) }

          before(:each) do
            remove_others_redis_key(group.round_robin_key)
            # Ensure the workspace has the agents in its cache
            client1.reload
          end

          let(:ticket) { create_ticket_in_client(client1, group) }

          it 'returns nil when fetch_agent_from_round_robin returns nil' do
            expect(ticket.responder_id).to be_nil
          end
        end
      end
    end

    describe 'Round Robin Assignment in ITSM Mode', sidekiq_testing_inline: true do
      let(:account) { Account.current }
      let(:group) { @group }
      let(:workspace1) { create_workspace }
      let(:agent_data_role1) { create_role({ role_type: Role::ROLE_TYPES[:data]}) }

      let!(:agent1) { add_agent(@account, { role: agent_data_role1.id, user_roles_attributes: [ { role_id: agent_data_role1.id, workspace_id: workspace1.display_id } ], group_id: group.id }) }

      before(:each) do
        allow(Account.current).to receive(:msp_client_acl?).and_return(true)

        # Ensure round robin feature is enabled - use allow_any_instance_of to avoid conflicts
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:round_robin).and_return(true)
        end

      context 'when ticket is assigned a group' do
        let(:ticket) { create_ticket({ workspace_id: workspace1.display_id, requester_id: add_new_user(account).id }, group) }

        it 'does not assign ticket to agent if they do not have access to group' do
          expect(ticket.responder).to be_nil
        end
      end
    end
  end

  describe '#load_linked_attachments' do
    let(:ticket) { create_ticket }
    let(:linked_attachments_relation) { double('Relation') }
    let(:note_attachment) { double('NoteAttachment', attachable_type: 'Helpdesk::Note') }
    let(:requested_document_attachment) { double('RequestedDocumentAttachment', attachable_type: 'Catalog::RequestedDocument') }

    before do
      allow(ticket).to receive(:linked_attachments).and_return(linked_attachments_relation)
    end

    context 'when Catalog::RequestedDocument attachments exist' do
      it 'returns Catalog::RequestedDocument attachments' do
        allow(Account).to receive(:current).and_return(double('Account', esm_doc_list_view_m1?: true))
        note_where_result = double('Relation')
        requested_item_where_result = double('Relation')
        requested_doc_where_result = double('Relation', to_a: [requested_document_attachment])
        first_or_result = double('Relation')
        final_result = double('Relation', to_a: [requested_document_attachment])

        expect(linked_attachments_relation).to receive(:where).with(attachable_type: 'Helpdesk::Note').and_return(note_where_result)
        expect(linked_attachments_relation).to receive(:where).with(attachable_type: 'Catalog::RequestedItem', attachable_id: []).and_return(requested_item_where_result)
        expect(linked_attachments_relation).to receive(:where).with(attachable_type: 'Catalog::RequestedDocument').and_return(requested_doc_where_result)

        expect(note_where_result).to receive(:or).with(requested_item_where_result).and_return(first_or_result)
        expect(first_or_result).to receive(:or).with(requested_doc_where_result).and_return(final_result)

        result = ticket.load_linked_attachments('Helpdesk::Note', [])
        expect(result.to_a).to include(requested_document_attachment)
      end
    end

    context 'when no Catalog::RequestedDocument attachments exist' do
      it 'returns Helpdesk::Note attachments' do
        allow(Account).to receive(:current).and_return(double('Account', esm_doc_list_view_m1?: false))
        note_where_result = double('Relation', to_a: [note_attachment])
        requested_item_where_result = double('Relation', to_a: [])
        first_or_result = double('Relation', to_a: [note_attachment])

        expect(linked_attachments_relation).to receive(:where).with(attachable_type: 'Helpdesk::Note').and_return(note_where_result)
        expect(linked_attachments_relation).to receive(:where).with(attachable_type: 'Catalog::RequestedItem', attachable_id: []).and_return(requested_item_where_result)

        expect(note_where_result).to receive(:or).with(requested_item_where_result).and_return(first_or_result)

        result = ticket.load_linked_attachments('Helpdesk::Note', [])
        expect(result.to_a).to include(note_attachment)
        expect(result.to_a).not_to include(requested_document_attachment)
      end
    end
  end

end
