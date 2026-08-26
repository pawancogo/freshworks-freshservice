# frozen_string_literal: true

require 'billing/engine'

module Billing
  UBX_CONFIG = YAML::load_file(File.join(Billing::Engine.root, 'config', 'ubx.yml'))[Rails.env]
end
