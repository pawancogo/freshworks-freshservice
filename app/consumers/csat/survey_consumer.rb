# frozen_string_literal: true

module Csat
  class SurveyConsumer < ApplicationConsumer
    def consume_message
      return unless Account.current.csat_survey_serv?
      Karafka::Csat::SyncService.call(
        event: @event,
        model: payload
      )
    end
  end
end
