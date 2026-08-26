# frozen_string_literal: true

module Channel
  class GlobalCredentialsController < ::Channel::CredentialsController
    skip_before_action :set_current_workspace, :check_user_workspace

    private

    def scoper
      Account.current.itil_credentials
    end

    def valid_issuer?
      true
    end
  end
end
