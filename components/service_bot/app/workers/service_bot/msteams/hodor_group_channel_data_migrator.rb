# frozen_string_literal: true

module ServiceBot
  module Msteams
    class HodorGroupChannelDataMigrator
      def initialize(params)
        @params = params
      end

      def call
        migrate_group_channel_data
      end

      private

      def migrate_group_channel_data
        @params[:account_ids].present? && migrate_data_for_specified_accounts
      end

      def migrate_data_for_specified_accounts
        @params[:account_ids].each do |account_id|
          begin
            Sharding.select_shard_of(account_id) do
              Account.fetch_by_id(account_id).make_current
              ServiceBot::Msteams::SaveHodorGroupChannelMappings.new(params: @params).call
            end
          rescue
            Rails.logger.info "#{Thread.current[:message_uuid]} Account not found in shard: #{account_id}"
          end
        end
      end

      def msteams_application_id
        Integrations::Application.find_by(name: 'msteams').id
      end
    end
  end
end
