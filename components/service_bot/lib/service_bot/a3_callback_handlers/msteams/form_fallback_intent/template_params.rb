# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class FormFallbackIntent
        class TemplateParams < ServiceBot::A3CallbackHandlers::BaseIntent
          def call
            base_row.merge(
              ext_conversation_id: channel_context[:ext_conversation_id],
              ext_conversation_type: channel_context[:ext_conversation_type],
              va_auto_incident_creation_enabled: false,
              video_call_link: get_live_help_url,
              room_name: get_video_link_text
            )
          end

          private

          def base_row
            {
              item_name: item.name,
              display_id: item.display_id,
              field_value_map: field_value_map,
              item_url: item_url,
              complex: complex_form?,
              button_label: button_label,
              display_message: message,
              scope: scope,
              group_id: channel_context[:group_id],
              parent_thread_id: parent_thread_id,
              ext_channel_id: ext_channel_id,
              conversation_id: conversation_id
            }.with_indifferent_access
          end

          def item
            @_item ||= @account.catalog_items.find_by(id: first_message.dig(:service_item_data, :catalog_id))
          end

          def field_value_map
            validator.valid_fields.each_with_object({}) do |field_map, output|
              field = validator.item_fields_map[field_map[:name]]
              next unless field
              name  = field_map[:name].to_s
              value = field_map[:value]
              if field.service_field_type == :custom_date_time
                datetime = DateTime.parse(value.to_s)
                output["#{name}_date"] = datetime.strftime('%Y-%m-%d')
                output["#{name}_time"] = datetime.strftime('%H:%M') unless field.date_only?
              else
                output[name] = value
              end
            end
          end

          def item_url
            "#{item.catalog_item_url}?conversation_id=#{conversation_id}"
          end

          def complex_form?
            form_completion_type.eql?('COMPLEX')
          end

          def form_completion_type
            first_message.dig(:service_item_data, :form_completion_type).to_s
          end

          def button_label
            field_value_map.present? ? I18n.t('integrations.portal_template.edit_draft') : I18n.t('integrations.portal_template.enter_details')
          end

          def get_live_help_url
            return unless Account.current.mee_agent_live_handover?

            handover_config = Config.agent_handover_links&.config || {}
            channel = channel_context.dig(:channel_type).to_sym
            handover_config.dig(channel, :live_help_url)
          end

          def get_video_link_text
            return unless Account.current.mee_agent_live_handover?

            handover_config = Config.agent_handover_links&.config || {}
            channel = channel_context.dig(:channel_type).to_sym
            handover_config.dig(channel, :video_link_text)
          end

          def validator
            @_validator ||= ServiceBot::ServiceRequestFieldValidator.new(params: validate_params)
          end

          def validate_params
            {
              responses: [
                {
                  intent_meta: {
                    fields: first_message.dig(:service_item_data, :field_values),
                    service_item_id: item.id
                  }
                }
              ]
            }.with_indifferent_access
          end
        end
      end
    end
  end
end
