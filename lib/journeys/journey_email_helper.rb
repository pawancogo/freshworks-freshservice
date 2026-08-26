# frozen_string_literal: true
module Journeys
  module JourneyEmailHelper
    def fetch_requester_and_requested_for_email(response, evaluate_on = nil)
      journey_request, users = response['journey_requests'].try(:first), response['users']
      return '' unless journey_request.present? && users.present?

      user_map = users.index_by { |u| u['id'] }
      requester_email = user_map[journey_request['requester_id']]&.dig('email')
      # if there is no requested_for_id requester_email will be used as requested_for_email, as requested_for can be optional in journey request
      requested_for_email = user_map[journey_request['requested_for_id']]&.dig('email') || requester_email
      (evaluate_on == 'requester') ? requester_email : requested_for_email
    end
  end
end
