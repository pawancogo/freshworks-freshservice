# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SpamWatcher::MonitorAlerts do
  describe '#If the Account or User is Whitelisted' do

    let(:sample_account) { @account }
    let(:sample_user) { sample_account.technicians.last }
    let(:args) do
      {
        haystack_alert: false,
        results: [
          {
            account_id: sample_account.id,
            user_id: sample_user.id
          }
        ].to_json
      }
    end

    it 'should not handle spam' do
      described_class.remove_account_from_whitelist(sample_account.id)
      described_class.whitelist_user_temporarily(sample_user.id, 86400)
      sample_user.update!(blocked: false)
      args[:type] = 'Spam'
      described_class.new(args).perform
      expect(sample_user.blocked).to eq(false)
    end
    it 'should not handle reply_forward spam' do
      described_class.whitelist_account_temporarily(sample_account.id, 86400)
      described_class.whitelist_user_temporarily(sample_user.id, 86400)
      sample_user.update!(blocked: false)
      args[:type] = 'ReplyForwardSpam'
      described_class.new(args).perform
      expect(sample_user.blocked).to eq(false)
    end
    it 'should not handle load' do
      described_class.remove_account_from_whitelist(sample_account.id)
      described_class.whitelist_user_temporarily(sample_user.id, 86400)
      sample_user.update!(blocked: false)
      args[:type] = 'AbnormalLoad'
      described_class.new(args).perform
      allow_any_instance_of(described_class).to receive(:email_looping?).with(sample_user).and_return(false)
      expect(sample_user.blocked).to eq(false)
    end
    it 'should not handle new_account spam' do
      described_class.remove_account_from_whitelist(sample_account.id)
      described_class.whitelist_user_temporarily(sample_user.id, 86400)
      sample_user.update!(blocked: false)
      args[:type] = 'NewAccountSpam'
      described_class.new(args).perform
      expect(sample_user.blocked).to eq(false)
    end
  end

  describe '#check whitelisting of accounts & users' do
    it 'should test temporarily whitelisted entities' do
      sample_account = Account.last
      sample_user = sample_account.technicians.last

      res1 = described_class.whitelist_account_temporarily(sample_account.id, 86400)
      res2 = described_class.whitelist_user_temporarily(sample_user.id, 86400)

      res3 = described_class.temporarily_whitelisted_account?(sample_account.id)
      res4 = described_class.temporarily_whitelisted_user?(sample_user.id)

      res5 = described_class.remove_account_from_whitelist(sample_account.id)
      res6 = described_class.remove_user_from_whitelist(sample_user.id)

      result = ((res1 == res2) && (res3 == res4) && (res5 == res6))
      expect(result).to be(true)
    end

    it 'should test permanently whitelisted entities' do
      sample_account = Account.last
      sample_user = sample_account.technicians.last

      res1 = described_class.whitelist_account(sample_account.id)
      res2 = described_class.whitelist_user(sample_user.id)

      res3 = described_class.whitelisted_account?(sample_account.id)
      res4 = described_class.whitelisted_user?(sample_user.id)

      res5 = described_class.remove_account_from_whitelist(sample_account.id)
      res6 = described_class.remove_user_from_whitelist(sample_user.id)

      result = ((res1 == res2) && (res3 == res4) && (res5 == res6))
      expect(result).to be(true)
    end

    it 'should add forget user queue to slow queue' do
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      described_class.new({"type" => "ForgetUserAddSlowQueue", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\"}]"}.symbolize_keys!).perform
      @account.account_additional_settings.reload
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)).to be true
      expect(@account.account_additional_settings.additional_settings[:sidekiq_slow].include?("forget_user")).to be true
    end

    it 'should add forget user queue to slow queue when already one slow queue present' do
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      settings = @account.account_additional_settings.additional_settings
      settings.merge!({sidekiq_slow: ["test_queue"]})
      @account.account_additional_settings.additional_settings = settings
      @account.account_additional_settings.save!
      described_class.new({"type" => "ForgetUserAddSlowQueue", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\"}]"}.symbolize_keys!).perform
      @account.account_additional_settings.reload
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)).to be true
      expect(@account.account_additional_settings.additional_settings[:sidekiq_slow].size > 1).to be(true)
      expect(@account.account_additional_settings.additional_settings[:sidekiq_slow].include?("forget_user")).to be true
    end

    it 'should not add forget user queue to slow queue when account not found exception' do
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      allow(Sharding).to receive(:select_shard_of).and_raise(ActiveRecord::RecordNotFound)
      described_class.new({"type" => "ForgetUserAddSlowQueue", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\"}]"}.symbolize_keys!).perform
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)).to be false
    end

    it 'should not add forget user queue to slow queue when domain not ready exception' do
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      allow(Sharding).to receive(:select_shard_of).and_raise(DomainNotReady)
      described_class.new({"type" => "ForgetUserAddSlowQueue", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\"}]"}.symbolize_keys!).perform
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)).to be false
    end

    it 'should not add forget user queue to slow queue when StandardError exception' do
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)
      allow(Sharding).to receive(:select_shard_of).and_raise(StandardError)
      described_class.new({"type" => "ForgetUserAddSlowQueue", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\"}]"}.symbolize_keys!).perform
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, @account.id)).to be false
    end

    it 'should add ip to blacklist and verify email sent' do
      expect(CustomMailer).to receive(:post).once
      described_class.new({"type" => "ControllerIpSpam", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\",\"full_domain\":\"#{@account&.full_domain}\",\"ip\":\"111.111.111.111\",\"action\":\"test\",\"controller\":\"Support::TicketsTestController\"}]"}.symbolize_keys!).perform
      expect(GlobalBlacklistedIp.first.ip_list.include?("111.111.111.111")).to be(true)
    end

    it 'should send email to find abnormal load and block outgoing email' do
      expect(CustomMailer).to receive(:post).once
      sample_user = Account.first.technicians.last
      described_class.new({"type" => "AbnormalLoad", "pod" => "US", "results" => "[{\"Count\":527,\"account_id\":\"#{@account.id}\",\"full_domain\":\"#{@account&.full_domain}\",\"model_name\":\"helpdesk_notes\",\"user_id\":\"#{sample_user.id}\"}]"}.symbolize_keys!).perform
    end

    it 'should verify if trial account user is getting blocked when reply/forward spam' do
      begin
        allow(CreAccountConstants).to receive(:account_ids).and_return([])
        BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
        sample_user = add_new_user(@account)
        allow_any_instance_of(CustomMailer).to receive(:post).and_return(true)
        allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return('notified')
        described_class.new({"type" => "ReplyForwardSpam", "pod" => "US", "results" => "[{\"Count\":101,\"account_id\":\"#{@account.id}\",\"full_domain\":\"#{@account&.full_domain}\",\"user_id\":\"#{sample_user.id}\",\"parent_id\":\"/api/_/tickets/123/reply\"}]"}.symbolize_keys!).perform
        expect(sample_user.reload.blocked?).to(eq(true))
        expect(BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)).to be true
      ensure
        BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
      end
    end

    it 'should verify if trial account user is already blocked when reply/forward spam' do
      begin
        BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
        sample_user = add_new_user(@account)
        sample_user.blocked = true
        sample_user.blocked_at = Time.parse("2200-01-01 00:00:00 UTC")
        sample_user.save(validate: false)
        described_class.new({"type" => "ReplyForwardSpam", "pod" => "US", "results" => "[{\"Count\":101,\"account_id\":\"#{@account.id}\",\"user_id\":\"#{sample_user.id}\",\"parent_id\":\"/api/_/tickets/123/reply\"}]"}.symbolize_keys!).perform
        expect(sample_user.reload.blocked?).to(eq(true))
        expect(BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)).to be true
      ensure
        BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
      end
    end

    it 'should verify if account is already whitelisted should not be taken any action when reply/forward spam' do
      described_class.whitelist_account_temporarily(@account.id, 86400)
      BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
      BaseRedis.set_key(Redis::RedisKeys.key(:spam_watch_temp_whitelist, @account.id), true)
      sample_user = add_new_user(@account)
      described_class.new({"type" => "ReplyForwardSpam", "pod" => "US", "results" => "[{\"Count\":101,\"account_id\":\"#{@account.id}\",\"user_id\":\"#{sample_user.id}\",\"parent_id\":\"/api/_/tickets/123/reply\"}]"}.symbolize_keys!).perform
      expect(sample_user.reload.blocked?).to(eq(false))
      expect(BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)).to be false
    end

    it 'should verify if spam type is invalid should not make any action' do
      BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
      sample_user = add_new_user(@account)
      described_class.new({"type" => "RandomText", "pod" => "US", "results" => "[{\"Count\":101,\"account_id\":\"#{@account.id}\",\"user_id\":\"#{sample_user.id}\",\"parent_id\":\"/api/_/tickets/123/reply\"}]"}.symbolize_keys!).perform
      expect(sample_user.reload.blocked?).to(eq(false))
      expect(BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)).to be false
    end

    it 'should verify if account which does not fall under active/trial account only user should be blocked when reply/forward spam' do
      allow_any_instance_of(Account).to(receive(:paid?).and_return(false))
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return('notified')
      BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
      sample_user = add_new_user(@account)
      described_class.new({"type" => "ReplyForwardSpam", "pod" => "US", "results" => "[{\"Count\":101,\"account_id\":\"#{@account.id}\",\"user_id\":\"#{sample_user.id}\",\"parent_id\":\"/api/_/tickets/123/reply\"}]"}.symbolize_keys!).perform
      expect(sample_user.reload.blocked?).to(eq(true))
      expect(BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)).to be false
    end

    it 'should verify if active account user is getting blocked when reply/forward spam' do
      allow_any_instance_of(Account).to(receive(:paid?).and_return(true))
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      allow_any_instance_of(CustomMailer).to receive(:post).and_return(true)
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_custom).and_return('notified')
      BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
      sample_user = add_new_user(@account)
      described_class.new({"type" => "ReplyForwardSpam", "pod" => "US", "results" => "[{\"Count\":101,\"account_id\":\"#{@account.id}\",\"full_domain\":\"#{@account&.full_domain}\",\"user_id\":\"#{sample_user.id}\",\"parent_id\":\"/api/_/tickets/123/reply\"}]"}.symbolize_keys!).perform
      expect(sample_user.reload.blocked?).to(eq(true))
      expect(BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)).to be false
    end

    it 'should send slack notification' do
      allow(BaseRedis).to receive(:key_exists?).and_call_original
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::BG_BLACKLIST_AUTOMTION_DRY_RUN).and_return(false)
      worker = described_class.new({"type" => "BGBlacklistOnError", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\",\"full_domain\":\"#{@account&.full_domain}\",\"queue\":\"default\"}]"}.symbolize_keys!)
      allow(worker).to receive(:send_block_notification_to_support)
      expect(worker).to receive(:send_block_notification_to_support)
      worker.perform
    end

    it 'should send slack notification for blocking ip' do
      worker = described_class.new({"type" => "ControllerIpSpam", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\",\"full_domain\":\"#{@account&.full_domain}\",\"ip\":\"123.123.123.123\"}]"}.symbolize_keys!)
      allow(worker).to receive(:send_block_notification_to_support)
      expect(worker).to receive(:send_block_notification_to_support)
      worker.perform
    end

    it 'should send slack notification for spam' do
      sample_user = add_new_user(@account)
      worker = described_class.new({"type" => "Spam", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\",\"full_domain\":\"#{@account&.full_domain}\",\"user_id\":\"#{sample_user.id}\"}]"}.symbolize_keys!)
      allow(worker).to receive(:send_block_notification_to_support)
      expect(worker).to receive(:send_block_notification_to_support)
      worker.perform
    end

    it 'should send slack notification for queue blacklist' do
      worker = described_class.new({"type" => "BGBlacklistOnError", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\",\"full_domain\":\"#{@account&.full_domain}\",\"queue\":\"default\"}]"}.symbolize_keys!)
      allow(worker).to receive(:send_block_notification_to_support)
      expect(worker).to receive(:send_block_notification_to_support)
      worker.perform
    end

    it 'should send slack notification for account outgoing' do
      worker = described_class.new({"type" => "TicketCreateSpam", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\",\"full_domain\":\"#{@account&.full_domain}\",\"queue\":\"default\"}]"}.symbolize_keys!)
      allow(worker).to receive(:send_block_notification_to_support)
      expect(worker).to receive(:send_block_notification_to_support)
      worker.perform
    end

    it 'should send slack notification for account outgoing reply forward' do
      sample_user = add_new_user(@account)
      worker = described_class.new({"type" => "ReplyForwardSpam", "pod" => "US", "results" => "[{\"Count\":265,\"account_id\":\"#{@account.id}\",\"full_domain\":\"#{@account&.full_domain}\",\"user_id\":\"#{sample_user.id}\"}]"}.symbolize_keys!)
      allow(worker).to receive(:send_block_notification_to_support)
      expect(worker).to receive(:send_block_notification_to_support)
      worker.perform
    end

  end

end
