# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module V2
        module StaticActions
          class ShowMyApprovals
            include ServiceBot::Helpers::AccountDomainHelper
            include ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::StaticActionsHelper
            include ServiceBot::Message::PayloadTypeResolver
            DEFAULT_LIST_SIZE = 6

            def initialize(params:)
              @params = params
            end

            def call
              ask_user_to_check_dm_in_channel
              approvals.present? ? post_approval_list : post_error_card
            end

            private

            def approvals
              Account.current.approvals_writes_to_service? ? approvals_list_from_service : approvals_list_from_db
            end

            def post_error_card
              ServiceBot::Actions::PostMessage.new(payload: message_payload).call
            end

            def post_approval_list
              ServiceBot::Actions::PostMessage.new(payload: approvals_payload).call
            end

            def message_payload
              if Account.current.mee_msteams_streaming?
                dm_or_streaming_payload(template: :text_message, template_params: { message: message })
              else
                ServiceBot::Actions::MessagePayloadFactory.new(
                  context: @params[:channel_context],
                  template: :text_message,
                  template_params: { message: message }
                ).teams_dm_payload
              end
            end

            def approvals_payload
              if Account.current.mee_msteams_streaming?
                dm_or_streaming_payload(template: :approval_list, template_params: template_values)
              else
                ServiceBot::Actions::MessagePayloadFactory.new(
                  context: @params[:channel_context],
                  template: :approval_list,
                  template_params: template_values
                ).teams_dm_payload
              end
            end

            def template_values
              Itil::ApprovalBlueprint.render_as_hash(approvals, view: :channel_list, root: :approvals, meta: { approvals_count: approvals.length, account_domain: account_domain })
            end

            def approvals_list_from_service
              ServiceBot::Approval::ServiceHandler.new(options: { per_page: DEFAULT_LIST_SIZE }).pending_approvals_with_meta[:approvals]
            end

            def approvals_list_from_db
              Account.current.approvals.newest.itil_approvals(User.current.id).includes([:approvable]).send(:requested_approvals).limit(DEFAULT_LIST_SIZE)
            end

            def message
              I18n.t('answer_bot.all_caught_up')
            end
          end
        end
      end
    end
  end
end
