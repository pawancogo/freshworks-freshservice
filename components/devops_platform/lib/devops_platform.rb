# frozen_string_literal: true

require 'devops_platform/engine'

module DevopsPlatform
  DEVOPS_PLATFORM_CONFIG = YAML.load_file(Engine.root.join('config', 'devops_platform.yml'))[Rails.env].deep_symbolize_keys!
end
