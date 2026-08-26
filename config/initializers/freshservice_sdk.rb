# frozen_string_literal: true
FreshserviceSdk.configure do |config|

  # Use local database for account mode and strategy type
  # config.account_mode_source = ->() {
  #   Account.current&.mode
  # }

  # config.account_domain_source = ->() {
  #   Account.current&.full_domain
  # }

  # config.account_org_domain_source = ->() {
  #   Account.current&.organisation_domain
  # }

  # config.mode_from_account_sdk = true

  # Local strategy files
  # Set to true to enable loading strategies from local configured paths instead of default paths
  # config.use_local_files = true
  # config.local_strategy_paths = {
  #   common_strategy: Rails.root.join('config', 'workspace_strategies', 'common_strategy.yml'),
  #   itsm_strategy: Rails.root.join('config', 'workspace_strategies', 'itsm_strategy.yml'),
  #   msp_strategy: Rails.root.join('config', 'workspace_strategies', 'msp_strategy.yml')
  # }

  # config.fetch_strategy_from_remote = true
  # config.account_domain_source = ->() {
  #   "shared-pramoth12.freshmim.com"
  # }
  # config.strategy_version_source = ->() {
  #   AccountConstants::ACCOUNT_STRATEGIES_VERSION
  # }

  # config.authentication_headers_source = ->() {
  #   {
  #     'X-client-id' => 'ams',
  #     'X-client-secret' => 'dummy',
  #     'Authorization' => 'Basic authdetails'
  #   }
  # }
end
