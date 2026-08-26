# frozen_string_literal: true

require 'csat/engine'

module Csat
  SURVEY_SERV_CONFIG = YAML.load_file(Engine.root.join('config', 'survey_serv.yml'))[Rails.env].deep_symbolize_keys!
end
