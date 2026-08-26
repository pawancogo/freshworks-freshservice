# frozen_string_literal: true
require_relative '../../../spec_helper'
require(Rails.root.join('spec/controllers/integrations/service_bot/slack_installation_helper'))
require(Rails.root.join('components/ticket/spec/helpers/ticket/tickets_test_helper'))
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Ocs
  module Channel
    RSpec.describe TicketsController, type: :controller, v2_controller: true do
      routes { Ocs::Engine.routes }
      include(::Channel::Internal::AuthHelper)
      include(Ticket::TicketsTestHelper)
      include GroupHelper
      include(UsersTestHelper)
      include(SlackInstallationHelper)

      before do
        setup
        stub_private_api
        # actual email notification is not required, thus stubbing it as its making unnessary netwrok calls causing the specs to slow down.
        allow_any_instance_of(Itil::EmailNotification).to receive(:seed_many).and_return(false)
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
        @account.features.oncall_scheduling.create
        allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(installed_application))
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:oncall_ticket?).and_return(true))
      end
      it('valid incident acknowledge') do
        ticket = create_ticket({}, AgentGroup.first)
        params = { id: ticket.display_id, performed_by: @agent.id }
        put(:acknowledge, construct_params(params))
        assert_response(:ok)
        expect(@agent.id).to(eq(ticket.reload.acknowledged_by.id))
      end
      it('acknowledge already acknowledged unassigned incident') do
        test_agent = add_test_agent(@account)
        ticket = create_ticket({}, AgentGroup.first)
        ticket.acknowledged_by = test_agent
        ticket.save
        ticket.update!(responder_id: nil)
        params = { id: ticket.display_id, performed_by: @agent.id }
        put(:acknowledge, construct_params(params))
        expect(response).to have_http_status(:ok)
        expect(test_agent.id).to(eq(ticket.reload.acknowledged_by.id))
      end
      it('acknowledge already resolved incident') do
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:oncall_ticket?).and_return(true))
        ticket = create_ticket({ status: (::Ticket::ApiTicketConstants::RESOLVED) }, AgentGroup.first)
        params = { id: ticket.display_id, performed_by: @agent.id }
        put(:acknowledge, construct_params(params))
        assert_response(:bad_request)
      end
      it('valid incident resolve') do
        ticket = create_ticket({}, AgentGroup.first)
        params = { id: ticket.display_id, performed_by: @agent.id }
        put(:resolve, construct_params(params))

        assert_response(:ok)
        expect(::Ticket::ApiTicketConstants::RESOLVED).to(eq(ticket.reload.status))
      end
      it('acknowledge for invalid user') do
        invalid_agent_id = (User.last.id + 100)
        ticket = create_ticket({}, AgentGroup.first)
        params = { id: ticket.display_id, performed_by: invalid_agent_id }
        put(:acknowledge, construct_params(params))
        assert_response(:forbidden)
      end
      it('resolve for invalid user') do
        invalid_agent_id = (User.last.id + 100)
        ticket = create_ticket({}, AgentGroup.first)
        params = { id: ticket.display_id, performed_by: invalid_agent_id }
        put(:resolve, construct_params(params))
        assert_response(:forbidden)
      end
      it('acknowledge for invalid ticket') do
        invalid_display_id = (Helpdesk::Ticket.last.display_id + 100)
        params = { id: invalid_display_id, performed_by: @agent.id }
        put(:acknowledge, construct_params(params))
        assert_response(:not_found)
      end
      it('resolve for invalid ticket') do
        invalid_display_id = (Helpdesk::Ticket.last.display_id + 100)
        params = { id: invalid_display_id, performed_by: @agent.id }
        put(:resolve, construct_params(params))
        assert_response(:not_found)
      end
      it('acknowledge for spam ticket') do
        ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: AgentGroup.first.id)
        ticket.spam = true
        ticket.save
        params = { id: ticket.display_id, performed_by: @agent.id }
        put(:acknowledge, construct_params(params))
        assert_response(:bad_request)
      end
      it('resolve for spam ticket') do
        ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: AgentGroup.first.id)
        ticket.spam = true
        ticket.save
        params = { id: ticket.display_id, performed_by: @agent.id }
        put(:resolve, construct_params(params))
        assert_response(:not_found)
      end
      it('acknowledge for deleted ticket') do
        ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: AgentGroup.first.id)
        ticket.deleted = true
        ticket.save
        params = { id: ticket.display_id, performed_by: @agent.id }
        put(:acknowledge, construct_params(params))
        assert_response(:bad_request)
      end
      it('resolve for deleted ticket') do
        ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: AgentGroup.first.id)
        ticket.deleted = true
        ticket.save
        params = { id: ticket.display_id, performed_by: @agent.id }
        put(:resolve, construct_params(params))
        assert_response(:not_found)
      end
      it('round robin for non ocs ticket') do
        begin
          (allow_any_instance_of(Helpdesk::Ticket).to(receive(:oncall_ticket?).and_return(false))
           ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: AgentGroup.first.id)
           ticket.save
           params = { id: ticket.display_id }
           post(:assign_agent, construct_params(params))
           assert_response(:conflict))
        ensure

        end
      end
      it('round robin for ocs ticket') do
        group = create_group(@account)
        ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: group.id)
        ticket.save
        params = { id: ticket.display_id, group_id: ticket.group_id}
        post(:assign_agent, construct_params(params))
        assert_response(:ok)
      end

      it('round robin for deleted ticket') do
        group = create_group(@account)
        ticket = Helpdesk::Ticket.new(
          subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email,
          priority: 1, status: 2, group_id: group.id
        )
        ticket.deleted = true
        ticket.save
        params = { id: ticket.display_id, group_id: ticket.group_id}
        post(:assign_agent, construct_params(params))
        assert_response(:ok)
      end
      it('round robin for spam ticket') do
        group = create_group(@account)
        ticket = Helpdesk::Ticket.new(
          subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email,
          priority: 1, status: 2, group_id: group.id
        )
        ticket.spam = true
        ticket.save
        params = { id: ticket.display_id, group_id: ticket.group_id}
        post(:assign_agent, construct_params(params))
        assert_response(:ok)
      end
      it('round robin for error while save') do

        ticket = Helpdesk::Ticket.new(
          subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email,
          priority: 1, status: 2, group_id: Account.current.groups.first.id)
        ticket.save
        params = { id: ticket.display_id, group_id: ticket.group_id }
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:save).and_return(false))
        post(:assign_agent, construct_params(params))
        assert_response(500)
      end

      it 'raises conflict if agent_group does not matches to as that of the ticket' do
        ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: AgentGroup.first.id)
        ticket.save
        params = { id: ticket.display_id, group_id: Faker::Number.number(digits: 2)}
        post(:assign_agent, construct_params(params))
        assert_response(:conflict)
      end

      it 'does not execute round robin for ocs ticket if group_id is nil as fs does not expect ocs to hit it with nil id' do
        group = create_group(@account)
        ticket = Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: group.id)
        ticket.save
        params = { id: ticket.display_id, group_id: nil}
        post(:assign_agent, construct_params(params))
        assert_response(:conflict)
      end

      it 'does not assign round robin if an agent is already assigned' do
        group = create_group(@account)
        ticket = Helpdesk::Ticket.new(
          subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email,
          priority: 1, status: 2, group_id: group.id
        )
        ticket.responder = @account.users.first
        ticket.save
        params = { id: ticket.display_id, group_id: ticket.group_id }
        post(:assign_agent, construct_params(params))
        assert_response(:ok)
      end

      it 'enqueues intelligent assignment when group has IA enabled' do
        group = create_group(@account)
        group.update!(ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:intelligent_assignment])
        group.reload
        ticket = create_ticket({}, group)
        ticket.save!
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:itsm_irp_group_trigger?).and_return(true)
        allow(@account).to receive(:route_iq_enabled?).and_return(true)
        expect(Ticket::IntelligentAssignWorker).to receive(:perform_async).with(
          hash_including(ticket_id: ticket.display_id, system_action: true)
        )
        params = { id: ticket.display_id, group_id: ticket.group_id }
        post(:assign_agent, construct_params(params))
        assert_response(:ok)
      end

      it 'falls back to round robin when irp_group_trigger_enabled is false' do
        group = create_group(@account)
        group.update!(ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:intelligent_assignment])
        group.reload
        ticket = create_ticket({}, group)
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:itsm_irp_group_trigger?).and_return(false)
        allow(@account).to receive(:route_iq_enabled?).and_return(true)
        expect(Ticket::IntelligentAssignWorker).not_to receive(:perform_async)
        params = { id: ticket.display_id, group_id: ticket.group_id }
        post(:assign_agent, construct_params(params))
        assert_response(:ok)
      end

      it 'falls back to round robin when route_iq is disabled' do
        group = create_group(@account)
        group.update!(ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:intelligent_assignment])
        group.reload
        ticket = create_ticket({}, group)
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:itsm_irp_group_trigger?).and_return(true)
        allow(@account).to receive(:route_iq_enabled?).and_return(false)
        expect(Ticket::IntelligentAssignWorker).not_to receive(:perform_async)
        params = { id: ticket.display_id, group_id: ticket.group_id }
        post(:assign_agent, construct_params(params))
        assert_response(:ok)
      end

      it 'falls back to round robin when group does not have IA enabled' do
        group = create_group(@account)
        # Group has round_robin, not intelligent_assignment
        group.update!(ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin])
        group.reload
        ticket = create_ticket({}, group)
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:itsm_irp_group_trigger?).and_return(true)
        allow(@account).to receive(:route_iq_enabled?).and_return(true)
        expect(Ticket::IntelligentAssignWorker).not_to receive(:perform_async)
        params = { id: ticket.display_id, group_id: ticket.group_id }
        post(:assign_agent, construct_params(params))
        assert_response(:ok)
      end

      it('acknowledge for deleted agent') do
        test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id, deleted: true)
        ticket = create_ticket({}, AgentGroup.first)
        params = { id: ticket.display_id, performed_by: test_agent.id }
        put(:acknowledge, construct_params(params))
        assert_response(:forbidden)
      end

      it('resolve for deleted agent') do
        test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id, deleted: true)
        ticket = create_ticket({}, AgentGroup.first)
        params = { id: ticket.display_id, performed_by: test_agent.id }
        put(:resolve, construct_params(params))
        assert_response(:forbidden)
      end
      it('closure rules not applying on resolve') do
        begin
          Config.destroy_closure_rules_ticket!
          create_closure_rules
          test_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Supervisor').id)
          ticket = create_ticket({}, AgentGroup.first)
          params = { id: ticket.display_id, performed_by: test_agent.id }
          put(:resolve, construct_params(params))
          expect(ticket.valid?).to(eq(true))
          assert_response(:ok)
        ensure
          Config.closure_rules_ticket&.destroy
        end
      end
      it('workflow executed for acknowledge') do
        begin
          (feature = Account.current.features.workflow.create unless Account.current.features_included?(:workflow)
           Sidekiq::Testing.fake! do
             ticket = create_ticket({}, AgentGroup.first)
             Workflow::ProcessExecution.clear
             params = { id: ticket.display_id, performed_by: @agent.id }
             put(:acknowledge, construct_params(params))
             assert_response(:ok)
             assert_job_in_queue('workflow_trial', 'Workflow::ProcessExecution')
           end)
        ensure
          Account.current.features.workflow.destroy if feature
        end
      end
      it('workflow executed for resolve') do
        begin
          (feature = Account.current.features.workflow.create unless Account.current.features_included?(:workflow)
           Sidekiq::Testing.fake! do
             ticket = create_ticket({}, AgentGroup.first)
             Workflow::ProcessExecution.clear
             params = { id: ticket.display_id, performed_by: @agent.id }
             put(:resolve, construct_params(params))
             assert_response(:ok)
             assert_job_in_queue('workflow_trial', 'Workflow::ProcessExecution')
           end)
        ensure
          Account.current.features.workflow.destroy if feature
        end
      end
      it('notify slack without oncall scheduling feature') do
        @account.features.oncall_scheduling.destroy
        params = { id: 100, to: slack_notify_to }
        post(:notify_slack, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:forbidden)
        expect('The Oncall Scheduling feature(s) is/are not supported in your plan. Please upgrade your account to use it.').to(eq(response_data['message']))
      end
      it('notify slack with invalid ocs ticket') do
        ticket = create_ticket({}, AgentGroup.first)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:oncall_ticket?).and_return(false))
        params = { id: ticket.display_id, to: slack_notify_to }
        post(:notify_slack, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:conflict)
        expect("#{ticket.human_display_id} is not oncall_ticket").to(eq(response_data['message']))
      end
      it('notify slack without slack installed') do
        ticket = create_ticket({}, AgentGroup.first)
        allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(false))
        params = { id: ticket.display_id, to: slack_notify_to }
        post(:notify_slack, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:forbidden)
        expect('slack is not installed or enabled').to(eq(response_data['message']))
      end
      it('notify slack with invalid ticket') do
        params = { id: -1, to: slack_notify_to }
        post(:notify_slack, construct_params(params))
        assert_response(:not_found)
      end
      it('notify slack with invalid params') do
        ticket = create_ticket({}, AgentGroup.first)
        params = { id: ticket.display_id, to: slack_notify_to, test: 'test' }
        post(:notify_slack, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:bad_request)
        expect('field' => 'test', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field').to(eq(response_data['errors'][0]))
      end
      it('notify slack with slack installed') do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          ticket = create_ticket({}, AgentGroup.first)
          params = { id: ticket.display_id, to: slack_notify_to }
          post(:notify_slack, construct_params(params))
          assert_response(202)
          assert_job_in_queue('realtime_high', 'Ocs::ChannelNotificationWorker::TicketCreated')
        end
      end
      it('notify slack with test notification') do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          slack_notify = slack_notify_to
          params = { id: 100, to: slack_notify, notification_type: 'preview' }
          post(:notify_slack, construct_params(params))
          assert_response(202)
          assert_job_in_queue('realtime_high', 'Ocs::ChannelNotificationWorker::TicketCreated')

          # Verify the job was enqueued with correct parameters
          job = Sidekiq::Queues.jobs_by_queue['realtime_high'].detect { |i| i['class'].eql?('Ocs::ChannelNotificationWorker::TicketCreated') }
          expect(job['args'][0]['channel_type']).to eq('slack')
          expect(job['args'][0]['template']).to eq('ticket_created_notification')
          expect(job['args'][0]['notification_type']).to eq('preview')
          expect(job['args'][0]['ticket_display_id']).to eq('100')
          slack_notify_expected = job['args'][0]['notify_to'].each(&:symbolize_keys!)
          slack_notify_expected[0][:type] = slack_notify_expected[0][:type].to_sym
          expect(slack_notify_expected).to eq(slack_notify)
        end
      end
      it('notify slack test notification without slack installed') do
        allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(false))
        params = { id: 100, to: slack_notify_to, notification_type: 'preview' }
        post(:notify_slack, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:forbidden)
        expect('slack is not installed or enabled').to(eq(response_data['message']))
      end
      it('notify teams without oncall scheduling feature') do
        @account.features.oncall_scheduling.destroy
        params = { id: 100, to: ms_teams_notify_to }
        post(:notify_teams, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:forbidden)
        expect('The Oncall Scheduling feature(s) is/are not supported in your plan. Please upgrade your account to use it.').to(eq(response_data['message']))
      end
      it('notify teams with invalid ocs ticket') do
        ticket = create_ticket({}, AgentGroup.first)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:oncall_ticket?).and_return(false))
        params = { id: ticket.display_id, to: ms_teams_notify_to }
        post(:notify_teams, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:conflict)
        expect("#{ticket.human_display_id} is not oncall_ticket").to(eq(response_data['message']))
      end
      it('notify teams without teams installed') do
        ticket = create_ticket({}, AgentGroup.first)
        allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(false))
        params = { id: ticket.display_id, to: ms_teams_notify_to }
        post(:notify_teams, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:forbidden)
        expect('ms-teams is not installed or enabled').to(eq(response_data['message']))
      end
      it('notify teams with invalid ticket') do
        params = { id: -1, to: ms_teams_notify_to }
        post(:notify_teams, construct_params(params))
        assert_response(:not_found)
      end
      it('notify teams with invalid params') do
        ticket = create_ticket({}, AgentGroup.first)
        params = { id: ticket.display_id, to: ms_teams_notify_to, test: 'test' }
        post(:notify_teams, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:bad_request)
        expect('field' => 'test', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field').to(eq(response_data['errors'][0]))
      end
      it('notify teams with ms teams installed') do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          ticket = create_ticket({}, AgentGroup.first)
          params = { id: ticket.display_id, to: ms_teams_notify_to }
          post(:notify_teams, construct_params(params))
          assert_response(202)
          assert_job_in_queue('realtime_high', 'Ocs::ChannelNotificationWorker::TicketCreated')
        end
      end
      it('notify teams with test notification') do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          ms_teams_notify = ms_teams_notify_to
          params = { id: 100, to: ms_teams_notify, notification_type: 'preview' }
          post(:notify_teams, construct_params(params))
          assert_response(202)
          assert_job_in_queue('realtime_high', 'Ocs::ChannelNotificationWorker::TicketCreated')

          # Verify the job was enqueued with correct parameters
          job = Sidekiq::Queues.jobs_by_queue['realtime_high'].detect { |i| i['class'].eql?('Ocs::ChannelNotificationWorker::TicketCreated') }
          expect(job['args'][0]['channel_type']).to eq('ms_teams')
          expect(job['args'][0]['template']).to eq('ticket_created_notification_msteams')
          expect(job['args'][0]['notification_type']).to eq('preview')
          expect(job['args'][0]['ticket_display_id']).to eq('100')
          teams_notify_expected = job['args'][0]['notify_to'].each(&:symbolize_keys!)
          teams_notify_expected[0][:type] = teams_notify_expected[0][:type].to_sym
          expect(teams_notify_expected).to eq(ms_teams_notify)
        end
      end
      it('notify teams test notification without ms teams installed') do
        allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(false))
        params = { id: 100, to: ms_teams_notify_to, notification_type: 'preview' }
        post(:notify_teams, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:forbidden)
        expect('ms-teams is not installed or enabled').to(eq(response_data['message']))
      end
      it('process slack with invalid params') do
        ticket = create_ticket({}, AgentGroup.first)
        params = update_channel_params(ticket)
        put(:process_slack, construct_params(params.tap { |hsh| hsh[:test] = :test }))
        response_data = JSON.parse(response.body)
        assert_response(:bad_request)
        expect('field' => 'test', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field').to(eq(response_data['errors'][0]))
      end
      it('process slack with slack installed') do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          ticket = create_ticket({}, AgentGroup.first)
          params = update_channel_params(ticket)
          put(:process_slack, construct_params(params))
          assert_response(202)
          assert_job_in_queue('realtime_high', 'Ocs::ChannelNotificationWorker::TicketUpdated')
        end
      end
      it('process slack with test notification') do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          ticket = create_ticket({}, AgentGroup.first)
          params = update_channel_params(ticket).merge(notification_type: 'preview')
          put(:process_slack, construct_params(params))
          assert_response(202)
          assert_job_in_queue('realtime_high', 'Ocs::ChannelNotificationWorker::TicketUpdated')

          # Verify the job was enqueued with correct parameters
          job = Sidekiq::Queues.jobs_by_queue['realtime_high'].detect { |i| i['class'].eql?('Ocs::ChannelNotificationWorker::TicketUpdated') }
          expect(job['args'][0]['channel_type']).to eq('slack')
          expect(job['args'][0]['template']).to eq('ticket_updated_notification')
          expect(job['args'][0]['ticket_display_id']).to eq(ticket.display_id.to_s)
          expect(job['args'][0]['action_id']).to eq('acknowledge')
          expect(job['args'][0]['performer_id']).to eq(@agent.id)
          expect(job['args'][0]['performer_response_url']).to be_present
          expect(job['args'][0]['notify_to']).to be_present
        end
      end
      it('process slack test notification without slack installed') do
        allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(false))
        ticket = create_ticket({}, AgentGroup.first)
        params = update_channel_params(ticket).merge(notification_type: 'preview')
        put(:process_slack, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:forbidden)
        expect('slack is not installed or enabled').to(eq(response_data['message']))
      end
      it('process teams with invalid params') do
        ticket = create_ticket({}, AgentGroup.first)
        params = update_teams_params(ticket)
        put(:process_teams, construct_params(params.tap { |hsh| hsh[:test] = :test }))
        response_data = JSON.parse(response.body)
        assert_response(:bad_request)
        expect('field' => 'test', 'message' => 'Unexpected/invalid field in request', 'code' => 'invalid_field').to(eq(response_data['errors'][0]))
      end
      it('process teams with teams installed') do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          ticket = create_ticket({}, AgentGroup.first)
          params = update_teams_params(ticket)
          put(:process_teams, construct_params(params))
          assert_response(202)
          assert_job_in_queue('realtime_high', 'Ocs::ChannelNotificationWorker::TicketUpdated')
        end
      end
      it('process teams with test notification') do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          ticket = create_ticket({}, AgentGroup.first)
          params = update_teams_params(ticket).merge(notification_type: 'preview')
          put(:process_teams, construct_params(params))
          assert_response(202)
          assert_job_in_queue('realtime_high', 'Ocs::ChannelNotificationWorker::TicketUpdated')

          # Verify the job was enqueued with correct parameters
          job = Sidekiq::Queues.jobs_by_queue['realtime_high'].detect { |i| i['class'].eql?('Ocs::ChannelNotificationWorker::TicketUpdated') }
          expect(job['args'][0]['channel_type']).to eq('ms_teams')
          expect(job['args'][0]['template']).to eq('ticket_updated_notification_msteams')
          expect(job['args'][0]['ticket_display_id'].to_s).to eq(ticket.display_id.to_s)
          expect(job['args'][0]['action_id']).to eq('acknowledge')
          expect(job['args'][0]['performer_id']).to eq(@agent.id)
          expect(job['args'][0]['performer_action_reply_to_id']).to be_present
          expect(job['args'][0]['shift_name']).to be_present
          expect(job['args'][0]['action_response_code']).to be_present
          expect(job['args'][0]['already_escalated_user_name']).to be_present
        end
      end
      it('process teams test notification without teams installed') do
        allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(false))
        ticket = create_ticket({}, AgentGroup.first)
        params = update_teams_params(ticket).merge(notification_type: 'preview')
        put(:process_teams, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:forbidden)
        expect('ms-teams is not installed or enabled').to(eq(response_data['message']))
      end
      it('process teams validates teams installation') do
        allow_any_instance_of(Account).to(receive(:installed_app_data).and_return(false))
        ticket = create_ticket({}, AgentGroup.first)
        params = update_teams_params(ticket)
        put(:process_teams, construct_params(params))
        response_data = JSON.parse(response.body)
        assert_response(:forbidden)
        expect('ms-teams is not installed or enabled').to(eq(response_data['message']))
      end

      it('acknowledge already acknowledged and agent assigned incident') do
        test_agent = add_test_agent(@account, {first_name: 'testing3', last_name: 'lname',
                                               email: Faker::Internet.email,
                                               active: 1, role: 4,
                                               group_id: AgentGroup.first.id})
        ticket = create_ticket({responder_id: test_agent.id }, AgentGroup.first)
        ticket.acknowledged_by = test_agent
        ticket.save
        params = { id: ticket.display_id, performed_by: @agent.id }
        put(:acknowledge, construct_params(params))
        expect(response).to have_http_status(:bad_request)
        response_body = JSON.parse(response.body)
        expect(response_body['code']).to eq('already_acknowledged_and_assigned')
      end

      after do
        stub_public_api
        installed_application.destroy
        @account.features.oncall_scheduling.destroy
      end

      private

      def create_closure_rules
        @closure_rules = FactoryBot.build(:config, account_id: @account.id, config: ({ ticket: ({ incident: ({ closed: ([]), resolved: (['check_ticket_time_tracker']) }), service_request: ({ closed: ([]), resolved: ([]) }) }) }), config_type: ::Config::TYPES[:closure_rules_ticket], created_at: Time.zone.now.to_f, updated_at: Time.zone.now.to_f)
        @closure_rules.save
      end
      def slack_notify_to
        @account.agents.select('user_id').limit(3).map do |agent|
          { user_id: agent.user_id, notification_log_id: SecureRandom.hex, type: :agent }
        end
      end
      def ms_teams_notify_to
        @account.agents.select('user_id').limit(3).map do |agent|
          { user_id: agent.user_id, notification_log_id: SecureRandom.hex, type: :agent, shift_name: 'UK On Call Shift' }
        end
      end
      def update_teams_params(ticket)
        { id: ticket.display_id, action_id: :acknowledge, performed_by: @agent.id, performer_action_reply_to_id: Faker::Number.digit, shift_name: Faker::Name.name, action_response_code: Faker::Number.digit, already_escalated_user_name: Faker::Name.name }
      end
      def update_channel_params(ticket)
        { id: ticket.display_id, action_id: :acknowledge, performed_by: @agent.id, performer_response_url: 'https://hooks.slack.com/actions/HU1231/AS423243/Nlsx0hppbgSOUjR5JrFxzS7Q', notify_to: ([@agent.id]) }
      end
      def assert_job_in_queue(queue, worker)
        job = Sidekiq::Queues.jobs_by_queue[queue].detect { |i| i['class'].eql?(worker) }
        assert(job.present?)
      end
    end
  end
end
