module Helpdesk::DetectDuplicateEmail

  include Redis::RedisKeys

  MAIL_PROCESS_TIME = 1800

  # Note:  This method can be cleaned up after ws context key is completely used in prod.
  def process_email_key_account_context(type = nil, message_id = nil)
    unique_key = message_id || get_message_id || received_time.to_i
    Redis::RedisKeys.multi_key(type ? :process_kbase_email_progress : :process_email_progress, Account.current.id, unique_key)
  end

  def process_email_key_ws_context(type = nil, message_id = nil)
    unique_key = message_id || get_message_id || received_time.to_i
    const_key = (type == Helpdesk::Email::IncomingEmailHandler::KBASE) ? :process_kbase_email_progress : :process_email_progress
    workspace_id = (type == Helpdesk::Email::IncomingEmailHandler::KBASE) ? Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : email_config.workspace_id
    Redis::RedisKeys.multi_key(const_key, "#{Account.current.id}_#{workspace_id}", unique_key)
  end

  # Mailgun gives us the message id in the params with "Message-Id" key
  # For sendgrid, we'll extract it from the headers in ProcessByMessageId
  def get_message_id
    params["Message-Id"] ? params["Message-Id"][1..-2] : message_id
  end

  # Note:  This method can be cleaned up after ws context key is completely used in prod.
  def duplicate_email_account_context?(from, to_emails, subject, message_id, type = nil)
    value = get_others_redis_hash process_email_key_account_context(type, message_id)
    return false unless value.present?
    duplicate = false
    Array(to_emails).each do |to|
      if value == { "from" => from, "to" => to, "subject" => subject, "message_id" => message_id }
        duplicate = true
        break
      end
    end
    duplicate
  end

  def check_or_store_duplicate_email_ws_context(from, subject, message_id, type = nil)
    Rails.logger.info("WS Email Colab : Checking for duplicate email in workspace context: #{from}, #{subject}, #{message_id}, type: #{type}")
    key = process_email_key_ws_context(type, message_id)
    result = RedisLuaScriptRegistry.eval(
      redis: $redis_others,
      script_key: :email_dedupe_lua,
      script: email_deduplication_lua_script,
      keys: [key],
      argv: [
        from, subject,
        MailboxConstants::EMAIL_DEDUPE_INPROGRESS_MAX_TIME,
        MailboxConstants::EMAIL_DEDUPE_STATUS[:in_progress]
      ]
    )
    Rails.logger.info("WS Email Collab: Result of email deduplication check: #{result} for key: #{key}")
    raise Helpdesk::Email::IncomingEmailHandler::IncomingEmailConflictError, 'Email is already in progress!' if result == MailboxConstants::EMAIL_DEDUPE_STATUS[:in_progress]
    result == MailboxConstants::EMAIL_DEDUPE_STATUS[:processed]
  end

  def email_deduplication_lua_script
    <<~LUA
      local key = KEYS[1]
      local from = ARGV[1]
      local subject = ARGV[2]
      local expiry_time = ARGV[3]
      local status = ARGV[4]

      local stored = redis.call("HGETALL", key)
      if next(stored) ~= nil then
        local stored_map = {}
        for i = 1, #stored, 2 do
          stored_map[stored[i]] = stored[i + 1]
        end
        -- Check for duplicates
        if stored_map["from"] == from and
          stored_map["subject"] == subject then
          return tonumber(stored_map["status"])
        end
      end
      -- Not a duplicate: store the values
      redis.call("HMSET", key,
        "from", from,
        "subject", subject,
        "status", status
      )
      redis.call("EXPIRE", key, expiry_time)
      return 0
    LUA
  end

  def mark_email_account_context(from, to, subject, message_id, type = nil)
    key = process_email_key_account_context(type, message_id)
    set_others_redis_hash(key, { "from" => from, "to" => to, "subject" => subject, "message_id" => message_id })
    set_others_redis_expiry(key, EmailHelper::SENDGRID_RETRY_TIME)
  end

  def mark_email_ws_context(from, subject, message_id, type = nil)
    key = process_email_key_ws_context(type, message_id)
    set_others_redis_hash(key, {
      from: from,
      subject: subject,
      status: MailboxConstants::EMAIL_DEDUPE_STATUS[:processed]
    })
    set_others_redis_expiry(key, EmailHelper::SENDGRID_RETRY_TIME)
  end

  def received_time
    @received_time ||= begin
      if params[:internal_date] # From custom mailbox
        params[:internal_date].to_time
      elsif params["timestamp"] # Mailgun gives the timestamp in params
        Time.at(params["timestamp"]).utc
      else
        calculate_received_time # Calculating from headers for Sendgrid
      end
    end
  end

  def calculate_received_time
    headers = Mail::Header.new params[:headers]
    if headers[:received].present?
      reveived_header = headers[:received].respond_to?(:first) ? headers[:received][0] : headers[:received]
      reveived_header.to_s.to_time || Time.now.utc
    else
      check_for_date_header(headers)
    end
  rescue ArgumentError => e
    check_for_date_header(headers)
  rescue Exception => e
    notify_error(e)
    Time.now.utc
  end

  def check_for_date_header(headers)
    headers[:date].to_s.to_time if headers[:date].present?
  rescue
    notify_error(e)
    Time.now.utc
  end

  def notify_error(e)
    subject = "ProcessEmail :: Received Time Calculation Error - Account ID #{Account.current.id}"
    msg     = {
      :account_id    => Account.current.id,
      :subject       => params[:subject],
      :headers       => params[:headers],
      :error_subject => e.message,
      :error_trace   => e.backtrace
    }
    NewRelic::Agent.notice_error(e, msg)
    DevNotification.publish(email_topic, subject, msg.to_json)
  end

  def email_topic
    SNS["mailbox_notification_topic"]
  end
end
