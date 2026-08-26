# frozen_string_literal: true
module Csp
  class Generator
    def initialize(request: nil)
      @account = Account.current
      @request = request
    end

    def csp_urls
      CSP_URLS.keys.map do |directive|
        "#{directive} #{remove_duplicate_url(directive)};".strip
      end.join(' ')
    end

    def remove_duplicate_url(directive)
      "#{static_urls[directive]} #{account_level_urls[directive]}".split(" ").uniq.join(" ")
    end

    def static_urls
      @static_urls ||= Csp::StaticUrls.new.call
    end

    def account_level_urls
      @account_level ||= BaseRedis.get_full_hash(Itil::RedisKeys::ACCOUNT_SPECIFIC_CSP_URLS % { account_id: @account.id })
    end

    def csp_report_only_mode?
      csp_enabled? && csp_report_only? && web_request?
    end

    def csp_enabled?
      BaseRedis.sismember?(Redis::RedisKeys::CONTENT_SECURITY_POLICY, @account.id)
    end

    def csp_report_only?
      MemoizeUntil.hour(:csp_report_only) do
        BaseRedis.get_key(Redis::RedisKeys::CONTENT_SECURITY_POLICY_REPORT_ONLY)
      end
    end

    private

    def web_request?
      @request.cookies["_itildesk_session"].present? rescue false
    end
  end
end
