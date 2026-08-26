# frozen_string_literal: true

module ServiceBot
  module Msteams
    # Groups freshconnect's flat whitelisted-channels response by MS Teams team.
    # Drops channels whose bot was removed (is_bot_present: false), mirroring
    # the legacy ServicebotController behaviour.
    class WhitelistedGroupsByParent
      # Prefer workspace-scoped whitelist reads to match current writes.
      # Fall back to unscoped reads to support legacy entries that may have
      # been persisted without realm_workspace_id.
      def initialize(workspace_id: nil)
        @workspace_id = workspace_id
      end

      def call
        channels
          .map { |channel| channel.is_a?(Hash) ? channel.with_indifferent_access : channel }
          .select { |channel| channel[:is_bot_present] == true && channel.dig(:group_parent, :id).present? }
          .group_by { |channel| channel[:group_parent] }
          .map do |parent, group|
            {
              id: parent[:id].to_s,
              name: parent[:name],
              whitelisted_count: group.count { |channel| channel[:is_whitelisted] == true },
              channels: group.map { |channel| channel.slice('id', 'name', 'is_whitelisted', 'is_bot_present') }
            }
          end
      end

      private

      def channels
        scoped_response = whitelist_action(workspace_id: @workspace_id).call
        return [] unless scoped_response.success?

        scoped_items = extract_items(scoped_response)
        return render_channels(scoped_items) if scoped_items.present? || @workspace_id.blank?

        legacy_response = whitelist_action.call
        return [] unless legacy_response.success?

        render_channels(extract_items(legacy_response))
      end

      def whitelist_action(workspace_id: nil)
        params = { channel_type: 'ms_teams' }
        params[:workspace_id] = workspace_id if workspace_id.present?
        ServiceBot::Actions::WhitelistedGroups.new(params)
      end

      def extract_items(response)
        (response.body || {}).with_indifferent_access.dig(:data, :items) || []
      end

      def render_channels(items)
        ServicebotBlueprint.render_as_hash(items, view: :whitelisted_groups).map(&:deep_stringify_keys)
      end
    end
  end
end
