# frozen_string_literal: true

module ServiceBot
  module EventHandlers
    module Msteams
      class GroupParentDeleted
        def initialize(input = {})
          @group_parent_id = input[:params].dig(:item, :id)
        end

        def call
          group_parent_mappings.each(&:destroy) if @group_parent_id
        end

        private

        def group_parent_mappings
          Account.current.servicebot_mappings.msteams.where("JSON_EXTRACT(additional_settings, '$.external_group_parent_id') = '#{@group_parent_id}'")
        end
      end
    end
  end
end
