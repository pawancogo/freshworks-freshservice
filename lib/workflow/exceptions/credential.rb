# frozen_string_literal: true
# rubocop:disable all
module Workflow
  module Exceptions
    module Credential
      class InvalidRefreshToken < Workflow::Exceptions::Base::BadRequestError; end
      class OAuthAuthenticationError < Workflow::Exceptions::Base::BadRequestError; end
      class OAuthCallbackError < Workflow::Exceptions::Base::BadRequestError; end
      class OAuthTokenError < Workflow::Exceptions::Base::BadRequestError; end
    end
  end
end
# rubocop:enable all
