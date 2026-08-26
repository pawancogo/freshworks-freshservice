# frozen_string_literal: true
module Change
  module AutoRefreshHelper
    include RtsHelper
    MAX_CHANNELS = 10
    CHANNEL_NAMES = {
      all: 'fs_change_list_global',
      ws: 'fs_change_list_ws_%{ws_id}',
      group: 'fs_change_list_group_%{group_id}',
      assigned: 'fs_change_list_user_%{user_id}',
      details: 'fs_change_update_%{change_id}' # used only in details page, all other above channel names are for index page.
    }.deep_freeze

    def change_auto_refresh_enabled?
      chatbot_setting.present?
    end

    def auto_refresh_options
      channel_names = (@action == :show) ? show_channel_names : esm_index_channel_names
      {
        rtsConfig: {
          rtsToken: generate_rts_jwt_token(channel_names, "change_#{@action}"),
          rtsAccountId: chatbot_setting.rts_account_id,
          rtsUrl: ConvUiConfig['rts_url'],
          userId: current_user.id.to_s
        },
        channelNames: channel_names,
        userPrivileges: user_options
      }
    end

    private

    def show_channel_names
      [CHANNEL_NAMES[:details] % { change_id: @item.display_id }]
    end

    def esm_index_channel_names
      scopes = user_options[:scope]

      channels = add_esm_group_channels(scopes)
      add_ws_channels(channels, scopes)

      channels << assignee_channel if scopes[:assigned]&.[](:ws).present? && !channels.include?(assignee_channel)
      channels
    end

    # @param scopes - has list of groups,ws, access and it's ids
    # @return ['fs_change_list_group_1', 'fs_change_list_group_1'] - List of channels.
    # @note If the user has more than 10 (max channels) group access, we subscribe to the workspace access the user has.
    def add_esm_group_channels(scopes)
      return [] if (group_gp = scopes[:group]&.[](:gp)).blank?
      exceeds_channel_limit?(group_gp) ? ws_channels(scopes[:group][:ws]) : group_channels(group_gp)
    end

    # @param - channels - [fs_change_list_group_1], scopes - has list of groups,ws, access and it's ids
    # @return - return value is ignored, channels value is changed in this.
    # @note - if list of channels is along with workspace is hitting the max limit, we subscribe only (replaced the old value) to the global channel 'fs_change_list_global'
    # else we subscribe to the workspace channel of the user.
    def add_ws_channels(channels, scopes)
      return if (all_scope_ws = scopes[:all]&.[](:ws)).blank?
      if exceeds_channel_limit?(channels + all_scope_ws) # checking if group channels and workspace channels exceeds the limit.
        channels.replace([CHANNEL_NAMES[:all]])
      else
        channels.push(*ws_channels(all_scope_ws))
      end
    end

    def user_options
      @user_options ||= {}.tap do |user_opt|
        user_opt[:scope] = user_scope
        user_opt[:groups] = current_user.privileged_groups(CommonConstants::VIEW_PRIVILEGE_MAPPING[:change])
      end
    end

    def user_scope
      current_user.privileged_workspaces_groups_by_scope(:change, CommonConstants::VIEW_PRIVILEGE_MAPPING[:change])
    end

    def group_channels(group_ids)
      group_ids.map { |g_id| CHANNEL_NAMES[:group] % { group_id: g_id } } + [assignee_channel]
    end

    def ws_channels(ws_ids)
      ws_ids.map { |ws_id| CHANNEL_NAMES[:ws] % { ws_id: ws_id } }
    end

    def assignee_channel
      CHANNEL_NAMES[:assigned] % { user_id: current_user.id }
    end

    # @param - entity can be either groups or workspaces or both and always an array.
    # @return - Boolean
    # to check if the no of groups/ws access is greater than the max channel limit.
    def exceeds_channel_limit?(entity)
      entity.size > MAX_CHANNELS
    end
  end
end
