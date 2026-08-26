# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      module StaticActions
        class ShowMyApprovals < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::Helpers::AccountDomainHelper
          include ServiceBot::A3CallbackHandlers::Msteams::TicketApprovalsData
          include ServiceBot::Message::PayloadTypeResolver

          DEFAULT_LIST_SIZE = 6
          APPROVAL_LIST_I18N = %i[fetch_approval_display view_all_approvals].freeze

          def call
            ask_user_to_check_dm_in_channel
            post_approvals_list
          end

          private

          def v1_account?
            !Account.current.msteams_v2_account?
          end

          def ask_user_to_check_dm_in_channel
            return if dm_scope? || v1_account?

            ServiceBot::Actions::PostMessage.new(payload: check_dm_payload_for_redirect).call
          end

          def post_approvals_list
            post_action_class = v1_account? ? ServiceBot::Actions::V1::PostMessage : ServiceBot::Actions::PostMessage
            post_action_class.new(payload: payload).call
          end

          def payload
            return post_approved_not_found_response if approvals.blank?
            return v1_approval_list_payload if v1_account?

            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                template: :approval_list,
                template_params: template_params_for_approval_list
              )
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :approval_list,
                template_params: template_params_for_approval_list
              ).teams_dm_payload
            end
          end

          def v1_approval_list_payload
            ServiceBot::Message::PayloadFactory.new(
              template: :approval_list,
              values: v1_approval_list_values,
              to: channel_context&.dig(:user_email),
              params: payload_factory_params
            ).call
          end

          def v1_approval_list_values
            {
              message: I18n.t('answer_bot.approvals_show_message', user_name: @current_user.first_name(strip: true)),
              approvals: approvals,
              meta: { approvals_count: approvals.size, account_domain: account_domain },
              translations: approval_list_translations
            }
          end

          def approval_list_translations
            APPROVAL_LIST_I18N.index_with { |key| I18n.t("answer_bot.templates.#{key}") }
          end

          def payload_factory_params
            @params.merge(channel_context: channel_context || {})
          end

          def check_dm_payload_for_redirect
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :msteams_redirect_to_tab,
              template_params: {
                message_tab_url: ServiceBot::FreddyCallbackHandlers::Msteams::DeepLinkUrlHelper.message_tab_url,
                message: I18n.t('answer_bot.templates.servicebot_tickets_and_approvals')
              }
            ).teams_channel_payload
          end

          def post_approved_not_found_response
            return v1_empty_message_payload if v1_account?

            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                template: :text_message,
                template_params: { message: empty_approvals_message }
              )
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :text_message,
                template_params: { message: empty_approvals_message }
              ).teams_dm_payload
            end
          end

          def v1_empty_message_payload
            ServiceBot::Message::PayloadFactory.new(
              template: :simple_message_text,
              values: { message: empty_approvals_message },
              to: channel_context&.dig(:user_email),
              params: payload_factory_params
            ).call
          end

          def template_params_for_approval_list
            {
              approvals: approvals,
              meta: { approvals_count: approvals.size, account_domain: account_domain }
            }
          end

          def approvals
            @approvals ||= get_approvals&.first(DEFAULT_LIST_SIZE)&.map { |approval| build_approval(approval) } || []
          end

          def build_approval(approval)
            approval = approval.with_indifferent_access
            ticket = (approval[:approvable] || {}).with_indifferent_access
            {
              approval_id: approval[:id],
              human_display_id: ticket[:human_display_id],
              subject: ticket[:subject],
              type: approval[:approvable_type].to_s
            }
          end

          def empty_approvals_message
            I18n.t('answer_bot.all_caught_up')
          end
        end
      end
    end
  end
end
