# frozen_string_literal: true

module ServiceBot
  module EventHandlers
    module Msteams
      class GroupDeleted
        def initialize(input = {})
          @params = input[:params]
          @account = Account.current
          @group_id = @params.dig(:item, :id)
        end

        def call
          return unless @group_id
          group_mappings.each(&:destroy)
        end

        private

        def group_mappings
          @account.servicebot_mappings.msteams.where(external_group_id: @group_id)
        end
      end
    end
  end
end
