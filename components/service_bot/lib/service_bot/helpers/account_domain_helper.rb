# frozen_string_literal: true
module ServiceBot::Helpers
  module AccountDomainHelper
    def account_domain
      "https://#{current_portal.host}"
    end

    def current_portal
      Portal.current || Account.current.main_portal
    end
  end
end
