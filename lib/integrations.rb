# frozen_string_literal: true

module Integrations
  oauth_config_path = Rails.root.join('config/oauth_config.yml').to_s
  oauth_yaml_hash = YAML.load_file(File.join(oauth_config_path))

  OAUTH_CONFIG_HASH = oauth_yaml_hash[Rails.env]
  OAUTH_OPTIONS_HASH = oauth_yaml_hash['oauth_options']

  integrations_config_path = Rails.root.join('config/integrations_config.yml').to_s
  MARKETPLACE_LANDING_PATH_HASH = YAML.load_file(File.join(integrations_config_path))['marketplace_landing_paths']
end
