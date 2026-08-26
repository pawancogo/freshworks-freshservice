# frozen_string_literal: true
module Workers
  module CloudSync
    module Constants
      WORKER_DISPATCH_MAP = {
        'cloud_discovery' => {
          'jumpcloud' => 'Users::CloudSync::MessageHandler',
          'tanium' => 'Asset::MarketplaceAppsDiscovery::MessageHandler'
        }
      }.freeze
    end
  end
end
