# frozen_string_literal: true

module Csat
  class SurveyTriggerBlueprint < ApplicationBlueprint
    view :associated_skeleton do
      fields :name, :description, :survey_id, :position
      field :survey do |survey_trigger|
        survey_trigger.survey_hash
      end
    end

    view :skeleton do
      fields :event, :audience, :workspace_id
      field :trigger_type do |survey_trigger|
        survey_trigger.trigger_type_before_type_cast
      end
      field :channels do |survey_trigger|
        survey_trigger.channels.reject { |channel| channel['hidden'] == true }
      end
      field :created_by_name do |survey_trigger|
        survey_trigger.user&.deactivated_name
      end
      field :active do |survey_trigger|
        survey_trigger.active?
      end
      field :condition_data do |survey_trigger|
        survey_trigger.condition_data
      end
      field :regulate do |survey_trigger|
        survey_trigger.regulate
      end
      field :survey_link_expiry_in_days do |survey_trigger|
        survey_trigger.survey_link_expiry_in_days
      end
      field :reminder_days do |survey_trigger|
        survey_trigger.reminder_days
      end
      field :schedule do |survey_trigger|
        survey_trigger.schedule
      end
    end

    view :private_show do
      include_view :skeleton
      field :condition_data do |survey_trigger|
        survey_trigger.resolved_condition_data
      end
    end

    view :table_ui_private do
      include_view :associated_skeleton
      field :workspace_id
      field :channels do |survey_trigger|
        survey_trigger.channels.reject { |channel| channel['hidden'] == true }
      end
      field :active do |survey_trigger|
        survey_trigger.active?
      end
      field :created_by_name do |survey_trigger|
        survey_trigger.user&.deactivated_name
      end
      field :trigger_type do |survey_trigger|
        survey_trigger.trigger_type_before_type_cast
      end
    end

    view :channels_export do
      fields :survey_id
      field :survey_workspace_api_name do |trigger, _options|
        Account.current.workspaces_from_cache_by_display_ids[trigger.survey_info['workspace_id'].to_i].entity_api_name
      end
      field :collectors do |trigger, _options|
        associated_collectors = trigger.channels.reject { |collector| collector['hidden'] }
        associated_collector_ids = associated_collectors.collect { |collector| collector['id'] }
        collectors = []
        if associated_collector_ids.present?
          collectors = Csat::SurveyCollectorService.call(action: :bulk_fetch_collectors, params: { survey_id: trigger.survey_id, collector_ids: associated_collector_ids, survey_workspace_id: trigger.survey_info['workspace_id']})
          portal_collector = trigger.channels.find { |collector| collector['type'] == Constants::PORTAL_CHANNEL }
          collectors.each do |collector|
            SurveyTriggerSandboxHelper.web_app_to_portal(collector, portal_collector)
            SurveyTriggerSandboxHelper.add_language_templates(trigger, collector)  # collectors can support multiple language templates, add all the language templates
          end
        end
        collectors
      end
    end

    view :config_export do
      include_view :channels_export
      fields :name, :description, :trigger_type, :active, :module_id, :survey_info, :event, :config, :audience
      transform SurveyTriggerTransformer
    end

    view :config_dependencies do
      transform SurveyTriggerTransformer.new({ dependency: true })
      transform InstanceManagement::DependencyTransformer
    end
  end
end
