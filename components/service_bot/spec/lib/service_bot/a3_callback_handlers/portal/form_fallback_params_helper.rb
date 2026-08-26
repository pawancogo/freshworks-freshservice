# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      module FormFallbackParamsHelper
        def form_fallback_params(form_completion_type:, catalog_id:, message_content: 'Please provide the remaining details.', field_values: nil)
          first_message = {
            type: 'text',
            message_content: { content: message_content },
            service_item_data: {
              form_completion_type: form_completion_type,
              catalog_id: catalog_id,
              field_values: field_values
            }.compact
          }
          {
            intent: 'FORM_FALLBACK',
            product_ticket_id: '42',
            product_user_id: 'user-123',
            intent_params: {
              messages: [first_message]
            },
            metadata: {
              channel_context: {
                channel_type: 'support_portal',
                event_type: 'message_received',
                rts_channel: 'rts-channel-123',
                request_id: 'req-123'
              }
            }
          }.with_indifferent_access
        end

        def partial_form_fallback_params(catalog_id:, field_values: nil, message_content: 'Please provide the remaining details.')
          form_fallback_params(form_completion_type: 'PARTIAL', catalog_id: catalog_id, message_content: message_content, field_values: field_values)
        end

        def complex_form_fallback_params(catalog_id:, message_content: 'Please provide the remaining details.')
          form_fallback_params(form_completion_type: 'COMPLEX', catalog_id: catalog_id, message_content: message_content)
        end
      end
    end
  end
end
