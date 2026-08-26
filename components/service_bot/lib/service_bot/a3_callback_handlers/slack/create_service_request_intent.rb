# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class CreateServiceRequestIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        HANDLER = {
          DM: ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent::Dm,
          GROUP: ServiceBot::A3CallbackHandlers::Slack::CreateServiceRequestIntent::Group
        }.with_indifferent_access.freeze

        def call
          HANDLER[type].new(params: @params).call
          add_emoji_to_thread
        end

        private

        def add_emoji_to_thread
          ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: @params, emoji_name: 'admission_tickets').call
        end

        def type
          (dm_scope? || item&.private_item?) ? 'DM' : 'GROUP'
        end

        def item
          id = catalog_item_id
          return if id.blank?

          @_item ||= Account.current.catalog_items.find_by(id: id)
        end
      end
    end
  end
end
