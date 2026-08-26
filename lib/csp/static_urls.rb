# frozen_string_literal: true
module Csp
  class StaticUrls
    def call
      reset_policies if reset_needed?
      @csp_urls ||= CSP_URLS.keys.index_with do |directive|
        Csp::DirectiveUrls.new(directive: directive).urls
      end
    end

    private

    def reset_policies
      @csp_urls = nil
    end

    def reset_needed?
      BaseRedis.get_key(Itil::RedisKeys::RESET_CSP)
    end
  end
end
