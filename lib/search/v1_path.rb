# Constraint class for routing to V2 paths
module Search
  module V1Path

    class WebPath
      V1_WEB_PATHS = [
                        '/search',
                        '/support/search'
                      ]

      def matches?(request)
        !(request.user_agent.to_s[/#{AppConfig['app_name']}_Native/].present?) && (V1_WEB_PATHS.find { |path| request.path.starts_with?(path) }.present?)
      end
    end
    
    class MobilePath
      V1_MOBILE_PATHS = [
                          '/search/changes',
                          '/support/search',
                          '/helpdesk/authorizations',
                          '/search/home',
                          '/search/autocomplete',
                          '/search/tickets/filter',
                          '/mobile/tickets/get_suggested_solutions'
                        ]

      def matches?(request)
        request.user_agent.to_s[/#{AppConfig['app_name']}_Native/].present? && (V1_MOBILE_PATHS.find { |path| request.path.starts_with?(path) }.present?)
      end
    end

  end
end