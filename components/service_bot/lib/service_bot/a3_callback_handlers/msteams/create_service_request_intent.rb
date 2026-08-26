# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      # A3 top-level intent +CREATE_SERVICE_REQUEST+ — mirrors Slack routing: DM vs GROUP, private catalog item → DM.
      class CreateServiceRequestIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        HANDLER = {
          v1_dm: ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V1DmHandler,
          v2_dm: ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V2DmHandler,
          GROUP: ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::Group
        }.with_indifferent_access.freeze

        def call
          HANDLER[type].new(params: @params).call
        end

        private

        def type
          (dm_scope? || item&.private_item?) ? dm_type : 'GROUP'
        end

        def dm_type
          v2_account? ? :v2_dm : :v1_dm
        end

        def v2_account?
          Account.current.msteams_v2_account?
        end

        def item
          @_item ||= catalog_item_from_service_item_data
        end
      end
    end
  end
end
