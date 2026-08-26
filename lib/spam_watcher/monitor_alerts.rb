# frozen_string_literal: true

class SpamWatcher::MonitorAlerts
  include SlackNotificationHelper

  class << self

    def temporarily_whitelisted?(account_id)
      BaseRedis.key_exists?(Redis::RedisKeys.key(:spam_watch_temp_whitelist, account_id))
    end

    def whitelist_temporarily!(account_id, duration)
      key = Redis::RedisKeys.key(:spam_watch_temp_whitelist, account_id)
      BaseRedis.set_key(key, 1)
      BaseRedis.set_expiry(key, duration)
    end

    SpamWatcher::SpamConstants::WHITELIST_ENTITIES.each do |method|
      define_method :"temporarily_whitelisted_#{method}?" do |id| # temporarily_whitelisted_account?, temporarily_whitelisted_user?
        BaseRedis::SpamWatcher.key_exists?(Redis::RedisKeys.key(:"temp_#{method}_whitelist", id))
      end
    end

    SpamWatcher::SpamConstants::WHITELIST_ENTITIES.each do |method|
      define_method :"whitelist_#{method}_temporarily" do |id, duration| # whitelist_account_temporarily, whitelist_user_temporarily
        key = Redis::RedisKeys.key(:"temp_#{method}_whitelist", id)
        result = BaseRedis::SpamWatcher.set_key_and_expiry(key, 1, duration)
        result ? 'success' : 'error'
      end
    end

    SpamWatcher::SpamConstants::WHITELIST_ENTITIES.each do |method|
      define_method :"whitelisted_#{method}?" do |id| # whitelisted_account?, whitelisted_user?
        (BaseRedis::SpamWatcher.sismember?("Redis::RedisKeys::PERMANENT_WHITELIST_#{method.upcase}_SET".constantize, id)) || (BaseRedis::SpamWatcher.key_exists?(Redis::RedisKeys.key(:"temp_#{method}_whitelist", id)))
      end
    end

    SpamWatcher::SpamConstants::WHITELIST_ENTITIES.each do |method|
      define_method :"whitelist_#{method}" do |id| # whitelist_account, whitelist_user
        BaseRedis::SpamWatcher.sadd("Redis::RedisKeys::PERMANENT_WHITELIST_#{method.upcase}_SET".constantize, id)
        return 'success'
      end
    end

    SpamWatcher::SpamConstants::WHITELIST_ENTITIES.each do |method|
      define_method :"remove_#{method}_from_whitelist" do |id| # remove_user_from_whitelist, remove_account_from_whitelist
        result1 = BaseRedis::SpamWatcher.srem("Redis::RedisKeys::PERMANENT_WHITELIST_#{method.upcase}_SET".constantize, id)
        result2 = (BaseRedis::SpamWatcher.remove_key(Redis::RedisKeys.key(:"temp_#{method}_whitelist", id)) == 1)
        (result1 || result2) ? 'success' : 'error'
      end
    end
  end

  attr_reader :params, :alerts, :forget_user

  def initialize(params)
    @params = params
    @alerts = params[:results]
    @alerts = JSON.parse(params[:results]) unless params[:haystack_alert]
    @forget_user = 'forget_user'.freeze
  end

  def perform
    if params[:type].eql?("Spam")
      handle_spam
    elsif params[:type].eql?("AbnormalLoad")
      handle_load
    elsif params[:type].eql?("NewAccountSpam")
      handle_new_account_spam
    elsif params[:type].eql?("ControllerIpSpam")
      handle_ip_spam
    elsif params[:type].eql?("BGBlacklistOnError") || params[:type].eql?("SpikeInJobResponse")
      handle_bg_blacklist(params[:type])
    elsif params[:type].eql?("TicketCreateSpam")
      # This will be triggered from sumologic
      # Triggered when single account is creating more than 70 tickets in 1 minute more than once in last 5 minutes
      handle_ticket_create_spam
    elsif params[:type].eql?("EmailLooping")
      # This will be triggered from sumologic
      # Triggered when single user is creating more than 2000 tickets / notes in 5 minute via email
      handle_email_looping_ticket_create_spam
    elsif params[:type].eql?("ForgetUserAddSlowQueue")
      # This will be triggered from sumologic
      # Triggered when forget user call from one account is greater than 1000.
      # This is done because when deleting notes in ticket this is causing CPU utilisation in weekend
      add_forget_user_queue_to_slow_queue
    elsif params[:type].eql?("ReplyForwardSpam")
      # This will be triggered from haystack log alerts when more number of
      # reply and forward emails sent from same user on same ticket
      handle_reply_forward_spam
    end
  end

  private

  # when an abnormally large amount of entities are created.
  # > 100 child objects created / parent in last 5 mins
  # block user. temporarily(30 mins) if he's an agent.
  def handle_spam
    around_block do |account_id, user_id, alert|
      return if self.class.whitelisted_account?(account_id) || self.class.whitelisted_user?(user_id)
      Account.fetch_by_id(account_id).make_current
      user = User.find(user_id)
      return if user.blocked?

      temp_block = Account.current.paid?

      block_user(account_id, user, alert, temp_block)
    end
  end

  # when an abnormally large amount of reply and forward created from same user for same ticket
  # For free and trial accounts - we will block user and outgoing emails
  # For paid acounts - User will be blocked and send email to devops
  def handle_reply_forward_spam
    around_block do |account_id, user_id, alert|
      return if self.class.whitelisted_account?(account_id) || self.class.whitelisted_user?(user_id)
      Account.fetch_by_id(account_id).make_current
      user = User.find(user_id)

      block_user(account_id, user, alert, false, "sending more number of reply and forward spam mails") unless user.blocked?
      count = alert['Count'] || alert['count']
      block_account_outgoing_reply_forward_spam(account_id, count)
    end
  end

  # Spam like, but tolerable. If repeated, to be blocked manually upon verification by SOC team.
  # user will be blocked if the email is same as email config of this account. User blocked here wont be automatically unblocked
  # ~ 400 objects created in last 15 mins.
  def handle_load
    around_block do |account_id, user_id, alert|

      Account.fetch_by_id(account_id).make_current
      user = User.find(user_id)

      model_name = alert['model_name']
      return block_user(account_id, user, alert) if email_looping?(user)
      return if self.class.whitelisted_account?(account_id) || self.class.whitelisted_user?(user_id)

      subject = "FS : #{pod} : SW_AL : #{model_name} : #{account_id} : #{user_id}"
      content = %Q(
      [SumoLogic Automation] has encountered the following user(#{user_id}) from account(#{account_id}).
      To block or delete the user, please visit the url <a href="#{spam_url(user_id, model_name, account_id)}">here.</a>
      <br>type: #{model_name}\r\n<br>account_id: #{account_id}\r\n<br>user_id: #{user_id}
      )
      CustomMailer.post(subject: subject, content: content).deliver_custom
    end
  end

  # new accounts creating too many objects(solution articles) for phishing like attacks.
  def handle_new_account_spam
    around_block do |account_id, user_id, alert|
      return if self.class.whitelisted_account?(account_id) || self.class.whitelisted_user?(user_id)
      account = Account.fetch_by_id(account_id).make_current
      return if(account.paying? || ((Time.now - 2.days).to_i - account.created_at.to_i) > 0)

      count = alert['Count'] || alert['count']
      model_name = alert['model_name']

      # block account
      account.block_account
      message = "[SumoLogic Automation] Blocked Account with id #{account.id}, due to #{count} creation of #{model_name}"
      Rails.logger.info message

      # notify people
      SubscriptionNotifier.admin_spam_watcher_blocked(account).deliver_custom
      FreshdeskErrorsMailer.spam_blocked_alert({
        subject: "[SumoLogic Automation #{pod}] Blocked Account with id #{account.id}, due to #{count} creation of #{model_name}",
        additional_info: {
          account_id: account.id,
          full_domain: account.full_domain,
          signature: "[SumoLogic Automation]"
        }
      }).deliver_custom
      send_block_notification_to_support({
        account_id: account_id,
        full_domain: account.full_domain,
        user_id: user_id,
        message: message,
        entity: 'Account'
      })
    end
  end

  def handle_ip_spam
    alerts.each do |alert|
      newrelic_begin_rescue(params) do
        ip = alert['ip']
        count = alert['Count'] || alert['count']
        account_id = alert['account_id']
        controller = alert['controller']
        action = alert['action']
        block_ip(ip, account_id, count, controller, action)
      end
    end
  end

  def handle_bg_blacklist(type)
    alerts.each do |alert|
      newrelic_begin_rescue(params) do
        queue = alert['queue']
        account = alert['account_id']
        count = alert['count']
        timeslice = alert['_timeslice']
        blacklist_queue(queue, account, count, timeslice, type) if account
      end
    end
  end

  def handle_ticket_create_spam
    alerts.each do |alert|
      newrelic_begin_rescue(params) do
        account = alert['account_id']
        count = alert['count']
        block_account_outgoing(account, count)
      end
    end
  end

  # recently we are noticing email looping for tickets / notes
  # in between multiple accounts. Where multiple accounts of
  # same org has user email in one account and helpdesk_email
  # as same in another account (like sandbox / multi dept account)
  # so we're writing this logic to block such a user in case
  # we receive alert for > 2000 tickets / notes created within
  # 5 minutes via email alone, we're putting sumologic query for
  # that layer alone to check for email source alone.
  # user blocked here wont be unblocked automatically, since this
  # looping is due to helpdesk email configuration, so unblocking
  # after 5 minutes will again create looping when new tickets created.
  def handle_email_looping_ticket_create_spam
    around_block do |account_id, user_id, alert|
      Account.fetch_by_id(account_id).make_current
      user = User.find(user_id)
      return if user.blocked?
      block_user(account_id, user, alert, false, "multi account email looping")
    end
  end

  def add_forget_user_queue_to_slow_queue
    alerts.each do |alert|
      begin
        account_id = alert['account_id']
        Sharding.select_shard_of(account_id) do
          account = Account.fetch_by_id(account_id).make_current
          account_additional_settings = account.account_additional_settings_from_cache
          slow_queues = account_additional_settings.additional_settings[:sidekiq_slow]
          slow_queues.append(forget_user) if !slow_queues.nil? && !slow_queues.include?(forget_user)
          slow_queues = [forget_user] if slow_queues.nil?
          account.account_additional_settings.additional_settings[:sidekiq_slow] = slow_queues
          account.account_additional_settings.save!
        end
        BaseRedis.sadd(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, account_id)
      rescue DomainNotReady
        Rails.logger.tagged(:SPAM_WATCHER) { Rails.logger.info("Shard blocked - #{account_id}") }
      rescue ActiveRecord::RecordNotFound
        Rails.logger.tagged(:SPAM_WATCHER) { Rails.logger.info("Shard not found - #{account_id}") }
      rescue => e
        NewRelic::Agent.notice_error(e)
      end
    end
  end

  def block_user(account_id, user, alert, temp = false, source = nil)
    user.blocked = true
    # to differentiate between spamwatcher blocking vs regular blocking
    # Time difference is to identify temporary vs permanent blocking for spamwatcher
    user.blocked_at = temp ? ContactConstants::TEMPORARY_BLOCKED_AT : ContactConstants::PERMANENT_BLOCKED_AT
    return unless user.save(validate: false)
    count = alert['Count'] || alert['count']
    model_name = alert['model_name'] || "helpdesk_notes"
    model_id = alert['parent_id']
    extras = model_id ? " for parent(#{model_id})" : ''

    subject = "[SumoLogic Automation #{pod}] Blocked User #{user.id} for suspicious spamming"
    content = "Blocked user(#{user.id}) with email(#{user.email}) from account(#{account_id})"
    content = "#{content} for 5 minutes" if temp
    content = "#{content} due to creation of #{count} #{model_name}#{extras}."
    slack_content = content
    content = %Q(
    #{content}
    To unblock the user or verify, please visit the url <a href="#{spam_url(user.id, model_name, account_id)}">here.</a>
    )

    if source
      subject = "#{subject} due to #{source}"
      content = "#{content} due to #{source}"
    end

    Rails.logger.info "[SumoLogic Automation] Blocked User #{user.id} account #{account_id} for suspicious spamming"
    blocking_type = temp ? "temporary" : "permanent"
    user_type = user.agent? ? "Agents" : "Requester"
    CustomMailer.post(to: Helpdesk::EMAIL[:from], subject: subject, content: content).deliver_custom
    SidekiqWorker.enqueue_in(5.minutes, UnblockUser, {user_id: user.id}) if temp
    SpamWatcher.new(account_id: account_id, user_id: user.id, type: blocking_type, spam_activity: content, user_type: user_type, spam_watcher_model: model_name, blocked_at: Time.now.utc).save
    send_block_notification_to_support({
      account_id: account_id,
      full_domain: Account.current.full_domain,
      user_id: user.id,
      temp: temp,
      message: slack_content,
      entity: 'User'
    })
  end

  def block_ip(ip, account_id, count, controller, action)
    return if GlobalBlacklistedIp.whitelisted_ip?(ip)
    item = GlobalBlacklistedIp.first
    item.ip_list << ip
    item.save!

    Rails.logger.info "[SumoLogic Automation] BlackListed IP #{ip} for making #{count} requests to #{controller}##{action} for account_id #{account_id}"
    subject = "FS : #{pod} : Blacklisted IP : #{ip} , Acc id : #{account_id}"
    content = %Q(
    [SumoLogic Automation] has blacklisted the IP(#{ip}) for making #{count} requests to #{controller}##{action} for account_id(#{account_id})
    )
    CustomMailer.post(to: Helpdesk::EMAIL[:devops_email], subject: subject, content: content).deliver_custom
    account_url = ''
    Sharding.select_shard_of(account_id) do
      Account.find(account_id).make_current
      account_url = Account.current.full_domain
      Account.reset_current_account
    end
    send_block_notification_to_support({
      account_id: account_id,
      full_domain: account_url,
      ip: ip,
      message: content.strip,
      entity: 'IP Address'
    })
  end

  def blacklist_queue(queue, account_id, count, timeslice, type)
    if BaseRedis.key_exists?(Redis::RedisKeys::BG_BLACKLIST_AUTOMTION_DRY_RUN) # Send email alone on dry run mode
      send_email_to_devops(type, queue, account_id, count, timeslice)
    else
      Sharding.select_shard_of(account_id) do
        Account.fetch_by_id(account_id).make_current
        acc_add_settings = Account.current.account_additional_settings_from_cache
        existing_queues = acc_add_settings.additional_settings[:sidekiq].to_a
        if existing_queues && existing_queues.exclude?(queue)
          existing_queues << queue
          acc_add_settings.additional_settings[:sidekiq] = existing_queues
          if acc_add_settings.save
            message = "[SumoLogic Automation] BlackListed queue #{queue} for account #{account_id}"
            Rails.logger.info message
            send_email_to_devops(type, queue, account_id, count, timeslice)
            send_block_notification_to_support({
              account_id: account_id,
              full_domain: Account.current.full_domain,
              queue: queue,
              message: message,
              entity: 'Sidekiq Queue'
            })
          end
        end
      end
    end
  end

  def block_account_outgoing(account_id, count)
    Sharding.select_shard_of(account_id) do
      return if BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account_id)

      # Check accout status and account created is within 10 days
      Account.fetch_by_id(account_id).make_current
      subscription = Account.current.subscription_from_cache

      return if Account.current.created_at < 10.days.ago || !subscription.state.eql?("trial")

      # Check is email notification or portal is updated
      email_notification_updated = Account.current.email_notifications.detect { |notification| notification.created_at != notification.updated_at }
      portal_updated = Account.current.portals.detect { |portal| portal.created_at != portal.updated_at }

      return if email_notification_updated.nil? && portal_updated.nil?

      # Block outgoing if all above are true
      Rails.logger.info "[SumoLogic Automation] Block outgoing emails for account - #{Account.current.id} with status not in trail and created less than 10 days"
      BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, Account.current.id)

      # Notify NOC and devops about this to check and block account
      subject = "FS : Spam Ticket Creation - #{pod} - #{account_id} - Check and Block account"
      content = %Q(
      [SumoLogic Automation] has blocked outgoing for account #{account_id} for creating #{count} tickets in one minute. Please check is this spam and block account If Needed.\n
      Account URL - https://#{AppConfig['freshops_domain']}/accounts/#{account_id}
      )
      account_url = Account.current.full_domain
      Account.reset_current_account
      CustomMailer.post(to: Helpdesk::EMAIL[:devops_email], subject: subject, content: content).deliver_custom
      send_block_notification_to_support({
        account_id: account_id,
        full_domain: account_url,
        message: content.strip,
        entity: 'Outgoing Emails'
      })
    end
  end

  def block_account_outgoing_reply_forward_spam(account_id, count)
    Sharding.select_shard_of(account_id) do
      return if BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account_id)
      Account.fetch_by_id(account_id).make_current
      subscription = Account.current.subscription_from_cache

      # Block account outgoing email for trial and free accounts
      # Send email to devops for paid accounts
      if subscription.trial? || subscription.free?
        message = "[SumoLogic Automation] Block outgoing emails for account - #{Account.current.id} with subscription - #{subscription.state} for #{count} reply/forward email sent to same ticket id"
        Rails.logger.info message
        BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, Account.current.id)
        send_block_notification_to_support({
          account_id: account_id,
          full_domain: Account.current.full_domain,
          message: message,
          entity: 'Outgoing Emails'
        })
      elsif Account.current.paid?
        subject = "FS : Spam Reply/Forward in same ticket - #{pod} - #{account_id} - Check and Block account"
        content = %Q(
        [SumoLogic Automation] Suspicious account #{account_id} for creating #{count} reply/forward in one ticket. Please check is this spam and block account outgoing emails if needed. \n\n.
        Account URL - https://#{AppConfig['freshops_domain']}/accounts/#{account_id}
        )
        Account.reset_current_account
        CustomMailer.post(to: Helpdesk::EMAIL[:devops_email], subject: subject, content: content).deliver_custom
      end
    end
  end

  def email_looping?(user)
    Account.current.email_configs.pluck(:reply_email).any? { |reply_email| reply_email.casecmp(user.email).zero? }
  end

  def spam_url(user_id, table, account_id = nil)
    "https://#{AppConfig['freshops_domain']}/spam_watch/get_spam_details/#{PodConfig['CURRENT_POD']}/#{account_id}/#{get_type(table)}?user_id=#{user_id}"
  end

  def get_type(type)
    type.eql?("itil_notes") ? "ITIL%20Notes" : type.split("_").last.capitalize
  end

  def bg_blacklist_reason(type)
    case type
    when "BGBlacklistOnError"
      "More than 50 errors for the same queue within 5 minutes"
    when "SpikeInJobResponse"
      "Average response time is increased by 10 times"
    end
  end

  def send_email_to_devops(type, queue, account_id, count, timeslice)
    reason = bg_blacklist_reason(type)
    subject = "[SumoLogic Automation #{pod}] BlackListed queue #{queue} for account #{account_id}"
    content = %Q(
      [SumoLogic Automation] has blacklisted the queue(#{queue}) for the account(#{account_id}).
      Reason: #{reason}
      Time: #{timeslice}
      Count: #{count}
    )
    CustomMailer.post(subject: subject, content: content, to: Helpdesk::EMAIL[:devops_email]).deliver_custom
  end

  def around_block
    alerts.each do |alert|
      begin
        account_id = alert['account_id']
        user_id = alert['user_id']
        Sharding.select_shard_of(account_id) do
          yield(account_id, user_id, alert)
        end
      rescue DomainNotReady => e
        Rails.logger.tagged(:SPAM_WATCHER) { Rails.logger.info("Shard blocked - #{account_id}") }
      rescue ActiveRecord::RecordNotFound => e
        Rails.logger.tagged(:SPAM_WATCHER) { Rails.logger.info("Shard not found - #{account_id}") }
      rescue => e
        NewRelic::Agent.notice_error(e, params)
      end
    end
  end

  def pod
    params[:pod]
  end

end
