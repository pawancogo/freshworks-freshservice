# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/ocs/channel_helper'
require_relative '../../../helpers/ocs/slack_helper'
require_relative '../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::ChannelNotificationWorker::TicketCreated, type: :worker do
  include TicketHelper
  include Ocs::ChannelHelper
  include Ocs::TeamsHelper
  include Ocs::SlackHelper

  describe 'actions in queue' do
    it { is_expected.to be_processed_in :freshchannel_message }
    it { is_expected.to be_retryable 1 }

    it 'should enqueue TicketCreated successfully' do
      Sidekiq::Worker.clear_all
      SidekiqWorker.enqueue(described_class, ticket_created_params)
      job = Sidekiq::Queues.jobs_by_queue['realtime_high'].detect { |i| i['class'].eql?(described_class.to_s) }
      expect(job).to be_present
    end
  end

  describe 'processing for ticket create' do
    context 'for slack' do
      before do
        expect_any_instance_of(Ocs::Slack::DmScope::NotifyUsers).to receive(:call).at_least(:once).and_return(true)
      end

      it 'should post ticket created message successfully to specified users' do
        expect(described_class.new.perform(ticket_created_params_slack)).to be_truthy
      end

      it 'should post ticket created message successfully to specified users if channel type not mentioned' do
        expect(described_class.new.perform(ticket_created_params.merge({ template: 'ticket_created_notification' }))).to be_truthy
      end
    end

    context 'for ms_teams' do
      before do
        expect_any_instance_of(Ocs::MsTeams::DmScope::NotifyUsers).to receive(:call).once.and_return(true)
      end

      it 'should post ticket created message successfully to specified users' do
        expect(described_class.new.perform(ticket_created_params_teams.merge({ template: 'ticket_created_notification' }))).to be_truthy
      end
    end

    context 'for test_notification' do
      context 'slack test notification' do
        let(:params) do
          {
            channel_type: 'slack',
            ticket_display_id: '0',
            notify_to: [
              {
                'user_id' => @agent.id,
                'notification_log_id' => 'ocs_freshcodered:tnl:960004295:163454:1754848516544:5add13f2-8f24-4bc0-b188-88a2b9f82577',
                'type' => 'agent',
                'shift_name' => 'sampleShiftName'
              }
            ],
            template: 'ticket_created_notification',
            notification_type: 'preview',
            current_user_id: @agent.id
          }
        end

        it 'should default to slack_test_notification when notification_type is test and channel_type is blank' do
          test_user = @agent || Account.current.users.first
          allow(User).to receive(:current).and_return(test_user)
          expect_any_instance_of(Ocs::Slack::DmScopePreview::NotifyTestUser).to receive(:call).once.and_return(true)
          args = params.merge({ channel_type: nil })
          expect(described_class.new.perform(args)).to be_truthy
        end

        it 'should call slack_test_notification when notification_type is test' do
          # Ensure User.current exists for ms_teams test update flow
          test_user = @agent || Account.current.users.first
          allow(User).to receive(:current).and_return(test_user)

          worker = described_class.new
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_call_original
          expect_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:ticket_created_params).once.and_call_original
          expect_any_instance_of(Ocs::Slack::DmScopePreview::NotifyTestUser).to receive(:call).once.and_call_original
          expect(worker).to receive(:slack_preview_notification).with(params).once.and_call_original
          worker.perform(params)
        end
      end

      context 'ms_teams test notification' do
        let(:params) do
          {
            channel_type: 'ms_teams',
            ticket_display_id: '0',
            notify_to: [
              {
                'user_id' => @agent.id,
                'notification_log_id' => 'ocs_freshcodered:tnl:960004295:163454:1754848516544:5add13f2-8f24-4bc0-b188-88a2b9f82577',
                'type' => 'agent',
                'shift_name' => 'sampleShiftName'
              }
            ],
            template: 'ticket_created_notification_msteams',
            notification_type: 'preview',
            current_user_id: @agent.id
          }
        end

        it 'should call ms_teams_preview_notification when notification_type is test and channel_type is ms_teams and invoke api' do
          # Ensure User.current exists for ms_teams test update flow
          test_user = @agent || Account.current.users.first
          allow(User).to receive(:current).and_return(test_user)

          worker = described_class.new
          expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_call_original
          expect_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:ticket_created_params).once.and_call_original
          expect_any_instance_of(Ocs::MsTeams::DmScopePreview::NotifyPreviewUser).to receive(:call).once.and_call_original
          expect(worker).to receive(:ms_teams_preview_notification).with(params).once.and_call_original
          worker.perform(params)
        end
      end
    end

    context 'backward compatibility' do
      it 'should default channel_type to slack when blank' do
        args = ticket_created_params.merge({ channel_type: nil })
        worker = described_class.new
        expect(worker).to receive(:slack).with(args.merge({ channel_type: 'slack' })).once
        worker.perform(args)
      end

      it 'should default channel_type to slack when empty string' do
        args = ticket_created_params.merge({ channel_type: '' })
        worker = described_class.new
        expect(worker).to receive(:slack).with(args.merge({ channel_type: 'slack' })).once
        worker.perform(args)
      end
    end
  end
end
