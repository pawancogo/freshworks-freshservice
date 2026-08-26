# frozen_string_literal: true
module IntelligentAssignment
  module RouteIq
    module Constants
      BASE_CHANNEL_URL = 'api/_/route-iq/channel/%{path}'

      PATHS = {
        find_agent: 'pick-agent',
        find_agent_preview: 'pick-agent-insights',
        account: {
          create: 'accounts',
          get: 'accounts/%{account_id}',
          update: 'accounts/%{account_id}',
          delete: 'accounts/%{account_id}'
        }
      }
    end
  end
end
