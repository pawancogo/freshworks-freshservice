# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      class SaveGroupChannelMapping
        include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
        delegate :errors, to: :servicebot_mapping

        def initialize(params:)
          @params = params
        end

        def execute
          servicebot_mapping.save
        end

        def valid?
          valid_access? && valid_channel? && valid_group? && valid_group_association?
        end

        private

        def valid_access?
          return true if User.current.privilege?(:admin_tasks)
          servicebot_mapping.errors.add(:base, I18n.t('answer_bot.do_not_have_privilege'))
          false
        end

        def valid_group?
          return true if Account.current.groups.find_by(id: payload_value[:group_id])
          servicebot_mapping.errors.add(:base, I18n.t('answer_bot.templates.invalid_group_id'))
          false
        end

        def valid_group_association?
          return true if Account.current.servicebot_mappings.msteams.find_by(mappable_id: payload_value[:group_id]).blank?
          servicebot_mapping.errors.add(:base, I18n.t('answer_bot.templates.group_already_associated_to_channel'))
          false
        end

        def valid_channel?
          return true if Account.current.servicebot_mappings.msteams.find_by(external_group_id: channel_id).blank?
          servicebot_mapping.errors.add(:base, I18n.t('answer_bot.templates.channel_already_associated'))
          false
        end

        def servicebot_mapping
          @servicebot_mapping ||= Account.current.servicebot_mappings.msteams.build(attributes)
        end

        def attributes
          {
            mappable_id: payload_value[:group_id],
            external_group_id: channel_id,
            additional_settings: additional_settings
          }
        end

        def additional_settings
          {
            channel_name: channel_name,
            priorities: [],
            external_group_parent_id: team_id,
            team_name: team_name
          }
        end

        def team_name
          begin
            group_parents = ServiceBot::Actions::GroupParents.new({ act_as: 'bot' }).call
            group_parents.body.with_indifferent_access.dig(:data, :items).find { |team| team[:group_parent_id].to_s == team_id.to_s }.dig(:realm_team_name)
          rescue => e
            raise "Error :: Fetching Team data from Freshconnect services: #{e}"
          end
        end

        def channel_name
          begin
            team_channels = ServiceBot::Actions::MsteamsGroups.new({ group_parent_id: team_id, act_as: 'bot' }).call
            team_channels.body.with_indifferent_access.dig(:data, :items).find { |channel| channel[:id].to_s == channel_id.to_s }.dig(:realm_channel_name)
          rescue => e
            raise "Error :: Fetching channel data from Freshconnect services: #{e}"
          end
        end
      end
    end
  end
end
