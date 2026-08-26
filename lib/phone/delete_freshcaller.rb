# frozen_string_literal: true
module Phone
  class DeleteFreshcaller
    include ApiHelper
    def delete_account(installed_app)
      account_api.delete_integration
    end
  end
end
