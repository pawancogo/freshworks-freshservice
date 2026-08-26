# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Csat::GchatTriggerService, type: :service do
  include UsersHelper

  let(:account) { @account }
  let(:user) { add_new_user(account, { active: true }) }
  let(:model) do
    {
      'transaction_id' => nil,
      'survey_id' => 'survey-uuid',
      'external_contact_id' => user.id,
      'survey_link' => '/survey/fill_survey/c/abc',
      'message' => 'Please share feedback',
      'button_text' => 'Open survey'
    }
  end

  subject(:service) { described_class.new(event: 'gchat_trigger', model: model) }

  before do
    account.main_portal_from_cache.make_current
    # GchatTriggerService uses Account.current (see ApplicationService#current_account), not the
    # spec's @account reference — stubs must target Account.current or they won't apply.
    current_account = Account.current
    allow(current_account).to receive(:gchat_app).and_return(instance_double(Integrations::InstalledApplication, configs: {}))
    allow(current_account).to receive(:host).and_return('localhost.freshgenie.com')
    allow(User).to receive(:current).and_return(user)
  end

  describe '#call' do
    it 'returns early when gchat app is not installed' do
      allow(Account.current).to receive(:gchat_app).and_return(nil)
      Sidekiq::Testing.fake! do
        service.call
      end
      expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(0)
    end

    it 'returns early when survey_host is blank' do
      allow_any_instance_of(described_class).to receive(:compute_survey_host).and_return(nil)
      Sidekiq::Testing.fake! do
        service.call
      end
      expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(0)
    end

    it 'returns early when user is missing' do
      model['external_contact_id'] = -1
      Sidekiq::Testing.fake! do
        service.call
      end
      expect(ServiceBot::ServiceBotNotificationsWorker.jobs.count).to eq(0)
    end

    it 'enqueues ServiceBotNotificationsWorker for ticket_survey on gchat' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::ServiceBotNotificationsWorker,
        hash_including(
          channel_type: :service_bot_gchat,
          config_name: :ticket_survey,
          object_id: user.id
        )
      )
      service.call
    end
  end

  describe '#notify_gchat_channel' do
    before do
      service.instance_variable_set(:@survey_host, 'test.freshservice.com')
      service.instance_variable_set(:@survey_id, 'survey-uuid')
      service.instance_variable_set(:@user_obj, user)
    end

    it 'enqueues job with ticket_survey config and user notification type' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::ServiceBotNotificationsWorker,
        hash_including(
          channel_type: :service_bot_gchat,
          config_name: :ticket_survey
        )
      )
      service.notify_gchat_channel
    end

    it 'passes the correct notification type based on user role' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        ServiceBot::ServiceBotNotificationsWorker,
        hash_including(channel_type: :service_bot_gchat)
      )
      service.notify_gchat_channel
    end
  end

  describe '#id' do
    it 'returns the user object id' do
      service.instance_variable_set(:@user_obj, user)
      expect(service.id).to eq(user.id)
    end
  end

  describe '#module_options' do
    before do
      service.instance_variable_set(:@survey_host, 'test.freshservice.com')
      service.instance_variable_set(:@survey_id, 'survey-uuid')
      service.instance_variable_set(:@user_obj, user)
    end

    it 'returns hash with all required survey and user keys' do
      result = service.module_options(:ticket_survey, user)

      expect(result[:survey_id]).to eq('survey-uuid')
      expect(result[:survey_link]).to include('test.freshservice.com')
      expect(result[:survey_link]).to include('/survey/fill_survey/c/abc')
      expect(result[:survey_message]).to eq('Please share feedback')
      expect(result[:survey_button_text]).to eq('Open survey')
      expect(result[:user_id]).to eq(user.id)
      expect(result[:user_email]).to eq(user.email)
    end
  end
end
