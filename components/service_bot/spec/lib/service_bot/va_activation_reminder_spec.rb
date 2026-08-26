# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::VaActivationReminder, type: :controller do
  let(:account) { double('Account', id: 1) }
  let(:agent) { @agent }
  let(:workspace_id) { 'WS12345' }

  let(:params) do
    {
      platform: 'slack',
      workspace_id: workspace_id,
      reminder_count: 1
    }
  end

  let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

  before do
    # Stub Account.current
    allow(Account).to receive(:current).and_return(account)

    # Stub admin_task_agents
    allow(account).to receive(:admin_task_agents).and_return([agent])
    allow(account).to receive(:features_included?).and_return(false)

    # Stub I18n translations
    allow(I18n).to receive(:t).and_call_original
    allow(I18n).to receive(:t).with('integrations.service_bot.va_testing.nudges.subject_15_days').and_return('Reminder Subject')
    allow(I18n).to receive(:t).with('integrations.service_bot.va_testing.nudges.body_15_days', platform: 'Slack').and_return('Reminder Body')

    # Stub testing config service
    allow(ServiceBot::Services::TestingConfigService).to receive(:new)
      .with(params: { channel_type: 'slack', workspace_id: workspace_id })
      .and_return(testing_config_service)

    allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(true)
    allow(testing_config_service).to receive(:set_activation_reminder)

    # Stub email notifier
    allow(Itil::Notifier).to receive(:send_with_sidekiq)
  end

  it 'sends reminder email and sets next activation reminder' do
    described_class.new(params).call
    expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(
      :va_activation_reminder_email,
      account,
      {
        body: { content: 'Reminder Body', platform: 'Slack', user_name: agent.name },
        locale: 'en',
        recipient: agent.email,
        subject: 'Reminder Subject'}
    )

    expect(testing_config_service).to have_received(:set_activation_reminder).with(2)
  end

  describe 'GCHAT constant' do
    it 'equals gchat' do
      expect(described_class::GCHAT).to eq('gchat')
    end
  end

  describe 'gchat specific behavior' do
    let(:gchat_params) do
      {
        platform: 'gchat',
        workspace_id: workspace_id,
        reminder_count: 1
      }
    end

    let(:gchat_testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::Services::TestingConfigService).to receive(:new)
        .with(params: { channel_type: 'gchat', workspace_id: workspace_id })
        .and_return(gchat_testing_config_service)

      allow(gchat_testing_config_service).to receive(:testing_mode_enabled?).and_return(true)
      allow(gchat_testing_config_service).to receive(:set_activation_reminder)

      allow(I18n).to receive(:t).with('integrations.service_bot.va_testing.nudges.body_15_days', platform: 'Google Chat').and_return('GChat Reminder Body')
      allow(I18n).to receive(:t).with('integrations.service_bot.va_testing.nudges.subject_15_days').and_return('GChat Reminder Subject')
    end

    it 'returns Google Chat as platform_name' do
      reminder = described_class.new(gchat_params)
      expect(reminder.send(:platform_name)).to eq('Google Chat')
    end

    it 'sends reminder email with Google Chat platform name' do
      described_class.new(gchat_params).call
      expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(
        :va_activation_reminder_email,
        account,
        hash_including(
          body: hash_including(platform: 'Google Chat')
        )
      )
    end

    it 'sets next activation reminder' do
      described_class.new(gchat_params).call
      expect(gchat_testing_config_service).to have_received(:set_activation_reminder).with(2)
    end
  end

  describe 'support_portal specific behavior' do
    let(:portal_params) do
      {
        platform: 'support_portal',
        workspace_id: workspace_id,
        reminder_count: 1
      }
    end

    let(:portal_testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::Services::TestingConfigService).to receive(:new)
        .with(params: { channel_type: 'support_portal', workspace_id: workspace_id })
        .and_return(portal_testing_config_service)

      allow(portal_testing_config_service).to receive(:testing_mode_enabled?).and_return(true)
      allow(portal_testing_config_service).to receive(:set_activation_reminder)

      allow(I18n).to receive(:t).with('integrations.portal_template.nudges.body_15_days').and_return('Portal Reminder Body')
      allow(I18n).to receive(:t).with('integrations.portal_template.nudges.subject_15_days').and_return('Portal Reminder Subject')
      allow(I18n).to receive(:t).with('integrations.portal_template.instructions.need_help').and_return('Need help? Contact us')
    end

    context 'when platform is support_portal' do
      it 'includes need_help in body content for reminder_count <= 2' do
        described_class.new(portal_params).call
        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(
          :va_activation_reminder_email,
          account,
          hash_including(
            body: hash_including(
              platform: 'support_portal',
              need_help: 'Need help? Contact us'
            )
          )
        )
      end

      it 'includes need_help with 45days message for reminder_count > 2' do
        portal_params[:reminder_count] = 3
        allow(I18n).to receive(:t).with('integrations.portal_template.nudges.body_45_days_or_later').and_return('Final Reminder')
        allow(I18n).to receive(:t).with('integrations.portal_template.nudges.subject_45_days_or_later').and_return('Final Subject')
        allow(I18n).to receive(:t).with('integrations.portal_template.instructions.need_help_45days').and_return('Need help? Final contact')

        described_class.new(portal_params).call
        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(
          :va_activation_reminder_email,
          account,
          hash_including(
            body: hash_including(
              platform: 'support_portal',
              need_help: 'Need help? Final contact'
            )
          )
        )
      end

      it 'uses portal-specific content translation' do
        described_class.new(portal_params).call
        expect(I18n).to have_received(:t).with('integrations.portal_template.nudges.body_15_days')
      end

      it 'uses portal-specific subject translation' do
        described_class.new(portal_params).call
        expect(I18n).to have_received(:t).with('integrations.portal_template.nudges.subject_15_days')
      end

      it 'returns support_portal as platform_name' do
        reminder = described_class.new(portal_params)
        expect(reminder.send(:platform_name)).to eq('support_portal')
      end
    end

    context 'content translation for different reminder counts' do
      it 'uses body_15_days for reminder_count 1' do
        portal_params[:reminder_count] = 1
        described_class.new(portal_params).call
        expect(I18n).to have_received(:t).with('integrations.portal_template.nudges.body_15_days')
      end

      it 'uses body_30_days for reminder_count 2' do
        portal_params[:reminder_count] = 2
        allow(I18n).to receive(:t).with('integrations.portal_template.nudges.body_30_days').and_return('30 days reminder')
        allow(I18n).to receive(:t).with('integrations.portal_template.nudges.subject_30_days').and_return('30 days subject')

        described_class.new(portal_params).call
        expect(I18n).to have_received(:t).with('integrations.portal_template.nudges.body_30_days')
      end

      it 'uses body_45_days_or_later for reminder_count >= 3' do
        portal_params[:reminder_count] = 3
        allow(I18n).to receive(:t).with('integrations.portal_template.nudges.body_45_days_or_later').and_return('45 days reminder')
        allow(I18n).to receive(:t).with('integrations.portal_template.nudges.subject_45_days_or_later').and_return('45 days subject')

        described_class.new(portal_params).call
        expect(I18n).to have_received(:t).with('integrations.portal_template.nudges.body_45_days_or_later')
      end
    end

    context 'subject translation for different reminder counts' do
      it 'uses subject_15_days for reminder_count 1' do
        portal_params[:reminder_count] = 1
        described_class.new(portal_params).call
        expect(I18n).to have_received(:t).with('integrations.portal_template.nudges.subject_15_days')
      end

      it 'uses subject_30_days for reminder_count 2' do
        portal_params[:reminder_count] = 2
        allow(I18n).to receive(:t).with('integrations.portal_template.nudges.body_30_days').and_return('30 days reminder')
        allow(I18n).to receive(:t).with('integrations.portal_template.nudges.subject_30_days').and_return('30 days subject')

        described_class.new(portal_params).call
        expect(I18n).to have_received(:t).with('integrations.portal_template.nudges.subject_30_days')
      end

      it 'uses subject_45_days_or_later for reminder_count >= 3' do
        portal_params[:reminder_count] = 3
        allow(I18n).to receive(:t).with('integrations.portal_template.nudges.body_45_days_or_later').and_return('45 days reminder')
        allow(I18n).to receive(:t).with('integrations.portal_template.nudges.subject_45_days_or_later').and_return('45 days subject')

        described_class.new(portal_params).call
        expect(I18n).to have_received(:t).with('integrations.portal_template.nudges.subject_45_days_or_later')
      end
    end
  end
end
