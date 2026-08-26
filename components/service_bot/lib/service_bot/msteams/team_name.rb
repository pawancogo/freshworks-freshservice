# frozen_string_literal: true
module ServiceBot
  module Msteams
    class TeamName
      def initialize(params:)
        @params = params
      end

      def call
        team_name
      end

      private

      def team_name
        begin
          group_parent.find { |team| team[:group_parent_id].to_s == @params[:group_parent_id].to_s }&.dig(:realm_team_name) if group_parent
        rescue => e
          Rails.logger.error "Error :: Fetching Team data from Freshconnect services: #{e}"
          ""
        end
      end

      def group_parent
        ServiceBot::Actions::GroupParents.new({ act_as: 'bot' }).call.body.with_indifferent_access.dig(:data, :items)
      end
    end
  end
end
