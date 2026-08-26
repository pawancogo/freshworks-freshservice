class Freshid::AccountDetailsUpdate < BaseWorker

  sidekiq_options queue: :freshid_account_details_update, retry: 5, :backtrace => true, :failures => :exhausted
  ERROR_ACCOUNT_UPDATE = 'FRESH ID account details update/delete error'.freeze
  FRESHID_V2_FALLBACK_SUPPORTED_ERROR_CODES = [1, 2, 4, 8, 10, 13, 14].freeze

  def perform(args)
    args.symbolize_keys!

    if args[:freshid_v2].present?
      freshid_account = Freshid::V2::Models::Account.new({ domain: args[:domain] })
      response = args[:destroy].present? ?
                     freshid_account.destroy(args[:organisation_domain]) :
                     freshid_account.update(args[:freshid_account_params], args[:organisation_domain])
      Rails.logger.info "FRESH ID V2 ACCOUNT UPDATE/DESTROY :: Args: #{args.inspect} :: Response: #{response.inspect}"
      raise StandardError.new('FRESH_ID V2 Failure') if response && response&.is_error && FRESHID_V2_FALLBACK_SUPPORTED_ERROR_CODES.include?(response&.code)
    else
      freshid_account = Freshid::Account.new(args)
      response = args[:destroy].present? ? freshid_account.destroy : freshid_account.update
      BaseRedis.remove_key(Redis::RedisKeys.key(:freshid, args[:account_id])) if args[:destroy].present?
      Rails.logger.info "FRESH ID V1 ACCOUNT UPDATE/DESTROY :: Args: #{args.inspect} :: Response: #{response.inspect}"
    end
  rescue StandardError => e
    Rails.logger.info "#{ERROR_ACCOUNT_UPDATE}, #{e.inspect} : #{args.inspect}"
    NewRelic::Agent.notice_error(e, { args: args, error_msg: ERROR_ACCOUNT_UPDATE })
    raise e
  rescue Exception => e
    Rails.logger.info "#{ERROR_ACCOUNT_UPDATE}, #{e.inspect} : #{args.inspect}"
    NewRelic::Agent.notice_error(e, { args: args, error_msg: ERROR_ACCOUNT_UPDATE })
  end
end
