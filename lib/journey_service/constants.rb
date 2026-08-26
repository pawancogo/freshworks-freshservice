# frozen_string_literal: true
module JourneyService
  module Constants
    JOURNEY_META_PATH = "#{ER_JOURNEY_CONFIG[:domain]}/api/channel/journeys/configs"
    ACTIVITY_META_PATH = "#{ER_JOURNEY_CONFIG[:domain]}/api/channel/journeys/configs/%{journey_id}/form"
    PLACEHOLDER_META_PATH = "#{ER_JOURNEY_CONFIG[:domain]}/api/channel/journeys/configs/%{journey_id}/form/place_holders"
    ASSOCIATED_JOURNEY_PATH = "#{ER_JOURNEY_CONFIG[:domain]}/api/channel/journeys/requests/activities/journey_data"
    JOURNEY_STATUSES = [0, 1, 2, 3, 4, 5, 6].freeze
  end
end
