# frozen_string_literal: true

module ServiceBot
  module Channel
    module AiAgent
      class SupportPortalController < BaseController
        # Kept for backward compatibility with existing routes.
        # New routes use BaseController#save_draft / deploy / update_deploy / undeploy
        # which resolve the deploy service from the channel param.

        prepend_before_action :set_support_portal_channel, only: [:save_draft, :deploy, :update_deploy, :undeploy]

        private

        def set_support_portal_channel
          params[:channel] = 'support_portal'
        end
      end
    end
  end
end
