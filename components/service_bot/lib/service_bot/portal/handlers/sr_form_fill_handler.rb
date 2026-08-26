# frozen_string_literal: true

module ServiceBot
  module Portal
    module Handlers
      class SrFormFillHandler < BaseIntentHandler
        include ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper
        def content_type
          'ticket'
        end

        def action_array
          [build_base_action]
        end

        private

        def build_base_action
          base_action = {
            id: action_id,
            type: 'button',
            text: button_text,
            data: {
              service_item_id: @template_params[:service_item_id]
            }
          }

          base_action[:data][:fields] = @template_params[:fields] if @template_params[:fields]

          base_action
        end

        def button_text
          @template_params[:fields].present? ? I18n.t('integrations.portal_template.edit_draft') : I18n.t('integrations.portal_template.enter_details')
        end

        def action_id
          if @template_params[:fields]
            'FS_SERVICE_BOT_SUPPORT_PORTAL_EDIT_SERVICE_REQUEST'
          else
            'FS_SERVICE_BOT_SUPPORT_PORTAL_PLACE_SERVICE_REQUEST'
          end
        end
      end
    end
  end
end
