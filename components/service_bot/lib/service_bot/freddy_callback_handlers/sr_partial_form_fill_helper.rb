# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module SrPartialFormFillHelper
      def item
        @_item ||= @account.catalog_items.find_by(id: intent_meta[:service_item_id])
      end

      def intent_meta
        @_intent_meta ||= @params[:responses][0]['intent_meta']
      end

      def validator
        @_validator ||= ServiceBot::ServiceRequestFieldValidator.new(params: @params)
      end

      def button_label
        if complex_form_intent?
          (@params.dig(:channel_context, :channel_type) == "GCHAT") ? "#{I18n.t('integrations.service_bot.gchat.enter_details')} ↗" : I18n.t('integrations.slack_template.place_request')
        elsif button_label_based_on_status
          I18n.t(button_label_based_on_status)
        end
      end

      def button_label_based_on_status
        @_button_label_based_on_status ||= ServiceBot::PARTIAL_FORM_BUTTON_LABEL[form_status]
      end

      def multiturn_not_supported_message
        complex_form? ? complex_form_message : I18n.t('integrations.slack_template.unsupported_multiturn_form')
      end

      def complex_form_message
        (@params.dig(:channel_context, :channel_type) == "GCHAT") ? I18n.t('integrations.service_bot.gchat.complex_form') : I18n.t('integrations.slack_template.complex_form')
      end

      def form_status
        intent_meta[:status]
      end

      def display_message
        complex_form_intent? ? multiturn_not_supported_message : I18n.t(ServiceBot::PARTIAL_FORM_MESSAGE[form_status])
      end

      def complex_form?
        return @_complex_form if defined?(@_complex_form)
        @_complex_form = item.va_complex_form?(channel: channel_name, workspace_id: @params.dig(:channel_context, :channel_unique_id))
      end

      def channel_name
        @params[:channel_context][:channel_type].gsub('_', '').downcase.to_sym
      end

      def complex_form_intent?
        @params[:responses].first['intent_type'].eql?('create_service_request_complex_form')
      end
    end
  end
end
