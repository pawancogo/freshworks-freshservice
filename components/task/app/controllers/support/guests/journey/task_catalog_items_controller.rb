# frozen_string_literal: true

module Support
  module Guests
    module Journey
      class TaskCatalogItemsController < Support::V2::Journey::TaskCatalogItemsController
        include UserFromToken
        skip_before_action :require_login, only: [:show]
        skip_before_action :ensure_journey_task_context!, only: [:show]
        before_action :require_guest_jwt!, only: [:show]
        before_action :ensure_journey_task_context!, only: [:show]

        def current_user
          if request.referer&.include?('token=')
            set_user_from_token(request.referer.partition('token=').last)
          else
            super
          end
        end

        private

        def require_guest_jwt!
          return if current_user
          render json: { error: 'Invalid token' }, status: :unauthorized
        end
      end
    end
  end
end
