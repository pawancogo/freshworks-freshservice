# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workato::AlertNotifier, type: :mailer do

  before_all do
    @test_user = add_agent(@account)
  end

  let(:options) do
    {
      user_email: @test_user.email,
      type: Workato::Constants::ALERT_TYPES[1],
      recipe: Faker::Lorem.word,
      recipe_id: 123,
      job_id: 456,
      error_type: 'SomeError',
      error_message: 'Something went wrong',
      recipe_paused: false,
      app_id: 789,
      error_count: 2,
      error_connector: 'Connector',
      error_source: 'Source',
      error_source_name: 'SourceName',
      error_id: 999,
      task_utilized_percentage: 80,
      remaining_tasks: 20,
      renewal_date: '2024-12-31'
    }
  end

  before(:each) do
    allow_any_instance_of(Workato::AlertNotifier).to receive(:make_header).and_return({ 'X-Test-Header': 'test' })
    allow(AppConfig).to receive(:[]).with('from_email').and_return(Faker::Internet.email)
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
  end

  after(:each) do
    @mock_smtp.clear_mails
  end

  describe '#send_mail' do
    it 'does not send mail if to_emails is blank' do
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, {
          user_email: nil,
          type: Workato::Constants::ALERT_TYPES[1]
        })
      end
      expect(@mock_smtp.delivered_mails).to be_empty
    end

    it 'sends mail for error_alert type' do
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, options)
      end
      expect(@mock_smtp.delivered_mails.size).to eq(1)
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to include("Recipe error: #{options[:recipe]} #{options[:recipe_id]}")
      expect(delivered_mail.to).to include(@test_user.email)
    end

    it 'sends mail for recipe_paused alert type' do
      recipe_paused_options = options.merge(recipe_paused: true)
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, recipe_paused_options)
      end
      expect(@mock_smtp.delivered_mails.size).to eq(1)
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to include("Recipe paused: #{recipe_paused_options[:recipe]} #{recipe_paused_options[:recipe_id]}")
    end

    it 'sends mail for usage_alert type when usage is 80%' do
      usage_alert_80_options = options.merge(type: Workato::Constants::ALERT_TYPES[2])
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, usage_alert_80_options)
      end
      expect(@mock_smtp.delivered_mails.size).to eq(1)
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to include('Reminder: 80% tasks utilized')
    end

    it 'sends mail for usage_alert type when usage is 90%' do
      usage_alert_90_options = options.merge(type: Workato::Constants::ALERT_TYPES[2], task_utilized_percentage: 90, remaining_tasks: 10)
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, usage_alert_90_options)
      end
      expect(@mock_smtp.delivered_mails.size).to eq(1)
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to include('Act now: 90% task limit reached')
    end

    it 'sends mail for usage_alert type when all tasks are consumed' do
      all_tasks_consumed_options = options.merge(type: Workato::Constants::ALERT_TYPES[2], task_utilized_percentage: 100, remaining_tasks: 0)
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, all_tasks_consumed_options)
      end
      expect(@mock_smtp.delivered_mails.size).to eq(1)
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to include('Action required: All tasks consumed')
    end

    it 'sends mail for recipe_activation_alert type' do
      recipe_activation_options = options.merge(type: Workato::Constants::ALERT_TYPES[3])
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:send_mail, recipe_activation_options)
      end
      expect(@mock_smtp.delivered_mails.size).to eq(1)
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.subject).to include('Reactivate your Connector Recipes!')
    end
  end
end
