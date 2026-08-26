# frozen_string_literal: true

module WorkflowService
  class RegisterAccountService
    PRODUCT_NAME = 'freshservice'.freeze

    def perform(attributes)
      register_account
    end

    private

    def current_account
      @account ||= Account.current
    end

    def register_account
      Proxy.new(url: "#{WAAS_MGMT_CONFIG['endpoint']}/api/channel/automator/accounts", request_method: :post, body: payload).call
    end

    def payload
      {
        account: account_payload,
        workspaces: workspace_payloads
      }
    end

    def account_payload
      {
        name: current_account.name,
        full_domain: current_account.full_domain,
        id: current_account.id,
        state: current_account.subscription_from_cache.state,
        plan_name: current_account.plan_name,
        time_zone: current_account.time_zone,
        product_name: PRODUCT_NAME,
        sandbox_account: current_account.im_sandbox? || false
      }
    end

    def workspace_payloads
      current_account.workspaces.map do |workspace|
        {
          name: workspace.name,
          id: workspace.display_id,
          primary: workspace.primary,
          restricted: workspace.restricted,
          state: workspace.state,
          template_type: workspace.template_type,
          preferences: workspace.preferences,
          updated_by: workspace.updated_by
        }
      end
    end
  end
end
