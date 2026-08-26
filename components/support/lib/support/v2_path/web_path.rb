# frozen_string_literal: true

# Constraint class for routing to V2 paths
module Support
  module V2Path
    class WebPath
      def matches?(request)
        @request = request
        # legacy portal check is for QA purpose only to switch portal load of
        # pages  without enabling disabling feature in account level.
        # IMP: To remove this line later
        return false if @request.params[:legacy].eql?('true')
        # Feature check with redis
        (@request.format.html? || @request.format.to_s.eql?('application/json') || @request.format.to_s.eql?('*/*')) && support_v2_account?
      end

      def support_v2_account?
        support_v2_enabled? || designer_page? || try_portal_designer_mode? || freshdesk_integration?
      rescue StandardError => error
        Rails.logger.info("Support::V2Path Domain Mapping not found: #{error.to_s}")
        false
      end

      def domain_map
        DomainMapping.find_by(domain: @request.host)
      end

      def try_portal_designer_mode?
        Portal::Version::TryItOut::CookieService
          .new(cookies: @request.cookies)
          .cookie_present?
      end

      def designer_page?
        @request.query_parameters['designer'] && URI(@request.referer.to_s).path.include?("a/portals/#{@request.query_parameters[:portal_id]}/customise")
      end

      def support_v2_enabled?
        BaseRedis.key_exists?(Redis::RedisKeys.key(:support_v2, domain_map[:account_id]))
      end

      def freshdesk_integration?
        @request.query_parameters[:Authorization].present? && @request.query_parameters[:page_type].eql?('freshdesk')
      end
    end
  end
end
