# frozen_string_literal: true

require 'workato/engine'

module Workato
  WORKATO_CONFIG = YAML.load_file(Engine.root.join('config', 'workato.yml'))[Rails.env].deep_symbolize_keys!
end
