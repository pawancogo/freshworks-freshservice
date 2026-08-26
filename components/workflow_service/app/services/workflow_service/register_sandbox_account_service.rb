# frozen_string_literal: true
module WorkflowService
  class RegisterSandboxAccountService < WorkflowService::RegisterAccountService
    def initialize(args)
      @account = Account.fetch_by_id(args[:account_id])
    end

    def payload
      {
        account: account_payload
      }
    end
  end
end
