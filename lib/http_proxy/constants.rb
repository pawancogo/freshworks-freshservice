# frozen_string_literal: true
module HttpProxy
  class Constants
    def self.get_config
      @_http_client_config ||= YAML.load_file(Rails.root.join('config', 'http_proxy.yml'))[Rails.env].deep_symbolize_keys!
    end
  end
end
