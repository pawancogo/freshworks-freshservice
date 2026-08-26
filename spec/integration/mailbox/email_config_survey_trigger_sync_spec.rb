# frozen_string_literal: true

require 'integration_spec_helper'
require 'sidekiq/testing'

RSpec.describe 'EmailConfig survey trigger collector enqueue on mailbox transition', type: :request do
  let(:account) { make_account_current }
  let(:test_email_config) { account.primary_email_config }

  before do
    account
    allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
    allow_any_instance_of(EmailConfig).to receive(:primary_role?).and_return(true)
  end

  describe 'default to custom SMTP (add smtp_mailbox)' do
    after do
      test_email_config.smtp_mailbox&.destroy
      test_email_config.reload
    end

    it 'enqueues Csat::SurveyTriggerCollectorWorker', testID: '61827610' do
      smtp_attributes = {
        '_destroy' => '0',
        'server_name' => 'asdf.com',
        'port' => '23423',
        'use_ssl' => 'true',
        'authentication' => 'plain',
        'user_name' => 'smtp_user_name',
        'password' => '[FILTERED]',
        'domain' => 'sdfgdsfg'
      }
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_email_config.update({ smtp_mailbox_attributes: smtp_attributes })
        job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |j| j['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
        expect(job).not_to be_nil
      end
    end
  end

  describe 'custom SMTP to default (destroy smtp_mailbox)', testID: '61827610' do
    it 'enqueues Csat::SurveyTriggerCollectorWorker' do
      smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: test_email_config.id, account_id: account.id)
      test_email_config.smtp_mailbox = smtp_mailbox
      test_email_config.save

      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        email_config = Account.current.email_configs.find_by(id: test_email_config.id)
        email_config.update({ smtp_mailbox_attributes: { _destroy: '1', id: smtp_mailbox.id } })
        job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |j| j['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
        expect(job).not_to be_nil
      end
    end
  end

  describe 'no mailbox transition (unrelated update)' do
    it 'does not enqueue Csat::SurveyTriggerCollectorWorker when only active changes' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_email_config.update(active: true)
        job = Sidekiq::Queues.jobs_by_queue['realtime_medium'].detect { |j| j['class'].eql?('Csat::SurveyTriggerCollectorWorker') }
        expect(job).to be_nil
      end
    end
  end
end
