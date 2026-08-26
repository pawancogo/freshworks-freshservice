# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Portal
      class ActionHandler
        HANDLER = {
          FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE: ServiceBot::ExperienceHandler::Portal::Approval::ApprovalAction,
          FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT: ServiceBot::ExperienceHandler::Portal::Approval::ApprovalAction,
          FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES: ServiceBot::ExperienceHandler::Portal::Feedback,
          FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_NO: ServiceBot::ExperienceHandler::Portal::Feedback,
          FS_SERVICE_BOT_SUPPORT_PORTAL_SEARCH: ServiceBot::ExperienceHandler::Portal::Search,
          FS_SERVICE_BOT_SUPPORT_PORTAL_PLACE_SERVICE_REQUEST: ServiceBot::ExperienceHandler::Portal::ServiceRequest::PlaceServiceRequest,
          FS_SERVICE_BOT_SUPPORT_PORTAL_EDIT_SERVICE_REQUEST: ServiceBot::ExperienceHandler::Portal::ServiceRequest::PlaceRequestedItem,
          FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_TICKETS: ServiceBot::ExperienceHandler::Portal::ShowAllTickets,
          FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS: ServiceBot::ExperienceHandler::Portal::ShowAllApprovals,
          FS_SERVICE_BOT_SUPPORT_PORTAL_RAISE_A_TICKET: ServiceBot::ExperienceHandler::Portal::RaiseTicket
        }.with_indifferent_access

        def initialize(params:)
          @params = params
        end

        def call
          track_metrics
          HANDLER[action_id].new(params: @params).call
        end

        def action_id
          @params[:action_id]
        end

        def track_metrics
          VirtualAgent::Metrics.new(type: action_id, params: @params, source: 'support_portal').call
        end
      end
    end
  end
end
