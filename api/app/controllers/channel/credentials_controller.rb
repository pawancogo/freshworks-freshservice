# frozen_string_literal: true
module Channel
  class CredentialsController < ::Itil::CredentialsController
    include ::Channel::Internal::InternalServicesConcern

    before_action :validate_issuer, only: [:show]

    def show
      render_view(Itil::CredentialsBlueprint, @item, 200, { view: :channel_api_show, root: :credential })
    end

    private

    def scoper
      # the scoper will return credentials from both the local workspace and global workspace
      Workspace.current.itil_credentials.includes(:last_updated_user)
    end

    def validate_issuer
      render_request_error(:unauthorized_error, 401) and return unless valid_issuer?
    end

    def valid_issuer?
      auth_token = AuthHelper.check_jwt_format(request.headers['Authorization'])
      payload = JSON.parse(Base64.decode64(auth_token.split('.')[1]))
      payload['iss'] == 'workflow_service'
    rescue
      false
    end
  end
end
