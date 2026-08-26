# frozen_string_literal: true

module Asset
  class ServiceHealthStatusUpdater < ApplicationService

    def initialize(item_id, event_info)
      @item = current_account.config_items.services.find_by(id: item_id)
      @event_info = event_info
    end

    def call
      return unless item&.service_aware?
      ServiceHealthHelper.update_health(item, event_info)
    end

    private

    attr_reader :item, :event_info
  end
end
