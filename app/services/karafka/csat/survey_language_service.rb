# frozen_string_literal: true
module Karafka
  module Csat
    class SurveyLanguageService < SyncService
      include SurveySandboxServiceHelper

      attr_reader :model, :event

      def call
        update_instance_configuration
      end

      private

      def survey_config
        {
          id: model['survey_id'],
          workspace_id: model['workspace_id'],
          api_name: model['api_name'],
          name: model['survey_name'],
          created_by: model['updated_by'],  # the user who enabled the language will be seen as creator of ic
          updated_by: model['updated_by']
        }.with_indifferent_access
      end
    end
  end
end
