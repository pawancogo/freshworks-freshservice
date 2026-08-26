# frozen_string_literal: true

module ServiceBot
  module Message
    module Msteams
      module Group
        class ReassociateHandler
          def initialize(params:)
            @params = params
          end

          def call
            post_error_message and return unless User.current.privilege?(:admin_tasks)
            dissociate_channel_mapping
            open_association_form
          end

          private

          def dissociate_channel_mapping
            ServiceBot::Message::Msteams::Group::DissociateHandler.new(params: @params).call
          end

          def open_association_form
            ServiceBot::Message::Msteams::Group::AssociateHandler.new(params: @params).call
          end

          def post_error_message
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :text_message,
              template_params: { message: I18n.t('answer_bot.do_not_have_privilege') },
              context: group_context
            ).teams_channel_payload
          end

          def group_context
            { channel_type: 'ms_teams', group_id: @params[:group_id], channel_thread_id: @params[:channel_thread_id] }
          end
        end
      end
    end
  end
end
