# frozen_string_literal: true

module SlackBlockKitHelpers
  class UserHelper
    def self.profile_url
      if Account.current.organisation_domain.present?
        "https://#{Account.current.organisation_domain}/profile"
      else
        "https://#{Account.current.host}/support/profile/edit"
      end
    end
  end
end
