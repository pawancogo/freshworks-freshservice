# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class FormFallbackIntent
        class TemplateParams < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Message::Slack::AutoTicketCreationMethods

          def call
            template_params.merge(
              va_auto_incident_creation_enabled: va_auto_incident_creation_enabled? && auto_ticket.present?,
              video_call_link: get_live_help_url,
              room_name: get_video_link_text
            )
          end

          private

          def template_params
            {
              item_name: item.name,
              display_id: item.display_id,
              field_value_map: field_value_map,
              item_url: item_url,
              complex: complex_form?,
              button_label: button_label,
              display_message: message,
              scope: scope,
              group_id: metadata_channel_context.dig(:group_id),
              parent_thread_id: parent_thread_id,
              ext_channel_id: ext_channel_id,
              conversation_id: conversation_id,
              message_id: message_id
            }.with_indifferent_access
          end

          def item
            @_item ||= @account.catalog_items.find_by(id: first_message.dig(:service_item_data, :catalog_id))
          end

          def field_value_map
            validator.valid_fields.each_with_object({}) do |field, output|
              output[field[:name]] = field[:value]
            end
          end

          def item_url
            "#{item.catalog_item_url}?conversation_id=#{@params[:product_ticket_id]}"
          end

          def complex_form?
            form_completion_type.eql?('COMPLEX')
          end

          def form_completion_type
            first_message.dig(:service_item_data, :form_completion_type)
          end

          def button_label
            field_value_map.present? ? I18n.t('integrations.portal_template.edit_draft') : I18n.t('integrations.portal_template.enter_details')
          end

          def message_id
            channel_context[:message_id]
          end

          # Config keys match lowercase symbols (e.g. :slack); metadata often sends "SLACK".
          def agent_handover_channel_key
            channel_context&.dig(:channel_type).to_s.downcase.presence&.to_sym
          end

          def get_live_help_url
            return unless Account.current.mee_agent_live_handover?

            handover_config = Config.agent_handover_links&.config || {}
            handover_config.dig(agent_handover_channel_key, :live_help_url)
          end

          def get_video_link_text
            return unless Account.current.mee_agent_live_handover?

            handover_config = Config.agent_handover_links&.config || {}
            handover_config.dig(agent_handover_channel_key, :video_link_text)
          end

          def validator
            @_validator ||= ServiceBot::ServiceRequestFieldValidator.new(params: freddy_params)
          end

          def freddy_params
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
