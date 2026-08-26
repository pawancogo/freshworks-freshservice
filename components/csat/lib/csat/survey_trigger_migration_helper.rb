# frozen_string_literal: true
module Csat
  module SurveyTriggerMigrationHelper
    def migrate_csat_survey_trigger(survey, migrated_survey, survey_payload)
      ss_survey_id = migrated_survey['id']
      transformed_trigger = transform_trigger_condition(survey, ticket_field_mapping)
      Rails.logger.info "Transformed trigger condition: #{transformed_trigger}"
      trigger_state = fetch_trigger_state(survey)
      config = { condition_data: transformed_trigger }
      regulate_hash = fetch_regulate_hash(survey)
      config[:regulate] = regulate_hash if regulate_hash.present?
      trigger_name = "#{survey.name}"
      channels = fetch_channels(survey, ss_survey_id)
      user_id = survey.user_id || Account.current.system_user_from_cache.id
      trigger_payload = {
        name: "#{trigger_name} (Trigger)",
        trigger_type: SurveyTrigger.trigger_types[:transactional], # Event based
        survey_id: ss_survey_id,
        active: trigger_state,
        module_id: 1, # only for ticket module
        event: transform_trigger_event(survey),
        config: config,
        audience: ['requester'],
        channels: channels,
        survey_info: {
          name: survey.name,
          state: survey_payload[:state],
          workspace_id: Workspace.current.display_id,
          api_name: migrated_survey['api_name']
        },
        created_at: survey.created_at,
        updated_at: survey.updated_at,
        created_by: user_id,
        updated_by: user_id,
        position: survey.position,
        migrated_trigger: true
      }
      create_trigger(survey, trigger_payload)
    end

    private

    def create_trigger(survey, payload)
      Rails.logger.info "Survey trigger payload: #{payload}"
      survey_trigger = Workspace.current.survey_triggers.create!(payload)
      # map survey trigger to survey
      survey.config[:survey_migrated_info] = (survey.config[:survey_migrated_info] || {}).merge(survey_trigger_id: survey_trigger.id)
      survey.update_columns(config: survey.config)
    end

    def fetch_regulate_hash(survey)
      survey.config[:regulate]&.each_with_object({}) do |(key, value), regulate_hash|
        regulate_hash[key] = value.to_i if value.present?
      end
    end

    def fetch_trigger_state(survey)
      return survey.active unless [Survey::RESOLVED_NOTIFICATION, Survey::CLOSED_NOTIFICATION].include?(survey.send_while)
      survey.send_while.eql?(Survey::CLOSED_NOTIFICATION) ? ::EmailNotification::TICKET_CLOSED : ::EmailNotification::TICKET_RESOLVED
      email_notification = Workspace.current.email_notifications.find_by(notification_type: ::EmailNotification::TICKET_CLOSED) || Workspace.primary_workspace.email_notifications.find_by(notification_type: ::EmailNotification::TICKET_CLOSED)
      email_notification.requester_notification && survey.active
    end

    def fetch_channels(survey, ss_survey_id)
      send_while = survey.send_while
      return [{ 'type' => Constants::EMAIL_EMBED_CHANNEL }] if [Survey::ANY_EMAIL_RESPONSE, Survey::SPECIFIC_EMAIL_RESPONSE].include?(send_while)
      email_collector_id = create_email_trigger_collector(survey, ss_survey_id)
      button_placeholder_content = survey.config[:csat_link_text].presence || 'Take the survey'
      [
        { id: email_collector_id, type: Constants::EMAIL_CHANNEL },
        { type: Constants::PORTAL_CHANNEL,
          portal_content: 'Rate your experience regarding this ticket.',
          button_placeholder_content: button_placeholder_content
        }
      ]
    end

    def ticket_field_mapping
      field_mapping = Workspace.current.all_ticket_fields_from_cache.each_with_object({}) do |field, field_map|
        case field.field_type
        when 'custom_lookup', 'custom_multi_select_dropdown', 'custom_multi_lookup'
          field_map[field.prefered_ff_col] = { name: "cf_#{field.field_display_name}", type: field.field_type }
        when 'custom_dropdown', 'custom_text', 'custom_paragraph', 'custom_checkbox', 'custom_number', 'custom_decimal', 'nested_field', 'nested_child', 'custom_date', 'custom_content'
          field_map[field.name] = { name: "cf_#{field.field_display_name}", type: field.field_type }
        else
          field_map[field.name] = { name: field.field_display_name, type: field.field_type } if (field.respond_to?(:default) && field.default) || (field.respond_to?(:default?) && field.default?)
        end
      end
      field_mapping.merge!(MigrationConstants::S_DEFAULT_FIELDS)
      Rails.logger.info "Field mapping: #{field_mapping}"
      field_mapping
    end

    def value_from_data_source(data_source, value)
      case data_source
      when 'assets'
        record = Cmdb::ConfigItem.find_by(id: value)
        {
          value: record&.name,
          asset_tag: record&.asset_tag
        }
      when 'locations'
        value
      when 'requesters', 'agents', 'all_users'
        record = User.find_by(id: value)
        {
          value: record&.name,
          email: record&.email
        }
      when 'departments'
        record = Itil::Department.find_by(id: value)
        {
          value: record&.name
        }
      when 'vendors'
        record = Itil::Vendor.find_by(id: value)
        {
          value: record&.name
        }
      else
        fetch_business_object(data_source, value)
      end
    end

    def fetch_business_object(data_source, value)
      # business object lookup
      if data_source.start_with?('bo_')
        lego_entity_id = Itil::BusinessObject.find_by(id: data_source.split('_').last).lego_entity_id
        lego_record = Lego::LegoRecord.where(lego_entity_id, { bo_display_id: value }).data.first
        {
          value: lego_record.data[:name]
        }
      else
        Rails.logger.info "data source is not present: #{data_source} value: #{value}"
        { value: value }
      end
    end

    def transform_cond_value(value, type, csat_cond, is_convert)
      return value unless is_convert
      return value unless %w[is includes is_not does_not_include selected not_selected].include?(csat_cond[:operator])
      case type
      when 'default_ticket_type'
        find_ticket_type(value)
      when 'default_agent', 'default_priority', 'default_urgency', 'default_impact', 'default_department', 'default_source', 'default_requester'
        value.to_i
      when 'custom_lookup', 'custom_multi_lookup'
        transformed_value = value_from_data_source(csat_cond[:data_source], value)
        transformed_value[:id] = value.to_i if transformed_value.is_a?(Hash)
        transformed_value
      when 'custom_multi_select_dropdown'
        Helpdesk::PicklistValue.find_by(display_id: value)&.value
      when 'custom_checkbox'
        csat_cond[:operator]
      else
        value
      end
    end

    def find_ticket_type(value)
      Workspace.current.ticket_types_from_cache.detect { |d| d.value == value }&.id
    end

    def transform_trigger_condition(survey, field_mapping)
      criteria = survey.config[:condition_data]&.keys&.first
      return {} if criteria.blank?
      Rails.logger.info "condition_data: #{survey.config[:condition_data]}"
      Rails.logger.info "Criteria: #{criteria}"
      trigger_conditions = survey.config[:condition_data][criteria].each_with_object([]) do |csat_cond, trigger_cond|
        csat_field_name, csat_operator, csat_value = csat_cond.symbolize_keys.values_at(:name, :operator, :value)
        field_type = field_mapping.dig(csat_field_name, :type)
        is_convert = MigrationConstants::S_VALUE_CONVERTION_FOR_DATATYPE[field_type]
        trigger_value =
          if csat_value.is_a?(Array)
            csat_value.map { |value| transform_cond_value(value, field_type, csat_cond, is_convert) }
          else
            transform_cond_value(csat_value, field_type, csat_cond, is_convert)
          end
        formatted_cond = {
          name: field_mapping.dig(csat_field_name, :name),
          operator: (field_type != 'custom_checkbox') ? csat_operator : 'is',
        }
        formatted_cond[:value] = trigger_value unless %w[is_empty is_not_empty].include?(csat_operator)
        trigger_cond << formatted_cond
      end
      { "#{criteria}" => trigger_conditions }
    end

    def transform_trigger_event(survey)
      case survey.send_while
      when Survey::CLOSED_NOTIFICATION
        status_id = Workspace.current.ticket_status_values_from_cache.detect { |status| status.closed? }.status_id
        { name: 'status', from: '--', to: status_id }
      when Survey::RESOLVED_NOTIFICATION
        status_id = Workspace.current.ticket_status_values_from_cache.detect { |status| status.resolved? }.status_id
        { name: 'status', from: '--', to: status_id }
      when Survey::ANY_EMAIL_RESPONSE
        { name: Constants::ALL_REPLIES }
      else
        { name: Constants::MANUALLY_SELECTED }
      end
    end

    def create_email_trigger_collector(survey, ss_survey_id)
      channel_payload = {
        channel: Constants::EMAIL_CHANNEL,
        state: 'DRAFT',
        surveyId: ss_survey_id,
        is_transactional: true,
        channel_info: {
          email_channel_info: {
            email_body_bottom: '<p>Regards,</p><p>{{service_desk_name}}</p>',
            email_body: '<p>Hi {{ticket.requester.firstname}},</p><p><br></p><p>Your feedback matters! Please take a moment to rate your recent support experience.</p>',
            preheader: 'Your feedback is important to us!',
            subject: 'Rate your support experience -  {{ticket.id}}: {{ticket.subject}}',
            test_mail_text: 'This is a test email. Response to this will not be recorded.',
            display: {
              show_button: survey.config[:csat_link_text].present?,
              text: survey.config[:csat_link_text].presence || 'Take the survey'
            }
          }
        }
      }
      result = SurveyCollectorService.call(action: :add_collector, params: { survey_id: ss_survey_id, survey_workspace_id: Workspace.current.display_id, survey_collector: channel_payload })
      result['id'] if result.key?('id')
    end
  end
end
