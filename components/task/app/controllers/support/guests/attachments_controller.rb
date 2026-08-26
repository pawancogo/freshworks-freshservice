# frozen_string_literal: true
module Support
  module Guests
    class AttachmentsController < ::Attachments::ItilAttachmentsController
      include JwtUtil
      # Allow when portal is opened from Alternate Service Desk URL (otherwise ensure_proper_fd_domain returns 404).
      skip_before_action :ensure_proper_fd_domain
      prepend_before_action :validate_token
      def validate_token
        token = request.referer&.partition('token=')&.last
        render_error_and_return  if token.blank? || !decode_jwt_token(token)
      end
    end
  end
end
