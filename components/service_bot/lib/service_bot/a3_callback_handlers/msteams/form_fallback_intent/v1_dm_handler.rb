# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class FormFallbackIntent
        class V1DmHandler < ServiceBot::A3CallbackHandlers::BaseIntent
          SUBMIT_ACTION_PREFIX = 'FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_'

          def call
            ServiceBot::Actions::V1::PostMessage.new(payload: form_fill_payload).call
          end

          private

          def form_fill_payload
            ServiceBot::Message::PayloadFactory.new(
              template: :a3_msteams_sr_partial_form_fill,
              values: v1_template_values,
              to: channel_context&.dig(:user_email),
              params: payload_factory_params
            ).call
          end

          def v1_template_values
            tp = template_params.with_indifferent_access
            complex = ActiveModel::Type::Boolean.new.cast(tp[:complex])
            button_label = tp[:button_label].presence

            {
              display_message: tp[:display_message].to_s,
              show_open_portal: complex,
              item_url: tp[:item_url].to_s,
              open_portal_title: "#{I18n.t('integrations.slack_template.open_portal')} ↗️ ",
              show_simple_submit: !complex && button_label.present?,
              button_label: button_label.to_s,
              submit_action_id: "#{SUBMIT_ACTION_PREFIX}#{tp[:scope]}",
              display_id: tp[:display_id],
              trace_id: trace_id_for_submit(tp),
              conversation_id: tp[:conversation_id].to_s,
              field_value_map_json: (tp[:field_value_map] || {}).to_json,
              ext_conversation_id: tp[:ext_conversation_id].to_s,
              ext_conversation_type: tp[:ext_conversation_type].to_s,
              show_gen_ai_disclaimer: Account.current.conversational_support_in_msteams_channel? || Account.current.chat_ai_agent_studio_enabled?,
              gen_ai_disclaimer_text: "*#{I18n.t('answer_bot.templates.gen_ai_disclaimer_message')}*"
            }
          end

          def trace_id_for_submit(merged_template_params)
            @params[:product_ticket_id].presence ||
              metadata_channel_context&.dig(:fs_request_id).presence ||
              metadata_channel_context&.dig(:trace_id).presence ||
              merged_template_params[:conversation_id].to_s
          end

          def template_params
            @template_params ||= TemplateParams.new(params: @params).call
          end

          def payload_factory_params
            @params.merge(channel_context: channel_context || {})
          end
        end
      end
    end
  end
end
