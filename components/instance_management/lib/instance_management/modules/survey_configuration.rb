# frozen_string_literal: true

module InstanceManagement
  module Modules
    class SurveyConfiguration < InstanceManagement::Core::Configuration
      include Csat::SurveyServHelper
      include Csat::SurveySandboxHelper

      def scoper
        return [] unless Account.current.csat_survey_serv? && Account.current.itsm_csat_survey_sandbox?
        records_surveys
      end

      def find_configs_by_api_names(api_names)
        api_names = [api_names] unless api_names.is_a?(Array)
        # create a map of api_name and supported languages
        # we'll fetch only relevant surveys using these api names
        surveys = fetch_surveys(api_names: api_names, workspace_id: Workspace.current.display_id)
        surveys.index_by { |survey| survey.api_name }
      end

      def export(model)
        Csat::SurveyBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(model, api_name, model_hash, import_options = {})
        survey_payload = clean_survey_payload(model_hash[:config]) # remove all identifiers so that nested objects can be upserted
        set_version_user_details(survey_payload)
        if model.blank?
          survey = Csat::SurveySandboxService.call(action: :create, params: { survey: survey_payload, survey_state: get_target_survey_state(model_hash[:config], nil) })
        else
          # restore question ids and author info
          model_config_data = model.config.with_indifferent_access
          map_question_ids(model_config_data, survey_payload)
          set_product_meta(model_config_data, survey_payload)

          # to handle unpublished survey sync
          source_survey_modified = survey_payload.dig(:meta, :is_modified)
          survey_payload[:meta][:is_modified] = true unless source_survey_modified

          [:created_by, :created_at, :workspace_id].each do |key|
            survey_payload[key] = model.config[key.to_s]
          end
          survey = Csat::SurveySandboxService.call(action: :update, params: { survey: survey_payload, survey_id: model.id, model: model, survey_state: get_target_survey_state(model_hash[:config], model.config) })
        end

        unless survey && survey['id']
          raise InstanceManagement::Exceptions::ImportValidationException.new("Reached the limit of #{Csat::Constants::MAX_SURVEY_LIMIT} surveys") if survey && survey[:limit_reached]
          raise InstanceManagement::Exceptions::ImportValidationException.new('Survey with the same name already exists') if survey && survey[:duplicate_name]
          raise InstanceManagement::Exceptions::CustomException.new('Failed to create/update survey') # survey creation/updation failed, check API call logs
        end

        # survey was successfully created/updated
        target_survey = model&.config || survey
        source_survey = model_hash[:config].with_indifferent_access

        # currently state change is done separately because survey serv does not support it in create/update endpoint
        import_translations(source_survey, target_survey)

        # activate survey to propagate language changes to channels
        activation_result = (source_survey['state'].eql?(Csat::Constants::ACTIVE) && !source_survey_modified) ? Csat::SurveySandboxService.call(action: :activate, params: { survey_id: target_survey['id'], state: source_survey['state'] }) : {}
        raise InstanceManagement::Exceptions::CustomException.new('Failed to activate survey') if activation_result[:success] == false

        # if we wait for survey serv's kafka message to create instance configuration, syncing dependent entities like
        # survey triggers will fail because of lack of instance configuration of survey, so create it immediately
        survey_object = Dynamic::Csat::Survey.new(id: target_survey['id'], config: target_survey)
        survey_object.populate_configuration

        import_result(:completed, survey_object)
      end

      def find_config_by_api_name(api_name, workspace = nil)
        scoper.find { |item| api_name.eql?(item.entity_api_name) }
      end

      def batch_populate_configurations(records)
        records.each_slice(BATCH_SIZE) do |batch_records|
          first_record = batch_records.first
          first_record.class.safe_send(:bulk_populate_configuration, batch_records)
        end
      end

      def populate_all_configuration
        batch_populate_configurations(records_surveys)
      end

      def internal_url(config)
        workspace_id = fetch_workspace_id(config.workspace_api_name)
        survey_id = resolve(:SurveyConfiguration, config.entity_api_name)
        "/ws/#{workspace_id}/a/admin/surveys/#{survey_id}/edit"
      end

      private

      def records_surveys
        fetch_surveys(workspace_id: Workspace.current.display_id)
      end
    end
  end
end
