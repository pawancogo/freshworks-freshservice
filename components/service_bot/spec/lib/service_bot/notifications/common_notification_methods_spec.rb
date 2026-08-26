# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Notifications::CommonNotificationMethods do
  include TicketHelper
  include UsersHelper
  include IntegrationsHelper

  describe '#multi_slack_workspace_notifications' do
      context 'when notification_supported is true' do
        it 'enqeues notification for first workspace' do
          user = create_dummy_customer
          ticket = create_ticket(requester_id: user.id)
          workspace_resource = double( Integrations::IntegratedResource,
            remote_integratable_id: 'FALLBACK_ID_1234',
            config_data: {
              workspace_name: 'TestWorkspace',
              channel_id: 12345,
              notifications: {
                ticket_status_change: true,
                ticket_reply: true,
                sr_approval: true,
                change_approval: true
              },
              virtual_agent: true
            }
          )
          integrated_resources_double = instance_double('ActiveRecord::Relation', find_by: nil, to_a: [workspace_resource])
          allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: 'FALLBACK_ID_1234').and_return(workspace_resource)
          workspace_service = instance_double(ServiceBot::Slack::WorkspacesService, workspaces: [workspace_resource])
          allow(ServiceBot::Slack::WorkspacesService).to receive(:new).with(params: { user_email: user.email }).and_return(workspace_service)
          slack_app = instance_double( Integrations::InstalledApplication, integrated_resources: integrated_resources_double )
          allow(Account.current).to receive(:slack_app).and_return(slack_app)
          options = {type: :requester_notification}
          allow(workspace_resource).to receive(:notification_configs).and_return(workspace_resource.config_data[:notifications].with_indifferent_access)
          allow(workspace_resource).to receive(:notification_supported?).with(options: options, config_name: :ticket_status_change).and_return(true)
          Sidekiq::Testing.fake! do
            ticket.multi_slack_workspace_notifications(config_name: :ticket_status_change, notify_to: user, options: options)
          end
          expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(1)
        end

        it 'doesnt enqeues notification when workspace is nil' do
          user = create_dummy_customer
          ticket = create_ticket(requester_id: user.id)
          integrated_resources_double = instance_double('ActiveRecord::Relation', find_by: nil, to_a: [])
          allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: nil).and_return(nil)
          workspace_service = instance_double(ServiceBot::Slack::WorkspacesService, workspaces: [])
          allow(ServiceBot::Slack::WorkspacesService).to receive(:new).with(params: { user_email: user.email }).and_return(workspace_service)
          slack_app = instance_double( Integrations::InstalledApplication, integrated_resources: integrated_resources_double )
          allow(Account.current).to receive(:slack_app).and_return(slack_app)
          options = {type: :requester_notification}
          Sidekiq::Testing.fake! do
            ticket.multi_slack_workspace_notifications(config_name: :ticket_status_change, notify_to: user, options: options)
          end
          expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(0)
        end

        context 'when ACCOUNT MODE is MSP', account_mode: :msp do
          let(:user) { add_new_user(@account, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}) }
          let(:ticket) { create_ticket(requester_id: user.id) }
          let(:options) { {type: :requester_notification} }
          let(:workspace_resource) do
            double(Integrations::IntegratedResource, remote_integratable_id: 'FALLBACK_ID_1234', config_data: { workspace_name: 'TestWorkspace', channel_id: 12345,
                notifications: { ticket_status_change: true, ticket_reply: true, sr_approval: true, change_approval: true }, virtual_agent: true })
          end
          let(:integrated_resources_double) { instance_double('ActiveRecord::Relation', find_by: nil, to_a: [workspace_resource]) }
          let(:workspace_service) { instance_double(ServiceBot::Slack::WorkspacesService, workspaces: [workspace_resource]) }
          let(:slack_app) { instance_double(Integrations::InstalledApplication, integrated_resources: integrated_resources_double) }
          let(:agent) { add_new_user(@account, {workspace_id: Client::MSP_CLIENT_DISPLAY_ID}) }
          let(:agent_ticket) { create_ticket(requester_id: agent.id) }

          before do
            allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: 'FALLBACK_ID_1234').and_return(workspace_resource)
            allow(Account.current).to receive(:slack_app).and_return(slack_app)
            allow(workspace_resource).to receive(:notification_configs).and_return(workspace_resource.config_data[:notifications].with_indifferent_access)
            allow(workspace_resource).to receive(:notification_supported?).with(options: options, config_name: :ticket_status_change).and_return(true)
          end

          context 'notification skip case' do
            it 'returns early without processing notification when user is a requester in different workspace' do
              allow(ServiceBot::Slack::WorkspacesService).to receive(:new).with(params: { user_email: user.email }).and_return(workspace_service)
              Sidekiq::Testing.fake! do
                ticket.multi_slack_workspace_notifications(config_name: :ticket_status_change, notify_to: user, options: options)
              end
              expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(0)
            end

            it 'should process the notification when user is an agent in msp client and installation is present' do
              allow(ServiceBot::Slack::WorkspacesService).to receive(:new).with(params: { user_email: agent.email }).and_return(workspace_service)
              Sidekiq::Testing.fake! do
                agent_ticket.multi_slack_workspace_notifications(config_name: :ticket_status_change, notify_to: agent, options: options)
              end
              expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(1)
            end

            it 'should not process the notification when user is in msp client but installation is absent' do
              allow(workspace_resource).to receive(:notification_supported?).with(options: options, config_name: :ticket_status_change).and_return(false)
              allow(ServiceBot::Slack::WorkspacesService).to receive(:new).with(params: { user_email: agent.email }).and_return(workspace_service)
              Sidekiq::Testing.fake! do
                agent_ticket.multi_slack_workspace_notifications(config_name: :ticket_status_change, notify_to: agent, options: options)
              end
              expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(0)
            end
          end
        end
      end

      context 'when notification_supported is false' do
        it 'doesnt enqeues notification for that workspace' do
          user = create_dummy_customer
          ticket = create_ticket(requester_id: user.id)
          workspace_resource = double( Integrations::IntegratedResource,
            remote_integratable_id: 'FALLBACK_ID_1234',
            config_data: {
              workspace_name: 'TestWorkspace',
              channel_id: 12345,
              notifications: {
                ticket_status_change: true,
                ticket_reply: true,
                sr_approval: true,
                change_approval: true
              },
              virtual_agent: true
            }
          )
          integrated_resources_double = instance_double('ActiveRecord::Relation', find_by: nil, to_a: [workspace_resource])
          allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: 'FALLBACK_ID_1234').and_return(workspace_resource)
          workspace_service = instance_double(ServiceBot::Slack::WorkspacesService, workspaces: [workspace_resource])
          allow(ServiceBot::Slack::WorkspacesService).to receive(:new).with(params: { user_email: user.email }).and_return(workspace_service)
          slack_app = instance_double( Integrations::InstalledApplication, integrated_resources: integrated_resources_double )
          allow(Account.current).to receive(:slack_app).and_return(slack_app)
          options = {type: :requester_notification}
          allow(workspace_resource).to receive(:notification_configs).and_return(workspace_resource.config_data[:notifications].with_indifferent_access)
          allow(workspace_resource).to receive(:notification_supported?).with(options: options, config_name: :ticket_status_change).and_return(false)
          Sidekiq::Testing.fake! do
            ticket.multi_slack_workspace_notifications(config_name: :ticket_status_change, notify_to: user, options: options)
          end
          expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(0)
        end
      end

    context '#fallback_workspace_id' do
      before do
        workspace_service = instance_double(ServiceBot::Slack::WorkspacesService, workspaces: [])
        allow(ServiceBot::Slack::WorkspacesService).to receive(:new).and_return(workspace_service)
      end

      context 'when user is nil' do
        it 'does not raise an error' do
          user = create_dummy_customer
          ticket = create_ticket(requester_id: user.id)
          expect { ticket.fallback_workspace_id(nil) }.not_to raise_error
        end
      end
      context 'when user is present' do
        it 'does not raise an error' do
          user = create_dummy_customer
          ticket = create_ticket(requester_id: user.id)
          expect { ticket.fallback_workspace_id(user) }.not_to raise_error
        end
      end
    end
  end

  describe '#run_through_channels - MSTeams MSP Single Tenancy' do
    context 'when multi_msteams_tenant is enabled (single tenancy)' do
      context 'when ACCOUNT MODE is MSP', account_mode: :msp do
        let(:user) { add_new_user(@account, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}) }
        let(:ticket) { create_ticket(requester_id: user.id) }
        let(:agent) { add_new_user(@account, {workspace_id: Client::MSP_CLIENT_DISPLAY_ID}) }
        let(:agent_ticket) { create_ticket(requester_id: agent.id) }
        let(:options) { {type: :requester_notification} }
        let(:config_name) { :ticket_status_change }
        let(:msteams_configs) do
          {
            inputs: {
              'msteams_setup_completed' => true, 'agent_updated' => true, 'reply_added' => true, 'note_added' => true,
              'status_or_priority_changed' => true, 'group_updated' => true, 'service_request' => true,
              'agent_change_approval' => true, 'requester_ticket_reply_added' => true, 'requester_ticket_resolved' => true,
              'requester_service_request_approval' => true, 'requester_change_approval' => true, 'ml_suggestions' => true,
              'version' => 'V7', 'testing_mode' => true, 'testing_group' => { 'start_date' => '2025-10-10 09:59:40.052633434 Z', 'channel_id' => '7839866231326631553' },
              'mandate_business_rules' => false
            }
          }.with_indifferent_access
        end
        let(:tenant_resource) do
          double( Integrations::IntegratedResource, remote_integratable_id: 'FALLBACK_ID_1234', config_data: msteams_configs)
        end
        let(:msteams_app) do
          instance_double( Integrations::InstalledApplication, integrated_resources: integrated_resources_double )
        end
        let(:integrated_resources_double) do
          instance_double('ActiveRecord::Relation', find_by: nil, to_a: [tenant_resource])
        end
        let(:tenant_service) do
          instance_double(ServiceBot::Msteams::TenantService, tenants: [tenant_resource])
        end

        before do
          allow(VirtualAgentConfig).to receive(:supported?).and_return(true)
          allow_any_instance_of(Account).to receive(:msteams_v2_account?).and_return(true)
          allow(ServiceBot::Msteams::TenantResource).to receive(:new).with(tenant_id: 'FALLBACK_ID_1234').and_return(tenant_resource)
          allow(Account.current).to receive(:msteams_app).and_return(msteams_app)
          options = { type: :requester_notification }
          allow(tenant_resource).to receive(:notification_configs).and_return(tenant_resource.config_data[:inputs].with_indifferent_access)
          allow(tenant_resource).to receive(:notification_supported?).with(options: options, config_name: :ticket_status_change).and_return(true)
          allow_any_instance_of(ServiceBot::Slack::WorkspacesService).to receive(:workspaces).and_return([])
        end

        context 'notification skip scenarios' do
          it 'returns early without processing notification when user is in different workspace' do
            allow(ServiceBot::Msteams::TenantService).to receive(:new).with(params: { user_email: user.email }).and_return(tenant_service)
            Sidekiq::Testing.fake! do
              ticket.run_through_channels(config_name: config_name, notify_to: user, options: options)
            end
            expect(ServiceBot::NotificationsWorker.jobs.count).to eq(0)
          end
        end

        context 'notification send scenarios' do
          it 'processes the notification when user is in msp client and msteams installation is present' do
            allow(ServiceBot::Msteams::TenantService).to receive(:new).with(params: { user_email: agent.email }).and_return(tenant_service)
            Sidekiq::Testing.fake! do
              agent_ticket.run_through_channels(config_name: config_name, notify_to: agent, options: options)
            end
            expect(ServiceBot::NotificationsWorker.jobs.count).to eq(1)
          end
        end

        context 'multiple users with same display name' do
          it 'sends notification only to user with matching email in MSP_CLIENT workspace' do
            user1 = add_new_user(@account, {workspace_id: Client::MSP_CLIENT_DISPLAY_ID, email: Faker::Internet.email, name: Faker::Name.name})
            user2 = add_new_user(@account, {workspace_id: 5, email: Faker::Internet.email, name: Faker::Name.name})
            ticket1, ticket2 = create_ticket(requester_id: user1.id), create_ticket(requester_id: user2.id)
            Sidekiq::Testing.fake! do
              allow(ServiceBot::Msteams::TenantService).to receive(:new).with(params: { user_email: user1.email }).and_return(tenant_service)
              ticket1.run_through_channels(config_name: config_name, notify_to: user1, options: options)
              allow(ServiceBot::Msteams::TenantService).to receive(:new).with(params: { user_email: user2.email }).and_return(tenant_service)
              ticket2.run_through_channels(config_name: config_name, notify_to: user2, options: options)
            end
            expect(ServiceBot::NotificationsWorker.jobs.count).to eq(1)
          end
        end
      end
    end
  end

  describe '#multi_msteams_tenant_notifications' do
    let(:user) { add_new_user(@account, {workspace_id: Client::MSP_CLIENT_DISPLAY_ID}) }
    let(:ticket) { create_ticket(requester_id: user.id) }
    let(:tenant_id) { 'c12f95bc-0e41-4484-8c72-cc51098e9730' }
    let(:options) { { type: :requester_notification } }
    let(:config_name) { :ticket_status_change }

    before(:each) do
      @account.make_current
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::IntegratedResource).to receive(:marketplace_app_create).and_return(:true)
    end
    let!(:installed_app) do
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams'})
    end

    context 'when multi_msteams_tenant is enabled and tenant is found' do
      let(:tenant_service) { instance_double(ServiceBot::Msteams::TenantService, tenants: [integrated_resource]) }

      before do
        allow(ServiceBot::Msteams::TenantService).to receive(:new).with(params: { user_email: user.email }).and_return(tenant_service)
      end

      context 'when notification is supported' do
        let!(:integrated_resource) do
          create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, requester_ticket_resolved: true, tenant_id: tenant_id } } })
        end

        it 'enqueues notification' do
          Sidekiq::Testing.fake! do
            ticket.multi_msteams_tenant_notifications(config_name: config_name, notify_to: user, options: options)
          end
          expect(ServiceBot::NotificationsWorker.jobs.count).to eq(1)
          expect(ServiceBot::NotificationsWorker.jobs.first['args'].first['options']['workspace_id']).to eq(tenant_id)
        end
      end

      context 'when notification is not supported' do
        let!(:integrated_resource) do
          create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: tenant_id, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: { msteams_setup_completed: true, requester_ticket_resolved: false, tenant_id: tenant_id } } })
        end

        it 'does not enqueue notification' do
          Sidekiq::Testing.fake! do
            ticket.multi_msteams_tenant_notifications(config_name: config_name, notify_to: user, options: options)
          end
          expect(ServiceBot::NotificationsWorker.jobs.count).to eq(0)
        end
      end
    end

    context 'when notify_to is nil' do
      before do
      end

      it 'does not raise error when notify_to is nil' do
        tenant_service = instance_double(ServiceBot::Msteams::TenantService, tenants: [])
        allow(ServiceBot::Msteams::TenantService).to receive(:new).with(params: { user_email: nil }).and_return(tenant_service)
        Sidekiq::Testing.fake! do
          expect do
            ticket.multi_msteams_tenant_notifications(config_name: config_name, notify_to: nil, options: options)
          end.not_to raise_error
        end
        expect(ServiceBot::NotificationsWorker.jobs.count).to eq(0)
      end
    end

    context 'when tenant is nil' do
      before do
      end

      it 'does not enqueue notification when no bot is found for the user' do
        tenant_service = instance_double(ServiceBot::Msteams::TenantService, tenants: [])
        allow(ServiceBot::Msteams::TenantService).to receive(:new).with(params: { user_email: user.email }).and_return(tenant_service)
        Sidekiq::Testing.fake! do
          ticket.multi_msteams_tenant_notifications(config_name: config_name, notify_to: user, options: options)
        end
        expect(ServiceBot::NotificationsWorker.jobs.count).to eq(0)
      end
    end

    context 'when tenant_id is nil' do
      let!(:integrated_resource) do
        create_integrated_resource({ installed_application_id: installed_app.id, remote_integratable_id: nil, local_integratable_id: 1, local_integratable_type: 'MSTEAMS', account_id: @account.id, config_data: { inputs: {} } })
      end
      let(:tenant_service) { instance_double(ServiceBot::Msteams::TenantService, tenants: [integrated_resource]) }
      before do
      end

      it 'does not enqueue notification when tenant_id is nil' do
        allow(ServiceBot::Msteams::TenantService).to receive(:new).with(params: { user_email: user.email }).and_return(tenant_service)
        Sidekiq::Testing.fake! do
          ticket.multi_msteams_tenant_notifications(config_name: config_name, notify_to: user, options: options)
        end
        expect(ServiceBot::NotificationsWorker.jobs.count).to eq(0)
      end
    end
  end

  describe '#handle_gchat_notification' do
    let(:user) { create_dummy_customer }
    let(:ticket) { create_ticket(requester_id: user.id) }
    let(:options) { { type: :requester_notification } }
    let(:gchat_configs) do
      {
        'virtual_agent' => true,
        'notifications' => {
          'ticket_status_change' => true,
          'ticket_reply' => true,
          'ticket_confirmation' => true,
          'ticket_survey' => true,
          'sr_approval' => true,
          'change_approval' => true
        }
      }
    end
    let(:gchat_app) { instance_double(Integrations::InstalledApplication, configs: gchat_configs) }

    before do
      allow(ticket).to receive(:handle_msteams_notification)
      allow(ticket).to receive(:handle_slack_notification)
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat_app)
    end

    it 'enqueues ServiceBotNotificationsWorker for supported gchat notification' do
      Sidekiq::Testing.fake! do
        ticket.handle_gchat_notification(config_name: :ticket_status_change, notify_to: user, options: options)
      end
      expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(1)
      job_args = ServiceBot::ServiceBotNotificationsWorker.jobs.last['args'].first
      expect(job_args['channel_type'].to_s).to eq('service_bot_gchat')
      expect(job_args['config_name'].to_s).to eq('ticket_status_change')
    end

    it 'does not enqueue when gchat is not installed' do
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)
      Sidekiq::Testing.fake! do
        ticket.handle_gchat_notification(config_name: :ticket_status_change, notify_to: user, options: options)
      end
      expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(0)
    end
  end

  describe '#run_through_channels with unhandled channel' do
    it 'handles case when CHANNELS includes an unhandled channel' do
      user = create_dummy_customer
      ticket = create_ticket(requester_id: user.id)
      options = {type: :requester_notification}
      # Stub CHANNELS to include an unhandled channel
      stub_const('ServiceBot::Notifications::CommonNotificationMethods::CHANNELS', [:msteams, :service_bot_slack, :unhandled_channel])
      # Mock the handled channels to avoid actual execution
      allow(ticket).to receive(:handle_msteams_notification)
      allow(ticket).to receive(:handle_slack_notification)
      # Should not raise error when encountering unhandled channel
      expect do
        ticket.run_through_channels(config_name: :ticket_status_change, notify_to: user, options: options)
      end.not_to raise_error
      expect(ticket).to have_received(:handle_msteams_notification).once
      expect(ticket).to have_received(:handle_slack_notification).once
    end
  end

  describe 'CHANNELS constant' do
    it 'includes :service_bot_gchat' do
      expect(described_class::CHANNELS).to include(:service_bot_gchat)
    end

    it 'is frozen' do
      expect(described_class::CHANNELS).to be_frozen
    end
  end

  describe '#run_through_channels - Gchat branch' do
    let(:user) { create_dummy_customer }
    let(:ticket) { create_ticket(requester_id: user.id) }
    let(:options) { { type: :requester_notification } }

    before do
      allow(ticket).to receive(:handle_msteams_notification)
      allow(ticket).to receive(:handle_slack_notification)
    end

    it 'dispatches to handle_gchat_notification for service_bot_gchat channel' do
      allow(ticket).to receive(:handle_gchat_notification)
      ticket.run_through_channels(config_name: :ticket_status_change, notify_to: user, options: options)
      expect(ticket).to have_received(:handle_gchat_notification).with(
        config_name: :ticket_status_change,
        notify_to: user,
        options: options
      ).once
    end

    it 'enqueues gchat notification when supported' do
      gchat_app = instance_double(Integrations::InstalledApplication, configs: {
        'virtual_agent' => true,
        'notifications' => { 'ticket_status_change' => true }
      })
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(gchat_app)

      Sidekiq::Testing.fake! do
        ticket.run_through_channels(config_name: :ticket_status_change, notify_to: user, options: options)
      end
      gchat_jobs = ServiceBot::ServiceBotNotificationsWorker.jobs.select do |j|
        j['args'].first['channel_type'].to_s == 'service_bot_gchat'
      end
      expect(gchat_jobs.count).to eq(1)
    end

    it 'does not enqueue gchat notification when not supported' do
      allow(Account.current).to receive(:installed_app_data).with(:service_bot_gchat).and_return(nil)

      Sidekiq::Testing.fake! do
        ticket.run_through_channels(config_name: :ticket_status_change, notify_to: user, options: options)
      end
      gchat_jobs = ServiceBot::ServiceBotNotificationsWorker.jobs.select do |j|
        j['args'].first['channel_type'].to_s == 'service_bot_gchat'
      end
      expect(gchat_jobs.count).to eq(0)
    end
  end

  describe '#notification_supported? with gchat channel' do
    let(:user) { create_dummy_customer }
    let(:ticket) { create_ticket(requester_id: user.id) }
    let(:options) { { type: :requester_notification } }

    it 'delegates to VirtualAgentConfig.supported? with service_bot_gchat channel' do
      expect(VirtualAgentConfig).to receive(:supported?).with(
        channel: :service_bot_gchat,
        config_type: :notifications,
        user: user,
        config_name: :ticket_status_change,
        options: options
      ).and_return(true)

      result = ticket.notification_supported?(
        channel: :service_bot_gchat,
        config_name: :ticket_status_change,
        notify_to: user,
        options: options
      )
      expect(result).to be true
    end

    it 'returns false when VirtualAgentConfig says not supported' do
      expect(VirtualAgentConfig).to receive(:supported?).with(
        channel: :service_bot_gchat,
        config_type: :notifications,
        user: user,
        config_name: :ticket_reply,
        options: options
      ).and_return(false)

      result = ticket.notification_supported?(
        channel: :service_bot_gchat,
        config_name: :ticket_reply,
        notify_to: user,
        options: options
      )
      expect(result).to be false
    end
  end

  describe '#enqueue_job with gchat channel' do
    let(:user) { create_dummy_customer }
    let(:ticket) { create_ticket(requester_id: user.id) }

    it 'calls notify_gchat when channel is :service_bot_gchat' do
      job_input = { config_name: :ticket_status_change, notify_to: user, options: {}, workspace_id: nil }
      allow(ticket).to receive(:notify_gchat)

      ticket.enqueue_job(channel: :service_bot_gchat, job_input: job_input, options: {})
      expect(ticket).to have_received(:notify_gchat).with(hash_including(config_name: :ticket_status_change))
    end

    it 'does not call notify_slack or notify_ms_teams for gchat channel' do
      job_input = { config_name: :ticket_status_change, notify_to: user, options: {}, workspace_id: nil }
      allow(ticket).to receive(:notify_gchat)
      allow(ticket).to receive(:notify_slack)
      allow(ticket).to receive(:notify_ms_teams)

      ticket.enqueue_job(channel: :service_bot_gchat, job_input: job_input, options: {})
      expect(ticket).not_to have_received(:notify_slack)
      expect(ticket).not_to have_received(:notify_ms_teams)
    end
  end

  describe '#notify_gchat' do
    let(:user) { create_dummy_customer }
    let(:ticket) { create_ticket(requester_id: user.id) }

    it 'enqueues ServiceBotNotificationsWorker with service_bot_gchat channel_type' do
      job_input = {
        config_name: :ticket_status_change,
        notify_to: user,
        options: { doer_id: nil },
        workspace_id: nil
      }

      Sidekiq::Testing.fake! do
        ticket.notify_gchat(job_input)
      end
      expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(1)
      job_args = ServiceBot::ServiceBotNotificationsWorker.jobs.last['args'].first
      expect(job_args['channel_type'].to_s).to eq('service_bot_gchat')
      expect(job_args['object_id']).to eq(ticket.id)
    end
  end

  describe '#model_changed?' do
    let(:user) { create_dummy_customer }
    let(:ticket) { create_ticket(requester_id: user.id) }

    it 'returns true when model_changes contains the key' do
      ticket.instance_variable_set(:@model_changes, { status: [2, 3] })
      expect(ticket.model_changed?(:status)).to be true
    end

    it 'returns false when model_changes does not contain the key' do
      ticket.instance_variable_set(:@model_changes, { status: [2, 3] })
      expect(ticket.model_changed?(:priority)).to be false
    end

    it 'returns falsey when model_changes is nil' do
      ticket.instance_variable_set(:@model_changes, nil)
      expect(ticket.model_changed?(:status)).to be_falsey
    end
  end
end
