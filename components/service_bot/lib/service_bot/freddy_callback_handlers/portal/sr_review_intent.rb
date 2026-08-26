# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class SrReviewIntent < BaseIntent
        include ServiceBot::FreddyCallbackHandlers::SrFormStatus
        include ServiceBot::FreddyCallbackHandlers::SrReviewHelper
        def call
          if validator.valid?
            post_message_to_handler
          else
            send_feedback
            ServiceBot::FreddyCallbackHandlers::Portal::SrPartialFormFillIntent.new(params: params_with_form_fill_status).call
          end
        end

        private

        def validator
          @_validator ||= ServiceBot::ServiceRequestFieldValidator.new(params: @params)
        end

        def template_name
          :simple_message
        end

        def template_params
          {
            message: message_text
          }
        end
        def message_text
          intent_meta[:fields].present? ? field_confirmation_message : I18n.t('integrations.portal_template.sr_confirmation', item_name: item.name)
        end
        def random_description
          ServiceBot::ViewHelper.random_description('integrations.slack_template.sr_review', item_name: item.name)
        end

        def field_confirmation_message
          fields = label_value_map
          review_message = "#{random_description}\n\n"
          fields.each do |f|
            review_message << "**#{f[:label]}**\n\n"
            review_message << "#{f[:value]}\n\n"
          end
          review_message.strip
        end

        def item
          @_item ||= @current_account.catalog_items.find_by(id: intent_meta[:service_item_id])
        end
      end
    end
  end
end
