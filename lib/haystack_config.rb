# frozen_string_literal: true

class HaystackConfig
  class << self
    def auth_token
      config['auth_token']
    end

    def end_point
      config['endpoint']
    end

    private

    def config
      @@config ||= Psych::load_file(File.join(Rails.root, 'config', 'haystack_config.yml'))[Rails.env]
    end
  end
end
