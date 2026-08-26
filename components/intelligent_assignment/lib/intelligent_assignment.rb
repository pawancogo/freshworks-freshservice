# frozen_string_literal: true

require 'intelligent_assignment/engine'

module IntelligentAssignment
  ROUTE_IQ_CONFIG = YAML.load_file(Engine.root.join('config', 'route_iq.yml'))[Rails.env].deep_symbolize_keys!
end
