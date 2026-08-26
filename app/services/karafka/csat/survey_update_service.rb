# frozen_string_literal: true
module Karafka
  module Csat
    class SurveyUpdateService < SyncService
      include SurveyServiceHelper
      include SurveySandboxServiceHelper

      attr_reader :model

      def call
        update_survey_details
        update_instance_configuration
      end

      private

      def update_survey_details
        return unless model['prev_survey_data']
        %w(name workspace_id).each { |attr| update_survey_info(model, attr) unless model['prev_survey_data'][attr].eql?(model['survey'][attr]) }
      end
    end
  end
end
