# frozen_string_literal: true

module WorkflowService
  class DeleteAccountService
    PRODUCT_NAME = 'freshservice'.freeze

    def perform(attributes)
      delete_account(attributes)
    end

    private

    def delete_account(attributes)
      Proxy.new(url: "#{WAAS_MGMT_CONFIG['endpoint']}/api/channel/automator/accounts", request_method: :delete, body: attributes).call
    end
  end
end
