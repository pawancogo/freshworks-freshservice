# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Rails/FilePath
RECAPTCHA_CONFIGS = YAML.load_file(File.join(Rails.root, 'config', 'recaptcha_v2.yml'))[Rails.env].with_indifferent_access
Recaptcha.configure do |config|
  config.site_key = RECAPTCHA_CONFIGS[:site_key]
  config.secret_key = RECAPTCHA_CONFIGS[:secret_key]
  config.api_server_url = RECAPTCHA_CONFIGS[:server_url]
  config.verify_url = RECAPTCHA_CONFIGS[:verify_url]
  # Uncomment the following line if you are using a proxy server:
  # config.proxy = 'http://myproxy.com.au:8080'
end
