# frozen_string_literal: true

module Karafka
  module Csat
    class SurveyDeleteService < SyncService
      include SurveyServiceHelper
      include SurveySandboxServiceHelper

      attr_reader :model, :survey_id

      def call
        @survey_id = model['survey_id']
        delete_associated_triggers
        remove_instance_configuration
      end

      private

      def delete_associated_triggers
        fetch_survey_triggers(model).each(&:destroy)
        Rails.logger.info("All the associated triggers has been deleted account_id: #{current_account.id} - survey_id: #{survey_id}")
      end
    end
  end
end
