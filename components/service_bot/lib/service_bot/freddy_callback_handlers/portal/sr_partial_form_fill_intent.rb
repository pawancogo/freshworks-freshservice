# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class SrPartialFormFillIntent < BaseIntent
        def call
          item.present? ? post_message_to_handler : post_cant_find_anything
        end

        private

        def template_name
          :sr_partial_form_fill
        end

        def template_params
          {
            message: I18n.t('integrations.portal_template.unsupported_form', item_name: item.name),
            service_item_id: intent_meta[:service_item_id],
            fields: intent_meta[:fields]
          }
        end

        def item
          @_item ||= @current_account.catalog_items.find_by(id: intent_meta[:service_item_id])
        end

        def post_cant_find_anything
          ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent.new(params: @params).call
        end
      end
    end
  end
end
