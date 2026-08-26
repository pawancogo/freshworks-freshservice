# frozen_string_literal: true

module ServiceBot
  module Message
    module Msteams
      module Group
        class AssociateHandler
          def initialize(params:)
            @params = params
          end

          def call
            (valid_access? && existing_group_channel_mapping.blank? && groups.present?) ? post_success_message : post_error_message
          end

          private

          def post_success_message
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :associate_group_channel_card,
              template_params: template_params,
              context: group_context
            ).teams_channel_payload
          end

          def template_params
            { groups: GroupBlueprint.render_as_hash(groups.sort_by { |group| group.name.downcase }, view: :service_bot) }
          end

          def valid_access?
            User.current.privilege?(:admin_tasks)
          end

          def existing_group_channel_mapping
            group_channels_scoper.find_by(external_group_id: @params[:group_id])
          end

          def groups
            Account.current.groups.includes(:agents).where.not(id: group_channels_scoper.pluck(:mappable_id))
          end

          def group_channels_scoper
            @_group_channels_scoper ||= Account.current.servicebot_mappings.msteams
          end

          def post_error_message
            ServiceBot::Actions::PostMessage.new(payload: error_payload).call
          end

          def error_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: group_context,
              template: :simple_message_msteams,
              template_params: { message: error_message, weight: 'Default' }
            ).teams_channel_payload
          end

          def error_message
            case
            when !valid_access?
              I18n.t('answer_bot.do_not_have_privilege')
            when existing_group_channel_mapping.present?
              I18n.t('answer_bot.templates.channel_already_associated')
            else
              I18n.t('answer_bot.templates.fs_groups_already_assigned')
            end
          end

          def group_context
            { channel_type: 'ms_teams', group_id: @params[:group_id], channel_thread_id: @params[:channel_thread_id] }
          end
        end
      end
    end
  end
end
