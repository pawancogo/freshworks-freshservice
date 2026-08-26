# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      class FormFallbackPartialIntent < FormFallbackBaseIntent
        def call
          item.present? ? post_message_to_handler : post_cant_find_anything
        end

        private

        def post_cant_find_anything
          ServiceBot::A3CallbackHandlers::Portal::UnknownIntent.new(params: @params).call
        end

        def template_name
          :sr_partial_form_fill
        end

        def template_params
          {
            message: message_text,
            service_item_id: item.id,
            fields: service_item_data[:field_values] || []
          }
        end
      end
    end
  end
end
