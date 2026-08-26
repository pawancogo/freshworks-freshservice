# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Shoryuken::Server::WithActsAsTenant do
  it 'Should set current account if acts_as_tenant is present' do
    msg = {'args' => [{'key' => SecureRandom.hex(10), 'acts_as_tenant' => true}], 'class' => 'UnblockUser', 'retry' => 0 }
    ActsAsTenant.current_tenant = nil
    expect(described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', msg, msg.to_json) { ActsAsTenant.current_tenant }).to eq(@account)
  end

  it 'Should not set current account if acts_as_tenant is not present' do
    msg = {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'UnblockUser', 'retry' => 0 }
    ActsAsTenant.current_tenant = nil
    expect(described_class.new.call(::Shoryuken::TrialWorker.new, 'sidekiq_job_backup', msg, msg.to_json) { ActsAsTenant.current_tenant }).to eq(nil)
  end

  it 'Should not set current account if acts_as_tenant is not present' do
    msg = {'args' => [{'key' => SecureRandom.hex(10)}], 'class' => 'UnblockUser', 'retry' => 0 }
    ActsAsTenant.current_tenant = nil
    expect(described_class.new({ignore: ['Shoryuken::MailboxWorker']}).call(::Shoryuken::MailboxWorker.new, 'custom_mailbox_notification_dev', msg, msg.to_json) { ActsAsTenant.current_tenant }).to eq(nil)
  end
end
