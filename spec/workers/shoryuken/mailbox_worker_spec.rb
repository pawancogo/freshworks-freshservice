# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Shoryuken::MailboxWorker do
  let(:worker) { described_class.new }
  let(:sqs_msg) { double('SQS Message') }
  let(:data) { [{ 'account_id' => 1, 'mail_type' => 'OUTGOING', 'email_type' => 'ticket_email' }]  }

  before do
    allow(sqs_msg).to receive(:message_id).and_return(SecureRandom.uuid)
    # allow(worker).to receive(:push_to_dlq)
  end

  describe '#perform' do
    it 'Need to check in failure params is pushed to dlq sqs' do
      error = StandardError.new
      allow($sidekiq_backup_dlq).to receive(:send_message).and_return(true)
      allow(worker).to receive(:outgoing_email_failure?).and_raise(error)
      expect(Rails.logger).to receive(:info).with(/Mailbox_worker args /)
      expect(Rails.logger).to receive(:info).with(/Pushing job to Mailjob with no retry args -/)
      worker.perform(sqs_msg, data.to_json)
      # expect(worker).to have_received(:push_to_dlq)
      expect($sidekiq_backup_dlq).to have_received(:send_message)
    end

    it 'All condition should fail when mailtype/event params is nil' do
      # allow(OutgoingEmailEventProcessor).to receive(:perform)
      message = { account_id: account.id, ticket_id: 1, note_id: 1, to_email: Faker::Internet.email, mail_type: nil }
      worker.perform(sqs_msg, data.to_json)
      expect(worker.outgoing_email_failure?(message)).to be nil
      expect(worker.custom_mailbox_failure?(message)).to be nil
      expect(worker.mailbox_rate_limited?(message)).to be nil
    end

    it 'if account id is not passed it should not execute' do
      message = { ticket_id: 1, note_id: 1, to_email: Faker::Internet.email, mail_type: nil }
      expect_any_instance_of(CustomMailboxStatusProcessor).not_to receive(:perform).once
      expect_any_instance_of(MailboxRateLimitProcessor).not_to receive(:perform).once
      worker.perform(sqs_msg, [message].to_json)
      expect(SidekiqWorker).not_to receive(:enqueue).with(OutgoingEmailEventProcessor, message)
    end
  end

  describe '#outgoing_email_failure?' do
    it 'returns true for outgoing email failure events' do
      # allow(OutgoingEmailEventProcessor).to receive(:perform)
      message = { account_id: account.id, ticket_id: 1, note_id: 1, to_email: Faker::Internet.email, email_type: 'new_ticket', event: 'dropped', 'smtp-id': "<#{SecureRandom.hex(24)}>", internal_code: 'FW.SMTP.OUT.6.002', mail_type: 'OUTGOING' }
      expect(worker.outgoing_email_failure?(message)).to be true
      data = [message]
      expect(SidekiqWorker).to receive(:enqueue).with(OutgoingEmailEventProcessor, message)
      worker.perform(sqs_msg, data.to_json)
    end

    it 'returns false for non-outgoing email events' do
      message = { account_id: @account.id, mail_type: 'INCOMING', email_type: 'ticket_email' }
      expect(worker.outgoing_email_failure?(message)).to be false
      expect(SidekiqWorker).not_to receive(:enqueue).with(OutgoingEmailEventProcessor, message)
    end
  end

  describe '#custom_mailbox_failure?' do
    it 'returns true for custom mailbox failure events' do
      message = { account_id: @account.id, mail_type: 'INCOMING', protocol_type: 'IMAP' }
      expect(worker.custom_mailbox_failure?(message)).to be true
      data = [message]
      expect_any_instance_of(CustomMailboxStatusProcessor).to receive(:perform).once
      worker.perform(sqs_msg, data.to_json)
    end

    it 'returns true for custom mailbox failure events' do
      message = { account_id: @account.id, mail_type: 'CUSTOM_SMTP', protocol_type: 'SMTP' }
      expect(worker.custom_mailbox_failure?(message)).to be true
      data = [message]
      expect_any_instance_of(CustomMailboxStatusProcessor).to receive(:perform).once
      worker.perform(sqs_msg, data.to_json)
    end

    it 'returns true for MS Graph incoming (protocol_type MS_GRAPH_API, mail_type INCOMING)' do
      message = { account_id: @account.id, mail_type: 'INCOMING', protocol_type: 'MS_GRAPH_API' }
      expect(worker.custom_mailbox_failure?(message)).to be true
      data = [message]
      expect_any_instance_of(CustomMailboxStatusProcessor).to receive(:perform).once
      worker.perform(sqs_msg, data.to_json)
    end

    it 'returns true for MS Graph outgoing (protocol_type MS_GRAPH_API, mail_type CUSTOM_SMTP)' do
      message = { account_id: @account.id, mail_type: 'CUSTOM_SMTP', protocol_type: 'MS_GRAPH_API' }
      expect(worker.custom_mailbox_failure?(message)).to be true
      data = [message]
      expect_any_instance_of(CustomMailboxStatusProcessor).to receive(:perform).once
      worker.perform(sqs_msg, data.to_json)
    end

    it 'returns false for non-custom mailbox events' do
      message = {  account_id: @account.id, mail_type: 'REGULAR', email_type: 'failure_email' }
      expect(worker.custom_mailbox_failure?(message)).to be false
      expect(SidekiqWorker).not_to receive(:enqueue).with(OutgoingEmailEventProcessor, message)
    end

    it 'returns false for mailbox_rate_limited for all combination when the mail_type' do
      message = {  mail_type: 'INCOMING', protocol_type: nil }
      worker.perform(sqs_msg, data.to_json)
      expect(worker.custom_mailbox_failure?(message)).to be false

      message = {  mail_type: 'CUSTOM_SMTP', protocol_type: nil }
      worker.perform(sqs_msg, data.to_json)
      expect(worker.custom_mailbox_failure?(message)).to be false
    end
  end

  describe '#mailbox_rate_limited?' do
    it 'returns true for rate limited events' do

      message = { mail_type: 'OUTGOING', email_type: 'rate_limited_email' }
      expect(worker.mailbox_rate_limited?(message)).to be nil
    end

    it 'returns false for non-rate limited events' do
      message = { mail_type: 'INCOMING', event: 'tier_rate_limited' , account_id: @account.id}
      key = Redis::RedisKeys::EMAIL_FUP_RATE_LIMIT_NOTIFICATION % { account_id: @account.id, event: message[:event] }
      $redis_others.set(key, true)
      expect(worker.mailbox_rate_limited?(message)).to be false
      $redis_others.del(key)
      expect(worker.mailbox_rate_limited?(message)).to be true
      data = [message]
      expect_any_instance_of(MailboxRateLimitProcessor).to receive(:perform).once
      worker.perform(sqs_msg, data.to_json)
    end
  end

  # Additional tests for custom_mailbox_failure? and mailbox_rate_limited? can be added here
end
