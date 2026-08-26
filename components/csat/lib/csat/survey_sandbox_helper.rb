# frozen_string_literal: true
module Csat
  module SurveySandboxHelper
    def map_question_ids(source_survey, target_survey)
      source_questions = source_survey[:question_details] && source_survey[:question_details][:questions]
      question_map = source_questions&.to_h { |question| [question[:name], question[:id]] } || {}
      return unless target_survey[:question_details]

      target_survey[:question_details][:questions]&.each do |question|
        question[:id] = question_map[question[:name]] if question_map[question[:name]]
      end
    end

    # product meta will be applicable for migrated survey
    def set_product_meta(source_survey, target_survey)
      product_meta = source_survey.dig(:meta, :product_meta)
      return if product_meta.blank?
      target_survey[:meta] = (target_survey[:meta] || {}).merge(product_meta: product_meta)
    end

    def set_version_user_details(survey_payload)
      current_user_id = User.current&.id
      survey_payload[:meta] = (survey_payload[:meta] || {}).merge({ created_by: current_user_id, updated_by: current_user_id })
    end

    def fetch_surveys(api_names: [], workspace_id: nil)
      list_response = Csat::SurveyService.call(
        action: :list,
        params: {
          per_page: Csat::Constants::SURVEY_BATCH_SIZE,
          state: Csat::Constants::STATUS_ACTIVE_PAUSE_DRAFT_SURVEYS,
          include_translations: true,
          include_questions: true,
          api_name: api_names,
          workspace_id: workspace_id
        }
      )

      return [] unless list_response.is_a?(Hash) && list_response['surveys'].present?
      list_response['surveys'].map { |survey_config| Dynamic::Csat::Survey.new(id: survey_config['id'], config: survey_config) }
    end

    def perform_translation_action(survey_id, languages, action, language_wise_params: {})
      # survey_id: UUID
      # languages: list of languages
      # action: SurveySandboxService action method
      # language_wise_params structure: {'en': {link: 'https://s3.amazonaws.com/some_file'}}

      failed_languages = []
      success_language_info_list = []

      languages.each do |language|
        target_language_info = Csat::SurveySandboxService.call(
          action: action,
          params: { survey_id: survey_id, language: language }.merge(language_wise_params.fetch(language, {})).with_indifferent_access
        ).with_indifferent_access
        if target_language_info[:success] == false
          failed_languages << language
        else
          success_language_info_list << target_language_info
        end
      end

      [failed_languages, success_language_info_list]
    end

    def get_language_list(language_info_list)
      # language_info_list structure: [{language: 'en', link: 'https://s3.amazonaws.com/some_file', is_enabled: true}]
      language_info_list.collect { |language_info| language_info[:language] }
    end

    def import_translations(source_survey, target_survey)
      # source_survey, target_survey: survey JSON
      Rails.logger.info("Importing translations for #{target_survey['id']}")
      target_language_info_list = target_survey.with_indifferent_access.fetch(:survey_translation_info, [])
      Rails.logger.info("Target language info list: #{target_language_info_list}")
      source_language_info_list = source_survey.with_indifferent_access.fetch(:survey_translation_info, [])
      Rails.logger.info("Source language info list: #{source_language_info_list}")

      target_languages = get_language_list(target_language_info_list)
      source_languages = get_language_list(source_language_info_list)

      # add new translations
      languages_to_add = source_languages - target_languages
      language_wise_params = source_language_info_list.index_by { |source_language_info| source_language_info[:language] }
      failed_languages, added_language_info_list = perform_translation_action(target_survey['id'], languages_to_add, :import_translation, language_wise_params: language_wise_params)
      Rails.logger.info("Failed to add: #{failed_languages} for survey id: #{target_survey['id']}")
      target_language_info_list += added_language_info_list
      failed_languages = failed_languages.map { |language| "#{language} (failed to add)" }

      # remove translations that are not present in source survey
      languages_to_remove = target_languages - source_languages
      failed_to_remove, _ = perform_translation_action(target_survey['id'], languages_to_remove, :remove_translation)
      Rails.logger.info("Failed to remove: #{failed_to_remove} for survey id: #{target_survey['id']}")
      failed_languages += failed_to_remove.map { |language| "#{language} (failed to remove)" }
      target_language_info_list = target_language_info_list.reject { |language_info| languages_to_remove.include?(language_info[:language]) }

      languages_to_update = (source_languages & target_languages).select do | language |
        target_language_info = target_language_info_list.find { |target_language_info| target_language_info[:language] == language }
        source_language_info = source_language_info_list.find { |source_language_info| source_language_info[:language] == language }
        target_language_info != source_language_info
      end

      # upload translation file if translation file link is present in source survey
      failed_to_update, _ = perform_translation_action(target_survey['id'], languages_to_update, :import_translation, language_wise_params: language_wise_params)
      failed_languages += failed_to_update.map { |language| "#{language} (failed to upload)" }
      Rails.logger.info("Failed to update: #{failed_to_update} for survey id: #{target_survey['id']}")

      return if failed_languages.blank?

      raise InstanceManagement::Exceptions::CustomRetryException.new("Failed to update translations - #{failed_languages.join(', ')}")
    end

    def get_target_survey_state(source_survey, target_survey)
      source_survey = source_survey.with_indifferent_access
      return ([source_survey['state']] == Constants::STATUS_DRAFT_SURVEYS) ? nil : source_survey['state'] unless target_survey

      target_survey = target_survey.with_indifferent_access
      # mark survey as paused since we cannot go back to draft from active/paused
      return Constants::STATUS_PAUSE_SURVEYS if ([source_survey['state']] == Constants::STATUS_DRAFT_SURVEYS) && ([target_survey['state']] != Constants::STATUS_DRAFT_SURVEYS)

      source_survey['state']
    end

    def remove_recursive(object, key)
      object.each { |inner_object| remove_recursive(inner_object, key) } if object.is_a?(Array)

      return unless object.is_a?(Hash)

      object.delete(key)
      object.values.each { |inner_object| remove_recursive(inner_object, key) }
    end

    def clean_survey_payload(survey)
      survey_copy = survey.deep_dup
      # Remove specified keys from the root and nested question details
      survey_copy.delete(:id)
      survey_copy[:question_details][:questions]&.each { |question| question.delete(:id) } if survey_copy[:question_details]

      # for migrated survey product meta will be present, remove while sync
      survey_copy[:meta]&.delete(:product_meta)

      [:created_by, :updated_by, :created_at, :updated_at, :workspace_id].each { |key| remove_recursive(survey_copy, key) }
      survey_copy.with_indifferent_access
    end
  end
end
