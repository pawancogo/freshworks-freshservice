# frozen_string_literal: true

module ServiceBot
  module Message
    module Msteams
      module Group
        class DissociateHandler
          def initialize(params:)
            @params = params
            @errors = []
          end

          def call
            delete_servicebot_mapping
            post_message_to_teams_channel
          end

          private

          def valid_access?
            @errors << I18n.t('answer_bot.do_not_have_privilege') and return false unless User.current.privilege?(:admin_tasks)
            true
          end

          def delete_servicebot_mapping
            return unless valid_access?
            group_channel_mapping = Account.current.servicebot_mappings.msteams.find_by(external_group_id: @params[:group_id])
            @errors << I18n.t('answer_bot.templates.association_not_found') and return unless group_channel_mapping
            group_channel_mapping.destroy
          end

          def post_message_to_teams_channel
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :text_message,
              template_params: { message: message },
              context: group_context
            ).teams_channel_payload
          end

          def message
            @errors.present? ? @errors.first : I18n.t('answer_bot.templates.group_dissociation_success_message')
          end

          def group_context
            { channel_type: 'ms_teams', group_id: @params[:group_id], channel_thread_id: @params[:channel_thread_id] }
          end
        end
      end
    end
  end
end
