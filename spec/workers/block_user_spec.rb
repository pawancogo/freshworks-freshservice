# frozen_string_literal: true
require 'spec_helper'

RSpec.describe BlockUser do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  it { is_expected.to be_retryable 0 }

  it { is_expected.to be_processed_in :scripts }

  describe "Block User" do

    before_all do
      @account.make_current
    end

    it 'should block requester with blacklisted domain' do
      new_domain = AccountConstants::SPAM_EMAIL_EXACT_REGEX.to_s.split("|")[1]
      new_domain = "#{new_domain}.com"

      name = Faker::Lorem.characters(number: 10)
      BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::BLACKLISTED_SPAM_DOMAINS, new_domain)
      BaseRedis::SpamWatcher.rpush(Itil::RedisKeys::RESTRICTED_SIGNUP_DOMAINS, new_domain)
      @user = add_new_user(@account, email: "#{name}@#{new_domain}")

      BlockUser.drain
      expect(@user.reload.blocked?).to be_eql(true)
    end

    it 'should block requester with partly blacklisted domain' do
      new_domain = AccountConstants::SPAM_EMAIL_EXACT_REGEX.to_s.split("|")[1]
      new_domain = "#{new_domain}.com"

      name = Faker::Lorem.characters(number: 10)
      BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::BLACKLISTED_SPAM_DOMAINS, new_domain)
      BaseRedis::SpamWatcher.rpush(Itil::RedisKeys::RESTRICTED_SIGNUP_DOMAINS, new_domain)

      user_domain = "aaa.#{new_domain}"
      @user = add_new_user(@account, email: "#{name}@#{user_domain}")

      BlockUser.drain
      expect(@user.reload.blocked?).to be_eql(true)
    end

    it 'should not block requester with blacklisted domain if domain whitelisted at account level' do
      new_domain = AccountConstants::SPAM_EMAIL_EXACT_REGEX.to_s.split("|")[1]
      new_domain = "#{new_domain}.com"

      name = Faker::Lorem.characters(number: 10)

      account_whitelist_dmn_key = Redis::RedisKeys.key(:account_whitelisted_spam_domains, @account.id)
      BaseRedis::SpamWatcher.sadd(account_whitelist_dmn_key, new_domain)
      BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::BLACKLISTED_SPAM_DOMAINS, new_domain)
      BaseRedis::SpamWatcher.rpush(Itil::RedisKeys::RESTRICTED_SIGNUP_DOMAINS, new_domain)
      @user = add_new_user(@account, email: "#{name}@#{new_domain}")

      BlockUser.drain
      expect(@user.reload.blocked?).to be_eql(false)
    end
  end
end
