# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/ocs/channel_helper'
require_relative '../../../helpers/ocs/slack_helper'
require_relative '../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::ChannelNotificationWorker::TicketUpdated, type: :worker do
  include TicketHelper
  include Ocs::ChannelHelper
  include Ocs::TeamsHelper
  include Ocs::SlackHelper
  include GroupHelper

  describe 'actions in queue' do
    it { is_expected.to be_processed_in :freshchannel_message }
    it { is_expected.to be_retryable 1 }

    it 'should enqueue TicketUpdated successfully' do
      Sidekiq::Worker.clear_all
      SidekiqWorker.enqueue(described_class, ticket_updated_params(oncall_ticket: oncall_ticket ))
      job = Sidekiq::Queues.jobs_by_queue['realtime_high'].detect { |i| i['class'].eql?(described_class.to_s) }
      expect(job).to be_present
    end
  end

  describe 'processing for ticket update' do
    let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
    let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
    let(:update_params_teams) { ticket_updated_params_teams(action_id: 'acknowledge', oncall_ticket: ocs_ticket) }
    let(:update_params_slack) { ticket_updated_params_slack(action_id: 'acknowledge', oncall_ticket: ocs_ticket) }
    let(:update_params) { ticket_updated_params(action_id: 'acknowledge', oncall_ticket: ocs_ticket).merge({ template: 'ticket_updated_notification' }) }

    context 'for slack' do
      before do
        expect_any_instance_of(Ocs::Slack::DmScope::ResponseHandler).to receive(:call).at_least(:once).and_return(true)
      end

      it 'should post ticket updated message successfully to specified users' do
        expect(described_class.new.perform(update_params_slack)).to be_truthy
      end

      it 'should post ticket updated message successfully to specified users if channel type not mentioned' do
        expect(described_class.new.perform(update_params)).to be_truthy
      end
    end

    context 'for ms_teams' do
      before do
        expect_any_instance_of(Ocs::MsTeams::DmScope::ResponseHandler).to receive(:call).once.and_return(true)
      end

      it 'should post ticket updated message successfully to specified users' do
        expect(described_class.new.perform(update_params_teams)).to be_truthy
      end
    end

    context 'for test_notification' do
      context 'slack test notification' do
        let(:params) do
          {
            ticket_display_id: '0',
            notify_to: [{
                          'user_id' => @agent.id,
                          'notification_log_id' => 'ocs_freshcodered:tnl:960004295:163454:1754848516544:5add13f2-8f24-4bc0-b188-88a2b9f82577',
                          'type' => 'agent',
                          'shift_name' => 'sampleShiftName'
                        }],
            template: 'ticket_updated_notification',
            action_id: 'escalate',
            performer_id: @agent.id,
            performer_response_url: 'response_url',
            channel_type: 'slack',
            notification_type: 'preview',
            current_user_id: @agent.id }
        end

        before do
          service_bot_slack_stub = double('ServiceBot', configs: { 'inputs' => { 'channel_id' => 'TEST_CHANNEL_ID' } })
          allow(Account.current).to receive(:installed_app_data)
                                      .with(:service_bot_slack)
                                      .and_return(service_bot_slack_stub)
          allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([service_bot_slack_stub])
        end

        it 'should call slack_preview when notification_type is test and channel_type is slack' do
          allow(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:call).once.and_return(true)
          expect(described_class.new.perform(params)).to be_truthy
        end

        it 'should default to slack_preview when notification_type is test and channel_type is blank' do
          allow(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:call).once.and_return(true)
          args = params.merge({ channel_type: nil })
          expect(described_class.new.perform(args)).to be_truthy
        end

        it 'should not call slack_preview when notification_type is blank' do
          allow(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:call).once.and_return(true)
          args = params.merge({ notification_type: nil })
          worker = described_class.new
          expect(worker).to receive(:slack).with(args).once
          expect(worker).not_to receive(:slack_preview)
          worker.perform(args)
        end

        it 'should not call slack_preview when notification_type is empty string' do
          allow(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:call).once.and_return(true)
          args = params.merge({ notification_type: '' })
          worker = described_class.new
          expect(worker).to receive(:slack).with(args).once
          expect(worker).not_to receive(:slack_preview)
          worker.perform(args)
        end

        it 'should call slack_preview when notification_type is test when ticket is escalated' do
          # Ensure User.current exists for ms_teams test update flow
          test_user = @agent || Account.current.users.first
          allow(User).to receive(:current).and_return(test_user)

          worker = described_class.new
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_call_original
          allow_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder)
            .to receive(:ticket_updated_params).and_call_original { |obj| puts "called on #{obj.object_id}" }
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:update_channel_hook).once.and_call_original
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).not_to receive(:valid_ocs_ticket?)
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).not_to receive(:ticket)
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:call).once.and_call_original
          expect(worker).to receive(:slack_preview).with(params).once.and_call_original
          worker.perform(params)
        end

        it 'should call slack_preview when notification_type is test when ticket is acknowledged' do
          # Ensure User.current exists for ms_teams test update flow
          args = params.merge({ action_id: 'acknowledge' })
          test_user = @agent || Account.current.users.first
          allow(User).to receive(:current).and_return(test_user)

          worker = described_class.new
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_call_original
          allow_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder)
            .to receive(:ticket_updated_params).and_call_original { |obj| puts "called on #{obj.object_id}" }
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:update_channel_hook).once.and_call_original
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).not_to receive(:valid_ocs_ticket?)
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).not_to receive(:ticket)
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:call).once.and_call_original
          expect(worker).to receive(:slack_preview).with(args).once.and_call_original
          worker.perform(args)
        end

        it 'should call slack_preview when notification_type is test when ticket is acknowledged' do
          # Ensure User.current exists for ms_teams test update flow
          args = params.merge({ action_id: 'resolve' })
          test_user = @agent || Account.current.users.first
          allow(User).to receive(:current).and_return(test_user)

          worker = described_class.new
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_call_original
          allow_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder)
            .to receive(:ticket_updated_params).and_call_original { |obj| puts "called on #{obj.object_id}" }
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:update_channel_hook).once.and_call_original
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).not_to receive(:valid_ocs_ticket?)
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).not_to receive(:ticket)
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:call).once.and_call_original
          expect(worker).to receive(:slack_preview).with(args).once.and_call_original
          worker.perform(args)
        end

        it 'should call slack_preview when notification_type is test when ticket is acknowledged with action response' do
          # Ensure User.current exists for ms_teams test update flow
          args = params.merge({ action_id: 'resolve', action_response_code: 4000 })
          test_user = @agent || Account.current.users.first
          allow(User).to receive(:current).and_return(test_user)

          worker = described_class.new
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_call_original
          allow_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder)
            .to receive(:ticket_updated_params).and_call_original { |obj| puts "called on #{obj.object_id}" }
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:update_channel_hook).once.and_call_original
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).not_to receive(:valid_ocs_ticket?)
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).not_to receive(:ticket)
          expect_any_instance_of(Ocs::Slack::DmScopePreview::ResponseHandler).to receive(:call).once.and_call_original
          expect(worker).to receive(:slack_preview).with(args).once.and_call_original
          worker.perform(args)
        end
      end

      context 'ms_teams test notification' do
        let(:params) do
          {
            ticket_display_id: '0',
            notify_to: nil,
            template: 'ticket_updated_notification_msteams',
            action_id: 'escalate',
            performer_id: @agent.id,
            performer_response_url: nil,
            channel_type: 'ms_teams',
            notification_type: 'preview',
            shift_name: 'xyz',
            current_user_id: @agent.id,
            user_email: @agent.email
          }
        end

        before do
          allow(Account.current).to receive(:installed_app_data).with(:msteams).and_return(double('ServiceBot', configs: { 'inputs' => { 'channel_id' => 'TEST_TEAMS_CHANNEL' } }))
        end

        it 'should call ms_teams_preview when notification_type is test and channel_type is ms_teams' do
          args = params.merge({ notification_type: 'preview' })
          allow(Ocs::MsTeams::DmScopePreview::ResponseHandler).to receive(:call).once.and_return(true)
          expect(described_class.new.perform(args)).to be_truthy
        end

        it 'should not call ms_teams_preview when notification_type is blank' do
          args = params.merge({ notification_type: nil })
          allow(Ocs::MsTeams::DmScopePreview::ResponseHandler).to receive(:call).once.and_return(true)
          worker = described_class.new
          expect(worker).to receive(:ms_teams).with(args).and_return(true)
          expect(worker).not_to receive(:ms_teams_preview)
          worker.perform(args)
        end

        it 'should not call ms_teams_preview when notification_type is empty string' do
          args = params.merge({ notification_type: '' })
          worker = described_class.new
          allow(Ocs::MsTeams::DmScopePreview::ResponseHandler).to receive(:call).once.and_return(true)
          expect(worker).to receive(:ms_teams).with(args).and_return(true)
          expect(worker).not_to receive(:ms_teams_preview)
          worker.perform(args)
        end

        it 'should call ms_teams_preview when notification_type is test when ticket is escalated' do
          # Ensure User.current exists for ms_teams test update flow
          test_user = @agent || Account.current.users.first
          allow(User).to receive(:current).and_return(test_user)

          worker = described_class.new
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_call_original
          allow_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder)
            .to receive(:ticket_updated_params).and_call_original { |obj| puts "called on #{obj.object_id}" }
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).to receive(:update_channel_hook).once.and_call_original
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).not_to receive(:valid_ocs_ticket?)
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).not_to receive(:ticket)
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).to receive(:call).once.and_call_original
          expect(worker).to receive(:ms_teams_preview).with(params).once.and_call_original
          worker.perform(params)
        end

        it 'should call ms_teams_preview when notification_type is test when ticket is acknowledged' do
          # Ensure User.current exists for ms_teams test update flow
          args = params.merge({ action_id: 'acknowledge' })
          test_user = @agent || Account.current.users.first
          allow(User).to receive(:current).and_return(test_user)

          worker = described_class.new
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_call_original
          allow_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder)
            .to receive(:ticket_updated_params).and_call_original { |obj| puts "called on #{obj.object_id}" }
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).to receive(:update_channel_hook).once.and_call_original
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).not_to receive(:valid_ocs_ticket?)
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).not_to receive(:ticket)
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).to receive(:call).once.and_call_original
          expect(worker).to receive(:ms_teams_preview).with(args).once.and_call_original
          worker.perform(args)
        end

        it 'should call ms_teams_preview when notification_type is test when ticket is acknowledged' do
          # Ensure User.current exists for ms_teams test update flow
          args = params.merge({ action_id: 'resolve' })
          test_user = @agent || Account.current.users.first
          allow(User).to receive(:current).and_return(test_user)

          worker = described_class.new
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_call_original
          allow_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder)
            .to receive(:ticket_updated_params).and_call_original { |obj| puts "called on #{obj.object_id}" }
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).to receive(:update_channel_hook).once.and_call_original
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).not_to receive(:valid_ocs_ticket?)
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).not_to receive(:ticket)
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::ResponseHandler).to receive(:call).once.and_call_original
          expect(worker).to receive(:ms_teams_preview).with(args).once.and_call_original
          worker.perform(args)
        end
      end
    end
  end
end
