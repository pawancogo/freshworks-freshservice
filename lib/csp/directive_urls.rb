# frozen_string_literal: true
module Csp
  class DirectiveUrls
    def initialize(directive: nil, urls: nil)
      @account = Account.current
      @directive = directive
      @directive_name = @directive.sub('-', '_')
      @urls = urls
    end

    def urls
      "#{csp_config} #{pod_level_urls[@directive]}"
    end

    def pod_level_urls
      @pod_level_urls ||= BaseRedis.get_full_hash(Itil::RedisKeys::CSP_URLS)
    end

    def add_account_level_url
      BaseRedis.add_to_hash(
        Itil::RedisKeys::ACCOUNT_SPECIFIC_CSP_URLS % { account_id: @account.id },
        @directive,
        "#{account_level_urls[@directive]} #{@urls}".strip
      )
    end

    private

    def csp_config
      "#{directive_urls} #{::CSP_URLS[@directive].join(' ')}".strip
    end

    def directive_urls
      respond_to?(@directive_name, true) ? safe_send(@directive_name) : ''
    end

    def img_src
      "#{@account.organisation_domain}"
    end

    def connect_src
      "#{FreshpipeServiceConfig[:central_v2][:url].sub('/collector', '')}"
    end

    def frame_src
      "#{@account.organisation_domain}"
    end

    def account_level_urls
      @account_level ||= BaseRedis.get_full_hash(Itil::RedisKeys::ACCOUNT_SPECIFIC_CSP_URLS % { account_id: @account.id })
    end
  end
end
