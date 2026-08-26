# frozen_string_literal: true
AssetSync.configure do |config|
  # Don't delete files from the store
  # config.existing_remote_files = 'keep'
  #
  # Increase upload performance by configuring your region
  # config.fog_region = 'eu-west-1'
  #
  # Automatically replace files with their equivalent gzip compressed version
  # config.gzip_compression = true
  #
  # Use the Rails generated 'manifest.yml' file to produce the list of files to
  # upload instead of searching the assets directory.
  # config.manifest = true
  #
  # Fail silently.  Useful for environments such as Heroku
  # config.fail_silently = true
  config.run_on_precompile = false
end

asset_sync_config = YAML::load_file(Rails.root.join('config/asset_sync.yml'))[Rails.env]

$asset_sync_https_url = asset_sync_config['asset_host_url_https']
$ember_asset_host_url_https = asset_sync_config['ember_asset_host_url_https']
$flutter_asset_host_url_https = asset_sync_config['flutter_asset_host_url_https']
$react_asset_host_url_https = asset_sync_config['react_asset_host_url_https']
$vue_asset_host_url_https = asset_sync_config['vue_asset_host_url_https']
# `common_asset_host_url_https` currently references `react_asset_host_url_https` [assets18.fresh(genie|service).com]
# Update CSP policies in csp_helper.rb:assets_url() when this configuration changes
$common_asset_host_url_https = asset_sync_config['common_asset_host_url_https']

# not used anywhere.
# $asset_sync_fog_directory = asset_sync_config['fog_directory']
