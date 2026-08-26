# frozen_string_literal: true

module Support
  module V2
    class GuestController < Support::V2::BaseController
      skip_before_action :require_login

      def index
        @is_guest_user = true
        render_response
      end
    end
  end
end
