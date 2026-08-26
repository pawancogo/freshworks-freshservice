# frozen_string_literal: true

module Ams
  module ChannelConcern
    extend ActiveSupport::Concern

    included do
      skip_before_action :check_session, :check_privilege, :verify_authenticity_token, :ensure_proper_protocol
      skip_before_action :check_day_pass_usage, raise: false

      before_action :authenticate_request
    end

    private

    def authenticate_request
      return unless legacy_request?
      Authentication::TokenValidator.new(request.headers['Authorization'].split(' ').last).validate || render_error_and_return(:unauthorized_error, 401)
    end

    def api_current_user
      return super unless legacy_request?
      @current_user ||= current_account.system_user_from_cache.make_current
    end

    def legacy_request?
      request.headers['Authorization'].split(' ').first == 'TOKEN'
    end
  end
end
