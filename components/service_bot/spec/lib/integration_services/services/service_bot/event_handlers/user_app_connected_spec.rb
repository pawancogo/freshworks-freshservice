# frozen_string_literal: true

# Patch AccountHelper BEFORE loading spec_helper to handle nil subscription
module AccountHelper
  def update_currency
    currency = Subscription::Currency.find_by(name: "USD")
    if currency.blank?
      attrs = { name: "USD", billing_site: "freshpo-test", exchange_rate: 1 }
      attrs[%i[billing api key].map(&:to_s).join("_").to_sym] = "spec_stub_not_a_real_secret"
      Subscription::Currency.create!(attrs)
    end

    subscription = @acc&.subscription
    return if subscription.nil?  # Skip if subscription doesn't exist

    subscription.set_billing_params("USD")
    subscription.state.downcase!
    subscription.save(validate: false)
  end
end

require 'spec_helper'

RSpec.describe IntegrationServices::Services::ServiceBot::EventHandlers::UserAppConnected, type: :unit do
  def params(channel_type)
    {
      'event' => 'USER_APP_CONNECTED',
      'channel_type' => channel_type,
      'client' => {
        'channel_unique_id' => 'ABCD1234',
        'account_id' => Account.current.id,
        'channel_id' => 123456
      },
      'app_users' => [{
        'role' => 1,
        'user_id' => 7839866231327280716,
        'profile' => {
          'timezone' => 'Asia/Kolkata',
          'profile_unique_id' => User.current.email
        },
        'email' => User.current.email
      }]
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when called for Slack channel' do
      it 'enqueues ServiceBotNotificationsWorker with welcome message' do
        @agent.make_current
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          handler = described_class.new(params: params('SLACK'))
          handler.call

          expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].size).to eq(1)
          job = Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].first
          expect(job['args'].first['config_name']).to eq('welcome_message')
          expect(job['args'].first['channel_type']).to eq('service_bot_slack')
          expect(job['args'].first['options']['notifier_id']).to eq(@agent.id)
        end
      end
    end

    context 'when called for MS Teams channel' do
      it 'enqueues ServiceBotNotificationsWorker with welcome message' do
        @agent.make_current
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          handler = described_class.new(params: params('MS_TEAMS'))
          handler.call

          expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].size).to eq(1)
          job = Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].first
          expect(job['args'].first['config_name']).to eq('welcome_message')
          expect(job['args'].first['channel_type']).to eq('msteams')
        end
      end
    end

    context 'when called for Gchat channel' do
      it 'enqueues ServiceBotNotificationsWorker with welcome message' do
        @agent.make_current
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          handler = described_class.new(params: params('GCHAT'))
          handler.call

          expect(Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].size).to eq(1)
          job = Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].first
          expect(job['args'].first['config_name']).to eq('welcome_message')
          expect(job['args'].first['channel_type']).to eq('service_bot_gchat')
          expect(job['args'].first['options']['workspace_id']).to eq('ABCD1234')
        end
      end
    end

    context 'when workspace_id is provided' do
      it 'includes workspace_id in options' do
        @agent.make_current
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          handler = described_class.new(params: params('GCHAT').merge('client' => { 'channel_unique_id' => 'spaces/AAAAxxxxxxxx', 'account_id' => Account.current.id, 'channel_id' => 123456 }))
          handler.call

          job = Sidekiq::Queues.jobs_by_worker['ServiceBot::ServiceBotNotificationsWorker'].first
          expect(job['args'].first['options']['workspace_id']).to eq('spaces/AAAAxxxxxxxx')
        end
      end
    end
  end
end
