# frozen_string_literal: true
require 'skill_core/engine'
require 'intelligent_assignment/engine'

module SkillCore
  ROUTE_IQ_CONFIG = YAML.load_file(IntelligentAssignment::Engine.root.join('config', 'route_iq.yml'))[Rails.env].deep_symbolize_keys!
end
