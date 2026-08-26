# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Shoryuken::Server::WorkflowTriggerContext do
  it 'Should set worfklow context if workflow queue' do
    msg = {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'Ticket::UpdateTicketStatesSidekiq', 'retry' => 0, 'queue' => 'workflow', 'wf_process_id' => 1, 'jid' => 1, 'exec_wf_count' => 1 }
    expect(described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', msg, msg.to_json) { Current.wf_process_id }).to eq(msg['wf_process_id'])
  end

  it 'Should not set worfklow context if not workflow queue' do
    msg = {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'UnblockUser', 'retry' => 0, 'queue' => 'default'}
    expect(described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', msg, msg.to_json) { Current.wf_process_id }).to eq(nil)
  end

  it 'Should not set worfklow context if not workflow queue' do
    msg = {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'UnblockUser', 'retry' => 0, 'queue' => 'default'}
    expect(described_class.new({ignore: ['Shoryuken::MailboxWorker']}).call(::Shoryuken::MailboxWorker.new, 'custom_mailbox_notification_dev', msg, msg.to_json) { Current.wf_process_id }).to eq(nil)
  end
end
