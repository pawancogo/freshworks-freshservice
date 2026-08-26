# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Shoryuken::Server::BelongsToAccount do
  let(:msg) { {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'UnblockUser', 'retry' => 0, 'jid' => SecureRandom.hex(12) } }
  let(:sqs_msg) { double Shoryuken::Message, queue_url: 'sidekiq_job_backup', body: 'test', receipt_handle: SecureRandom.uuid }

  before do
    allow(sqs_msg).to receive(:message_id).and_return(SecureRandom.uuid)
  end

  it 'Should run without account context if skip shard present' do
    payload = msg
    payload['args'].first['skip_shard'] = true
    Account.reset_current
    expect(described_class.new(ignore: []).call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', sqs_msg, payload.to_json) { Account.current }).to be nil
  end

  it 'Should run with account context if account_id is present' do
    payload = msg
    payload['account_id'] = @account.id
    Account.reset_current
    expect(described_class.new(ignore: []).call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', sqs_msg, payload.to_json) { Account.current }).to eq @account
  end

  it 'Should rescue DomainNotReady exception' do
    expect { described_class.new(ignore: []).call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', sqs_msg, msg.to_json) { raise DomainNotReady } }.not_to raise_error
  end

  it 'Should set current portal if portal_id is present' do
    payload = msg
    payload['account_id'] = @account.id
    payload['portal_id'] = @account.portals.first.id
    payload.delete('jid')
    Account.reset_current
    expect(described_class.new(ignore: []).call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', sqs_msg, payload.to_json) { Portal.current }).to eq @account.portals.first
  end

  it 'Should set current original user if original_user_id is present' do
    payload = msg
    payload['args'].first['original_user_id'] = User.first.id
    payload.delete('jid')
    allow(sqs_msg).to receive(:message_id).and_raise(StandardError)
    expect(described_class.new(ignore: []).call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', sqs_msg, payload.to_json) { Current.original_user }).to eq User.first.id
  end

  it 'If the queue is in skip list it shouldn\'t set account current' do
    payload = msg
    payload.delete('jid')
    Account.reset_current
    expect(described_class.new(ignore: ['Shoryuken::MailboxWorker']).call(::Shoryuken::MailboxWorker.new, 'custom_mailbox_notification_dev', sqs_msg, payload.to_json) { Account.current }).to be nil
  end
end
