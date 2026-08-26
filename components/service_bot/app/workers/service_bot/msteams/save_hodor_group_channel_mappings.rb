# frozen_string_literal: true

module ServiceBot
  module Msteams
    class SaveHodorGroupChannelMappings
      def initialize(params: nil)
        @params = params
        @account = Account.current
      end

      def call
        save_group_channel_data
        migrated!
      end

      private

      def save_group_channel_data
        Rails.logger.info "#{Thread.current[:message_uuid]}  Hodor group channel data migration started for account : #{@account.id}"
        Rails.logger.info "#{Thread.current[:message_uuid]} account already migrated? : #{account_migrated?}"
        return if account_migrated?
        migrate_account
        Rails.logger.info "#{Thread.current[:message_uuid]} Hodor group channel data migration completed for account : #{@account.id}"
      end

      def migrate_account
        hodor_group_channels.each do |hodor_group_channel|
          collab_group_channel = collab_group_channels[hodor_group_channel['remote_channel_id']]
          if collab_group_channel.blank?
            Rails.logger.info "#{Thread.current[:message_uuid]} Channel not found in collab group channel api for account: #{@account.id} with realm_channel_id: #{hodor_group_channel['remote_channel_id']}"
            next
          end
          save_group_channel_mapping_data(hodor_group_channel['local_group_id'], collab_group_channel)
        end
      end

      def collab_group_channels
        @_collab_group_channels ||= ServiceBot::Msteams::CollabGroupChannelsMapper.new.call
      end

      def hodor_group_channels
        @_hodor_group_data ||= VirtualAgent::FreshchannelProxy.new(
          headers: headers,
          body: payload.to_json,
          request_method: :post,
          url: url,
          handler_type: :channels
        ).call.body
      end

      def headers
        {
          'Content-Type' => 'application/json',
          'Accept' => 'application/json'
        }
      end

      def payload
        {
          "auth_key": @account.msteams_app.generate_jwt_token,
          "tenant_id": ServiceBot::Msteams::CurrentTenant.new(tenant_id: @params&.dig(:tenant_id)).configs[:inputs]['tenant_id']
        }
      end

      def save_group_channel_mapping_data(fs_group_id, channel_details)
        return if group_not_found?(fs_group_id) || group_mapping_exist?(fs_group_id, channel_details[:id])
        @account.servicebot_mappings.msteams.build({ mappable_id: fs_group_id,
                                                     external_group_id: channel_details[:id],
                                                     additional_settings: additional_settings(channel_details)
                                                   }).save
      end

      def group_mapping_exist?(fs_group_id, external_group_id)
        @account.servicebot_mappings.msteams.where(mappable_id: fs_group_id, external_group_id: external_group_id).present?
      end

      def group_not_found?(fs_group_id)
        @account.groups.where(id: fs_group_id).blank?
      end

      def additional_settings(channel_details)
        {
          channel_name: channel_details[:realm_channel_name],
          team_name: channel_details[:realm_team_name],
          priorities: [],
          external_group_parent_id: channel_details[:group_parent_id]
        }
      end

      def url
        "#{Integrations::OauthHelper::get_oauth_keys.dig('msteams', 'bot_url')}/fs/group_channels"
      end

      def account_migrated?
        BaseRedis.sismember?(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
      end

      def migrated!
        BaseRedis.sadd(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
      end
    end
  end
end
