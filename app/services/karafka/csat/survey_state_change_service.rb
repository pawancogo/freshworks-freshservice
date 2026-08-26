# frozen_string_literal: true

module Karafka
  module Csat
    class SurveyStateChangeService < SyncService
      include SurveyServiceHelper
      include SurveySandboxServiceHelper

      attr_reader :model

      def call
        update_survey_info(model, 'state')
        update_instance_configuration
      end
    end
  end
end
