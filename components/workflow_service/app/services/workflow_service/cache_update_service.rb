# frozen_string_literal: true

module WorkflowService
  class CacheUpdateService
    PRODUCT_NAME = 'freshservice'

    def perform(attributes)
      update_cache
    end

    private

    def current_account
      @account ||= Account.current
    end

    def update_cache
      account_id = current_account.id
      Proxy.new(url: "#{WAAS_MGMT_CONFIG['endpoint']}/api/channel/automator/orchestration/refresh_cache", request_method: :post, body: {}, params: {account_id: account_id}).call
    end
  end
end
