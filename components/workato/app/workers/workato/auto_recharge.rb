# frozen_string_literal: true

module Workato
  class AutoRecharge < BaseWorker
    sidekiq_options queue: :workato, retry: 3

    def perform(args)
      Rails.logger.info "args #{args[:id]}"
      addon_config = AddonConfiguration.find(args[:id])
      addon_config.try_auto_recharge(:connector_apps) if addon_config.auto_recharge_enabled
    end
  end
end
