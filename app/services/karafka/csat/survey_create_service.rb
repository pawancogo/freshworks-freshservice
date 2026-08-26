# frozen_string_literal: true
module Karafka
  module Csat
    class SurveyCreateService < SyncService
      include SurveySandboxServiceHelper

      attr_reader :model

      def call
        update_instance_configuration
        remove_product_meta
      end

      private

      # for survey template - remove product meta
      def remove_product_meta
        return unless model['survey'].dig('is_template')
        return if model['survey'].dig('meta', 'product_meta').blank?
        migrated_survey = model['survey'].except('id')
        migrated_survey['meta'].delete('product_meta')
        migrated_survey.dig('question_details', 'questions')&.each { |question| question.delete('choices') if question.dig('type_info', 'question_type').eql?('RANGE') }
        request_params = { survey: migrated_survey, survey_id: model['survey_id'], workspace_id: model['survey']['workspace_id'] }
        ::Csat::SurveySandboxService.call(action: :update, params: request_params)
      end
    end
  end
end
