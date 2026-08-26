# frozen_string_literal: true

require 'itil_webhook/engine'

module ItilWebhook
  ITIL_WEBHOOK_CONFIG = YAML.load_file(Engine.root.join('config', 'webhook.yml'))[Rails.env].deep_symbolize_keys!
end
