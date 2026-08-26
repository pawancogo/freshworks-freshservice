# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Helpdesk::DetectDuplicateEmail, type: :unit do
  let(:instance) do
    Class.new do
      include Redis::OthersRedis
      include Helpdesk::DetectDuplicateEmail
    end.new
  end
  let(:account) { @account }
  let(:workspace) { Account.current.workspaces.primary_workspace }
  let(:email_config) { double('email_config', workspace_id: workspace.id) }
  let(:message_id) { "test_message_id_123" }
  let(:from) { "test@example.com" }
  let(:to_emails) { ["support@example.com"] }
  let(:subject) { "Test Subject" }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(instance).to receive(:email_config).and_return(email_config)
    allow(instance).to receive(:message_id).and_return(message_id)
  end

  describe "#process_email_key_account_context" do
    it "returns the correct Redis key for account context" do
      key = instance.process_email_key_account_context(nil, message_id)
      expect(key).to eq("PROCESS_EMAIL:#{account.id}:#{message_id}")
    end
    it "returns the correct Redis key for kbase email" do
      key = instance.process_email_key_account_context(Helpdesk::Email::IncomingEmailHandler::KBASE, message_id)
      expect(key).to eq("PROCESS_KBASE_EMAIL:#{account.id}:#{message_id}")
    end
  end

  describe "#process_email_key_ws_context" do
    it "returns the correct Redis key for workspace context" do
      key = instance.process_email_key_ws_context(nil, message_id)
      expect(key).to include("PROCESS_EMAIL:#{account.id}_#{workspace.id}:#{message_id}")
    end
    it "returns the correct Redis key for kbase email" do
      key = instance.process_email_key_ws_context(Helpdesk::Email::IncomingEmailHandler::KBASE, message_id)
      expect(key).to include("PROCESS_KBASE_EMAIL:#{account.id}_1:#{message_id}")
    end
  end

  describe "#duplicate_email_account_context?" do
    it "returns false when no duplicate is found" do
      expect(instance.duplicate_email_account_context?(from, to_emails, subject, message_id)).to be false
    end
    it "returns true when a duplicate is found" do
      key = instance.process_email_key_account_context(nil, message_id)
      $redis_others.hmset(key, "from", from, "to", to_emails.first, "subject", subject, "message_id", message_id)
      expect(instance.duplicate_email_account_context?(from, to_emails, subject, message_id)).to be true
      $redis_others.del(key)
    end
  end

  describe "#check_or_store_duplicate_email_ws_context" do
    it "returns false for new emails" do
      expect(instance.check_or_store_duplicate_email_ws_context(from, subject, message_id)).to be false
    end
    it "raises IncomingEmailConflictError for in-progress emails" do
      key = instance.process_email_key_ws_context(nil, message_id)
      $redis_others.hmset(key, "from", from, "subject", subject, "status", MailboxConstants::EMAIL_DEDUPE_STATUS[:in_progress])
      expect do
        instance.check_or_store_duplicate_email_ws_context(from, subject, message_id)
      end.to raise_error(Helpdesk::Email::IncomingEmailHandler::IncomingEmailConflictError)
      $redis_others.del(key)
    end
    it "returns true for processed emails" do
      key = instance.process_email_key_ws_context(nil, message_id)
      $redis_others.hmset(key, "from", from, "subject", subject, "status", MailboxConstants::EMAIL_DEDUPE_STATUS[:processed])
      expect(instance.check_or_store_duplicate_email_ws_context(from, subject, message_id)).to be true
      $redis_others.del(key)
    end
  end

  describe "#mark_email_account_context" do
    it "sets the correct hash and expiry in Redis" do
      expect(instance).to receive(:set_others_redis_hash).with(
        anything, # The key is generated inside the method
        hash_including(
          "from" => from,
          "to" => to_emails.first,
          "subject" => subject,
          "message_id" => message_id
        )
      )
      expect(instance).to receive(:set_others_redis_expiry).with(anything, EmailHelper::SENDGRID_RETRY_TIME)
      instance.mark_email_account_context(from, to_emails.first, subject, message_id)
    end
  end

  describe "#mark_email_ws_context" do
    it "sets the status as processed in Redis for the workspace context" do
      expect(instance).to receive(:set_others_redis_hash).with(
        anything, # The key is generated inside the method
        hash_including(
          status: MailboxConstants::EMAIL_DEDUPE_STATUS[:processed]
        )
      )
      expect(instance).to receive(:set_others_redis_expiry).with(anything, EmailHelper::SENDGRID_RETRY_TIME)
      instance.mark_email_ws_context(from, subject, message_id)
    end
  end
end
