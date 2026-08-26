# frozen_string_literal: true
require "itam/engine"

module Itam
  ITAM_CONFIG = YAML.load_file(Engine.root.join('config', 'itam.yml'))[Rails.env]
end
