# frozen_string_literal: true
module Csat
  module SurveyTriggerSandboxHelper
    include SurveySandboxHelper

    def fields_based_on_type(trigger_type)
      trigger_type.eql?(SurveyTrigger.trigger_types[:scheduled]) ? Account.current.contact_form.contact_fields_from_cache : Workspace.current.all_ticket_fields_from_cache
    end

    def picklist_configuration_based_on_type(trigger_type)
      trigger_type.eql?(SurveyTrigger.trigger_types[:scheduled]) ? :ContactFieldChoiceConfiguration : :TicketPicklistConfiguration
    end

    def picklist_based_on_type(trigger_type, field)
      trigger_type.eql?(SurveyTrigger.trigger_types[:scheduled]) ? field.custom_field_choices : field.picklist_values
    end

    def add_cf_prefix(field_name)
      "cf_#{field_name}"
    end

    def field_module_type(trigger_type)
      if trigger_type.eql?(SurveyTrigger.trigger_types[:scheduled])
        :UserFieldConfiguration
      else
        :TicketFieldConfiguration
      end
    end

    def lookup_class_mapper(trigger_type)
      if trigger_type.eql?(SurveyTrigger.trigger_types[:scheduled])
        Constants::USER_FIELD_LOOKUP_CLASS_MAPPER
      else
        Constants::TICKET_FIELD_LOOKUP_CLASS_MAPPER
      end
    end

    def add_language_templates(survey_id, survey_workspace_id, survey_collector, language_templates)
      return { success: true } unless survey_collector['channel'].eql?(Constants::EMAIL_CHANNEL) && language_templates.present?
      language_templates.keys.each_with_object({ success: true }) do |template_language, result|
        template = language_templates[template_language]
        language_collector = survey_collector.deep_dup
        language_collector['language'] = template_language
        email_channel_info = language_collector.dig('channel_info', 'email_channel_info')
        %w[subject preheader email_body_bottom email_body footer display copyright test_email unsubscribe].each { |field| email_channel_info[field] = template[field] }
        response = SurveyCollectorService.call(action: :update_collector, params: { survey_id: survey_id, survey_workspace_id: survey_workspace_id,  survey_collector: language_collector, survey_collector_id: language_collector['id']})
        result[:success] = !(response[:success] == false)
      end
    end

    def perform_channel_action(action, target_survey_id, survey_workspace_id, channels, channel_wise_args: {})
      failed_channels = []
      success_results = channels.each_with_object([]) do |channel, result|
        response = SurveyCollectorService.call(action: action, params: { survey_id: target_survey_id, survey_workspace_id: survey_workspace_id }.merge(channel_wise_args.fetch(channel, {})))
        if response[:success] == false || !add_language_templates(target_survey_id, survey_workspace_id, response, channel_wise_args.fetch(channel, {}).dig(:survey_collector, :language_templates))[:success]
          failed_channels << channel
        else
          result << response
        end
      end
      [failed_channels, success_results]
    end

    def clean_collector_payload(collector_payload)
      collector_copy = collector_payload.deep_dup
      remove_recursive(collector_copy, 'id')

      collector_copy
    end

    def same_collector?(source_collector, target_collector)
      cleaned_source_collector = clean_collector_payload(source_collector)
      cleaned_target_collector = clean_collector_payload(target_collector)

      cleaned_source_collector == cleaned_target_collector
    end

    def portal_to_web_app(collector)
      return collector unless collector['channel'].eql? Constants::PORTAL_CHANNEL
      collector['channel'] = Constants::WEB_APP
      collector
    end

    def self.web_app_to_portal(collector, portal_data = nil)
      return collector unless collector && collector['channel'].eql?(Constants::WEB_APP)
      collector['channel'] = Constants::PORTAL_CHANNEL
      return collector unless portal_data
      collector['portal_content'] = portal_data['portal_content']
      collector['button_placeholder_content'] = portal_data['button_placeholder_content']
      collector
    end

    def self.add_language_templates(trigger, collector)
      return collector unless collector && collector['channel'].eql?(Constants::EMAIL_CHANNEL)
      pending_languages = collector['builder_languages'] - [collector['language']]
      collector['language_templates'] = pending_languages.each_with_object({}) do |language, result|
        email_template = SurveyCollectorService.call(action: :fetch_email_template, params: { survey_id: trigger.survey_id, survey_collector_id: collector['id'], survey_workspace_id: trigger.survey_info['workspace_id'], language: language})
        result[language] = email_template
      end
    end

    def update_channels(source_trigger_hash, target_trigger_hash, survey_workspace_id)
      # TODO: use bulk api to update collectors once platform supports it for create/update actions
      target_survey_id = target_trigger_hash[:survey_id]

      source_collectors = source_trigger_hash[:collectors].map { |collector| portal_to_web_app(collector.with_indifferent_access) }
      target_collectors = target_trigger_hash[:collectors].map { |collector| portal_to_web_app(collector.with_indifferent_access) }

      source_collector_channel_map = source_collectors.index_by { |collector| collector['channel'] }
      target_collector_channel_map = target_collectors.index_by { |collector| collector['channel'] }

      # add channels that do not exist
      channels_to_add = source_collector_channel_map.keys - target_collector_channel_map.keys
      channel_wise_args = channels_to_add.index_with { |channel| { survey_collector: (source_collector_channel_map[channel].deep_dup) } }
      failed_channels, success_results = perform_channel_action(:add_collector, target_survey_id, survey_workspace_id, channels_to_add, channel_wise_args: channel_wise_args)
      target_collector_channel_map = target_collector_channel_map.merge(success_results.index_by { |collector| collector['channel'] })

      # update channels that already exist
      channels_to_update = source_collector_channel_map.keys & target_collector_channel_map.keys
      # do not include in update if the collector configuration is the same
      channels_to_update = channels_to_update.reject { |channel| same_collector?(source_collector_channel_map[channel], target_collector_channel_map[channel]) }
      channel_wise_args = channels_to_update.index_with do |channel|
        { survey_collector: source_collector_channel_map[channel], survey_collector_id: target_collector_channel_map[channel]['id'] }
      end
      failed_to_update, success_results = perform_channel_action(:update_collector, target_survey_id, survey_workspace_id, channels_to_update, channel_wise_args: channel_wise_args)
      target_collector_channel_map = target_collector_channel_map.merge(success_results.index_by { |collector| collector['channel'] })
      failed_channels += failed_to_update

      # delete channels that do not exist
      channels_to_delete = target_collector_channel_map.keys - source_collector_channel_map.keys
      channel_wise_args = channels_to_delete.index_with { |channel| { survey_collector_id: target_collector_channel_map[channel]['id'] } }
      failed_to_delete, _ = perform_channel_action(:remove_collector, target_survey_id, survey_workspace_id, channels_to_delete, channel_wise_args: channel_wise_args)
      (channels_to_delete - failed_to_delete).each { |channel| target_collector_channel_map.delete(channel) }
      failed_channels += failed_to_delete

      # convert web app -> portal
      SurveyTriggerSandboxHelper.web_app_to_portal(target_collector_channel_map[Constants::WEB_APP], source_collector_channel_map[Constants::WEB_APP])

      [target_collector_channel_map.values.map { |collector| { id: collector['id'], type: collector['channel'], portal_content: collector['portal_content'], button_placeholder_content: collector['button_placeholder_content']  }.compact }, failed_channels]
    end
  end
end
