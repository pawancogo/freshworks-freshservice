# frozen_string_literal: true

require 'freemail'

class SignupSpamChecker < BaseWorker
  include ParserUtil

  sidekiq_options queue: :signup, retry: 2

  sidekiq_retries_exhausted do |msg, ex|
    sidekiq_retry_handler(msg, ex)
  end

  def perform(args)
    account = Account.current
    return unless account.present?
    spam_score = fetch_spam_score
    unless account.conversion_metric.nil?
      account.conversion_metric.spam_score = spam_score
      account.conversion_metric.save
    end
    notify_spam_based_on_score(account, spam_score, @admin_email_domain, @is_restricted_domain, @reason)
  end

  def fetch_spam_score(account = nil)
    begin
      retries ||= 0
      account ||= Account.current
      spam_watcher = BaseRedis::SpamWatcher
      @admin_email_domain = parse_email_with_domain(account.admin_email)[:domain]
      restricted_domains, is_blacklisted_domain = spam_watcher.connection.pipelined do
        spam_watcher.lrange(Itil::RedisKeys::RESTRICTED_SIGNUP_DOMAINS)
        spam_watcher.sismember?(Redis::RedisKeys::BLACKLISTED_SPAM_DOMAINS, @admin_email_domain)
      end
      @is_restricted_domain = restricted_domains.include?(@admin_email_domain)

      spam_score, @reason = get_spam_score_value(account, is_blacklisted_domain)
      spam_score
    rescue => e
      sleep(1)
      retry if (retries += 1) <= 1
      NewRelic::Agent.notice_error(e, { account_id: account.id })
      return -1 # sending spam score as -1 if there is an exception
    end
  end

  private

  def process_antispam_scan_response(account, signup_params)
    signup_params['api_response']['status'] = -1 if signup_params['api_response'].blank? || signup_params['api_response']['status'].blank?

    BaseRedis::SpamWatcher.set_key_and_expiry(account_sign_up_params_key, signup_params.to_json, 259200) # 3 days

    reason = "Response by EmailServ account validate account - #{account.id} ::: email - #{signup_params["account_details"]["email"]} ::: ip - #{signup_params["account_details"]["source_ip"]} ::: status - #{signup_params["api_response"]["status"]} ::: reason - #{signup_params["api_response"]["reason"].to_a.to_sentence} "
    Rails.logger.info reason

    return signup_params['api_response']['status'], reason
  end

  def get_spam_score_value(account, is_blacklisted_domain)
    return 5, "Account ID: #{account.id}, Reason: Blacklisted admin email domain" if is_blacklisted_domain
    spam_score = 0
    reason = ''

    signup_params = JSON.parse(BaseRedis::SpamWatcher.get_key(account_sign_up_params_key))

    if signup_params['account_details'].present?
      signup_params['api_response'] = Email::AntiSpam.scan(signup_params, account.id, account.helpdesk_name, account.full_domain)
      mask_new_response signup_params['api_response']
      return process_antispam_scan_response(account, signup_params)
    else
      Rails.logger.info "Account - #{account.id} , account_details not found"
    end

    return spam_score, reason
  end

  def notify_spam_based_on_score(account, spam_score, admin_email_domain, is_restricted_domain, reason)
    case spam_score
    when 5
      spam_email_exact_regex_value = MemoizeUntil.day(:spam_email_exact_regex) { BaseRedis::SpamWatcher.get_key(Redis::RedisKeys::SPAM_EMAIL_EXACT_REGEX_KEY) }
      spam_email_exact_match_regex = spam_email_exact_regex_value.present? ?
        Regexp.compile(spam_email_exact_regex_value, true) : AccountConstants::SPAM_EMAIL_EXACT_REGEX
      if((spam_match(account, spam_email_exact_match_regex, admin_email_domain) && (Freemail.free_or_disposable?(account.admin_email) || is_restricted_domain)))
        Account.current.block_account
        notify_spam_account_detection(account, reason.blank? ? 'Reason: Account has spam score 5' : reason, 'Blocked')
      else
        blacklist_spam_account(account, true, 'Reason: Account has spam score 5 and outgoing is blocked')
        notify_spam_account_detection(account, reason.blank? ? 'Reason: Account has spam score 5' : reason, 'Outgoing blocked for')
      end
    when 4
      blacklist_spam_account(account, false, 'Reason: Account has spam score 4')
      notify_spam_account_detection(account, reason.blank? ? 'Reason: Account has spam score 4' : reason, '3rd IP will be used in outgoing for')
    end
  end

  def mask_new_response(response)
    return unless response
    if response['RISK SCORE']
      response['status'] = response['RISK SCORE']
      response.delete('RISK SCORE')
    end
    return unless response['REASON']
    response['reason'] = response['REASON']
    response.delete('REASON')
  end

  def account_sign_up_params_key
    @key ||= Redis::RedisKeys.key(:account_sign_up_params, Account.current.id)
  end

  def spam_match(account, regex, admin_email_domain)
    account.helpdesk_name =~ regex || account.full_domain =~ regex || admin_email_domain =~ regex
  end

  def notify_spam_account_detection(account, additional_info, type)
    FreshdeskErrorsMailer.error_email(nil, {domain_name: account.full_domain}, nil, {
      subject: "#{type} suspicious spam account :#{account.id}",
      additional_info: {info: additional_info}
    }).deliver_custom
  end

  def blacklist_spam_account(account, is_spam_email_account, additional_info )
    BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account.id) if is_spam_email_account
    account.enable_spam_blacklist_feature!
  end

  def self.sidekiq_retry_handler(msg, _ex)
    notify_on_retries_exhausted('SignupSpamChecker retries exhausted', msg['args'].inspect)
    super
  end
end
