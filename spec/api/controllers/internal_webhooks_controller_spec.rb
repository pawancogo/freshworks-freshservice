# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Rails/HttpPositionalArguments
require 'spec_helper'
RSpec.describe InternalWebhooksController, type: :controller, v2_controller: true do
  before do
    setup
    @request.headers["Authorization"] = "Basic #{AdminApiConfig["internal_webhook_secret_key"]}"
  end
  it 'test custom mailbox lambda with custom mailbox failure event', :sidekiq_testing_disable do
    count = Sidekiq::Queue.new('heavyjob_poller').size
    account = Account.last.make_current
    messages = [{ pod_info: 'us', account_id: account.id, folder: 'inbox', status: 'failed', type: 'IMAP', user_name: 'Custom', to_email: ("testcomhelp@#{account.full_domain}"), mailbox_id: 1, message: 'Unable to fetch', mail_type: 'INCOMING', protocol_type: 'IMAP' , error: ({ code: 547, message: 'Unable to fetch' }) }]
    post(:custom_mailbox_lambda,  params: { messages: messages })
    current = Sidekiq::Queue.new('heavyjob_poller').size
    assert_response(200)
    expect((current - count)).to(eq(1))
  end
  it 'test custom mailbox lambda with outgoing email failure event', :sidekiq_testing_disable do
    count = Sidekiq::Queue.new('heavyjob_poller').size
    account = Account.last.make_current
    messages = [{ account_id: account.id, ticket_id: 1, note_id: 1, to_email: Faker::Internet.email, email_type: 'new_ticket', event: 'dropped', 'smtp-id': "<#{SecureRandom.hex(24)}>", internal_code: 'FW.SMTP.OUT.6.002', mail_type: 'OUTGOING' }]
    post(:custom_mailbox_lambda,  params: { messages: messages })
    current = Sidekiq::Queue.new('heavyjob_poller').size
    assert_response(200)
    expect((current - count)).to(eq(1))
  end
  it 'test custom mailbox lambda with default mailbox rate limit warn' do
    Sidekiq::Testing.disable! do
      count = Sidekiq::Queue.new('heavyjob_poller').size
      account = Account.last.make_current
      messages = [{pod_info: 'us', consumer_key: 'all_mails', account_id: account.id, mail_provider: 'FRESH_MAIL', resource: 'TRL_OUTGOING', usage: 85.0, event: 'tier_rate_limit_warn', tier_id: 2, applicationId: 1, timestamp: 1635514876217}]
      post(:custom_mailbox_lambda,  params: { messages: messages })
      current = Sidekiq::Queue.new('heavyjob_poller').size
      assert_response(200)
      expect((current - count)).to(eq(0))
    end
  end
  it 'test custom mailbox lambda with default mailbox rate limited error' do
    Sidekiq::Testing.disable! do
      count = Sidekiq::Queue.new('heavyjob_poller').size
      account = Account.last.make_current
      messages = [{pod_info: 'us', consumer_key: 'all_mails', account_id: account.id, mail_provider: 'FRESH_MAIL', resource: 'TRL_OUTGOING', block_duration: 300, event: 'tier_rate_limited', tier_id: 2, applicationId: 1, timestamp: 1635514876217}]
      post(:custom_mailbox_lambda,  params: { messages: messages })
      current = Sidekiq::Queue.new('heavyjob_poller').size
      assert_response(200)
      expect((current - count)).to(eq(1))
    end
  end
  it 'test custom mailbox lambda with default mailbox rate limited error with multiple hits' do
    Sidekiq::Testing.disable! do
      account = Account.last.make_current
      messages = [{pod_info: 'us', consumer_key: 'all_mails', account_id: account.id, mail_provider: 'FRESH_MAIL', resource: 'TRL_OUTGOING', block_duration: 300, event: 'tier_rate_limited', tier_id: 2, applicationId: 1, timestamp: 1635514876217}]
      redis_key = Redis::RedisKeys::EMAIL_FUP_RATE_LIMIT_NOTIFICATION % { account_id: account.id, event: 'tier_rate_limited' }
      BaseRedis.set_key(redis_key, true)
      count = Sidekiq::Queue.new('heavyjob_poller').size
      post(:custom_mailbox_lambda,  params: { messages: messages })
      current = Sidekiq::Queue.new('heavyjob_poller').size
      assert_response(200)
      expect((current - count)).to(eq(0))
      BaseRedis.remove_key(redis_key)
    end
  end
  it 'test custom mailbox lambda without rate limited event' do
    Sidekiq::Testing.disable! do
      count = Sidekiq::Queue.new('heavyjob_poller').size
      account = Account.last.make_current
      messages = [{pod_info: 'us', consumer_key: 'all_mails', account_id: account.id, mail_provider: 'FRESH_MAIL', resource: 'TRL_OUTGOING', usage: 85.0, tier_id: 2, applicationId: 1, timestamp: 1635514876217}]
      post(:custom_mailbox_lambda,  params: { messages: messages })
      current = Sidekiq::Queue.new('heavyjob_poller').size
      assert_response(200)
      expect((current - count)).to(eq(0))
    end
  end
  it 'spam watcher for spam' do
    account = Account.last
    user = account.all_users.last
    parent_id = 1
    count = 100
    model_name = "helpdesk_notes"
    pod = "US"
    params = { :results => ("[{\"Count\":#{count},\"account_id\":\"#{account.id}\",\"model_name\":\"#{model_name}\",\"user_id\":\"#{user.id}\",\"parent_id\":\"#{parent_id}\"}]"), :type => "Spam", :pod => pod }
    post(:spam_watcher, construct_params(params))
    assert_response(200)
    expect(user.reload.blocked?).to(eq(true))
  end
  it "spam watcher for spam whitelisted account" do
    account = Account.last
    user = account.all_users.last
    parent_id = 1
    count = 100
    model_name = "helpdesk_notes"
    pod = "US"
    params = { :results => ("[{\"Count\":#{count},\"account_id\":\"#{account.id}\",\"model_name\":\"#{model_name}\",\"user_id\":\"#{user.id}\",\"parent_id\":\"#{parent_id}\"}]"), :type => "Spam", :pod => pod }
    SpamWatcher::MonitorAlerts.whitelist_account_temporarily(account.id, 86400)
    post(:spam_watcher, construct_params(params))
    assert_response(200)
    expect(user.reload.blocked?).to(eq(false))
  end
  it "spam watcher for spam paying account" do
    allow_any_instance_of(Account).to(receive(:paid?).and_return(true))
    account = Account.last
    user = account.technicians.last
    parent_id = 1
    count = 100
    model_name = "helpdesk_notes"
    pod = "US"
    params = { :results => ("[{\"Count\":#{count},\"account_id\":\"#{account.id}\",\"model_name\":\"#{model_name}\",\"user_id\":\"#{user.id}\",\"parent_id\":\"#{parent_id}\"}]"), :type => "Spam", :pod => pod }
    BaseRedis.remove_key(Redis::RedisKeys.key(:spam_watch_temp_whitelist, account.id))
    UnblockUser.drain
    post(:spam_watcher, construct_params(params))
    assert_response(200)
    expect(user.reload.blocked?).to(eq(true))
    expect(UnblockUser.jobs.size).to(eq(1))
    UnblockUser.drain
    expect(UnblockUser.jobs.size).to(eq(0))
    expect(user.reload.blocked?).to(eq(false))

  end
  it 'spam watcher for permanent blocking' do
    allow_any_instance_of(Account).to(receive(:paid?).and_return(false))
    account = Account.last
    user = account.technicians.last
    params = { results: ("[{\"Count\":100,\"account_id\":\"#{account.id}\",\"model_name\":\"helpdesk_notes\",\"user_id\":\"#{user.id}\",\"parent_id\":\"1\"}]"), type: 'Spam', pod: 'US' }
    BaseRedis.remove_key(Redis::RedisKeys.key(:spam_watch_temp_whitelist, account.id))
    UnblockUser.drain
    post(:spam_watcher, params: controller_params[:params].merge!(params))
    assert_response(200)
    expect(user.reload.blocked?).to(eq(true))
    expect(user.reload.blocked_at).to(eq(ContactConstants::PERMANENT_BLOCKED_AT))
    expect(UnblockUser.jobs.size).to(eq(0))
  end
  it 'spam watcher for temporary blocking' do
    allow_any_instance_of(Account).to(receive(:paid?).and_return(true))
    account = Account.last
    user = account.technicians.last
    params = { results: ("[{\"Count\":100,\"account_id\":\"#{account.id}\",\"model_name\":\"helpdesk_notes\",\"user_id\":\"#{user.id}\",\"parent_id\":\"1\"}]"), type: 'Spam', pod: 'US' }
    BaseRedis.remove_key(Redis::RedisKeys.key(:spam_watch_temp_whitelist, account.id))
    UnblockUser.drain
    post(:spam_watcher, params: controller_params[:params].merge!(params))
    assert_response(200)
    expect(user.reload.blocked?).to(eq(true))
    expect(user.reload.blocked_at).to(eq(ContactConstants::TEMPORARY_BLOCKED_AT))
    expect(UnblockUser.jobs.size).to(eq(1))
    UnblockUser.drain
    expect(UnblockUser.jobs.size).to(eq(0))
    expect(user.reload.blocked?).to(eq(false))
  end
  it "spam watcher for abnormal load" do
    account = Account.last
    user = account.all_users.last
    parent_id = 1
    count = 100
    model_name = "helpdesk_tickets"
    pod = "US"
    params = { :results => ("[{\"Count\":#{count},\"account_id\":\"#{account.id}\",\"model_name\":\"#{model_name}\",\"user_id\":\"#{user.id}\"}]"), :type => "AbnormalLoad", :pod => pod }
    post(:spam_watcher, construct_params(params))
    assert_response(200)
  end
  it "spam watcher for abnormal load email looping" do
    account = Account.last
    user = create_dummy_customer
    user.update(:email => account.email_configs.first.reply_email)
    parent_id = 1
    count = 100
    model_name = "helpdesk_tickets"
    pod = "US"
    params = { :results => ("[{\"Count\":#{count},\"account_id\":\"#{account.id}\",\"model_name\":\"#{model_name}\",\"user_id\":\"#{user.id}\"}]"), :type => "AbnormalLoad", :pod => pod }
    post(:spam_watcher, construct_params(params))
    assert_response(200)
  end
  it "spam watcher new account solution spam" do
    account = create_test_account("solutionsspam")
    user = account.all_users.last
    count = 100
    model_name = "solution_articles"
    pod = "US"
    params = { :results => ("[{\"Count\":#{count},\"account_id\":\"#{account.id}\",\"model_name\":\"#{model_name}\",\"user_id\":\"#{user.id}\"}]"), :type => "NewAccountSpam", :pod => pod }
    post(:spam_watcher, construct_params(params))
    assert_response(200)
  end
  it "spam watcher for controller ip spam" do
    account = Account.first
    user = account.all_users.last
    ips = GlobalBlacklistedIp.first
    ips.ip_list = []
    ips.save!
    ip = "192.1.1.1"
    controller = "Support::TicketsController"
    action = "create"
    count = 100
    pod = "US"
    params = { :results => ("[{\"Count\":#{count},\"account_id\":\"#{account.id}\",\"action\":\"#{action}\",\"controller\":\"#{controller}\",\"ip\":\"#{ip}\"}]"), :type => "ControllerIpSpam", :pod => pod }
    post(:spam_watcher, construct_params(params))
    assert_response(200)
    assert_includes(GlobalBlacklistedIp.first.ip_list, ip)
  end
  it "spam watcher for ticket create spam" do
    account = Account.first
    pod = "US"
    count = 100
    params = { results: ("[{\"count\":#{count},\"account_id\":\"#{account.id}\"}]"), type: 'TicketCreateSpam', pod: pod }
    subscription = account.subscription
    subscription.state = "trial"
    subscription.save
    email_notification = account.email_notifications.first
    email_notification.touch
    post(:spam_watcher, construct_params(params))
    assert_response(200)
    assert_includes(BaseRedis::SpamWatcher.smembers(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS), account.id.to_s)
  end

  describe 'haystack_spam_watcher' do
    it 'should not process alert from sumo when deprecation enabled' do
      BaseRedis.set_key(Redis::RedisKeys::FS_SUMO_DEPRECATION, true)
      account = Account.first
      ips = GlobalBlacklistedIp.first
      ips.ip_list = []
      ips.save!
      ip = '192.1.1.2'
      controller = 'Support::TicketsController'
      action = 'create'
      count = 100
      pod = 'US'
      params = { results: ("[{\"Count\":#{count},\"account_id\":\"#{account.id}\",\"action\":\"#{action}\",\"controller\":\"#{controller}\",\"ip\":\"#{ip}\"}]"), type: 'ControllerIpSpam', pod: pod }
      post(:spam_watcher, params: controller_params.merge!(params))
      assert_response(200)
      expect(GlobalBlacklistedIp.first.ip_list).to be_eql([])
      BaseRedis.remove_key(Redis::RedisKeys::FS_SUMO_DEPRECATION)
    end

    it 'should not process alert from haystack when deprecation not enabled' do
      BaseRedis.remove_key(Redis::RedisKeys::FS_SUMO_DEPRECATION)
      ip = '192.1.1.3'
      account = Account.last
      ips = GlobalBlacklistedIp.first
      ips.ip_list = []
      ips.save!
      params = {"alerts": [{
          "labels": {
          "custom_type": 'ControllerIpSpam',
          "query_key": "#{ip},#{account.id},Support::TicketsController,create",
          "query_key_fields": 'ip,a,c,acn',
          "region": 'eu-central-1'
          },
          "annotations": {
            "description": "{'elastalert_rule': 'freshservice_sumo_spam_watch_unauthenticated_support_tickets_create', 'alert_criteria': 'At least 100 events occurred between 2024-04-08 22:51 UTC and 2024-04-08 22:56 UTC\\n\\n', '@timestamp': '2024-04-08T22:56:26.482694Z', 'count': '101', 'ip,a,c,acn': '85.209.11.20,279119,Support::TicketsController,create', 'num_hits': '2', 'num_matches': '1'}"
          }
        }
      ]}
      post(:haystack_spam_watcher, params: controller_params.merge!(params))
      assert_response(200)
      expect(GlobalBlacklistedIp.first.ip_list).to be_eql([])
    end

    it 'type of ControllerIpSpam' do
      BaseRedis.set_key(Redis::RedisKeys::FS_SUMO_DEPRECATION, true)
      ip = '192.1.1.3'
      account = Account.last
      ips = GlobalBlacklistedIp.first
      ips.ip_list = []
      ips.save!
      params = {"alerts": [{
          "labels": {
          "custom_type": 'ControllerIpSpam',
          "query_key": "#{ip},#{account.id},Support::TicketsController,create",
          "query_key_fields": 'ip,a,c,acn',
          "region": 'eu-central-1'
          },
          "annotations": {
            "description": "{'elastalert_rule': 'freshservice_sumo_spam_watch_unauthenticated_support_tickets_create', 'alert_criteria': 'At least 100 events occurred between 2024-04-08 22:51 UTC and 2024-04-08 22:56 UTC\\n\\n', '@timestamp': '2024-04-08T22:56:26.482694Z', 'count': '101', 'ip,a,c,acn': '85.209.11.20,279119,Support::TicketsController,create', 'num_hits': '2', 'num_matches': '1'}"
          }
        }
      ]}
      post(:haystack_spam_watcher, params: controller_params.merge!(params))
      assert_response(200)
      assert_includes(GlobalBlacklistedIp.first.ip_list, ip)
      BaseRedis.remove_key(Redis::RedisKeys::FS_SUMO_DEPRECATION)
    end
  end

  private
  def tailed_log
    log_file = ENV["RAILS_ENV"].eql?("test") ? ("test.log") : ("staging.log")
    `tail -n 100 "#{Rails.root}/log/#{log_file}"`
  end
end
