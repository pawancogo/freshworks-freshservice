# frozen_string_literal: true

module Ticket
  class JourneyRequestsController < Ticket::ApplicationController
    include DefaultLocaleConcern
    include Ticket::ItilCommonMethods
    include Ticket::AssociationCommonMethods
    include ::Journeys::RequestAssociationConcern

    skip_before_action :load_object
    before_action :load_ticket, only: [:index, :associate]
    before_action :verify_permission, only: [:index, :associate]
    before_action :validate_filter_params, only: [:index]
    before_action :ensure_feature_enabled, only: [:index]

    def index
      journey = get_journey_request_data(@ticket)

      if journey
        render_success_response(journey)
      else
        render_not_found_response
      end
    end

    private

    def ensure_feature_enabled
      return if Account.current.journeys_enabled?

      render_not_found_response
    end

    def validate_filter_params
      super(Ticket::ItilCommonConstants::TICKET_ID)
    end

    def user_privilege
      :view_tickets
    end

    def render_success_response(journey)
      journey_requests = render_journey_request_blueprint(journey)
      user_data = render_user_data(journey)
      @response_data = {
        journey_requests: journey_requests,
        user: user_data
      }
      render '/response', status: :ok
    end

    def render_not_found_response
      @response_data = { journey_requests: [], user: {} }
      render '/response', status: :not_found
    end

    def feature_name
      # override feature_name from Ticket::ItilCommonMethods
    end
  end
end
