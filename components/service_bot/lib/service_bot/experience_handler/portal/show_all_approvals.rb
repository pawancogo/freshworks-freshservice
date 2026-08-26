# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Portal
      class ShowAllApprovals
        def initialize(params:)
          @params = params
        end

        def call
          success_response
        end

        private

        def success_response
          ServiceBot::ExperienceHandler::Portal::Response.new(@params, data: data).call
        end

        def data
          { redirect_url: ServiceBot::SUPPORT_PORTAL_ACTION_IDS_URLS[@params['action_id'].to_sym]}
        end
      end
    end
  end
end
