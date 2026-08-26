# frozen_string_literal: true

module WorkflowService
  class DeleteWorkspaceService
    PRODUCT_NAME = 'freshservice'.freeze

    def perform(attributes)
      delete_workspace(attributes)
    end

    private

    def delete_workspace(attributes)
      Proxy.new(url: "#{WAAS_MGMT_CONFIG['endpoint']}/api/channel/automator/workspace", request_method: :delete, body: attributes).call
    end
  end
end
