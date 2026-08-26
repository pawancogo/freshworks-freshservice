module Users
  module Preferences
    # Default settings for user preferences
    DEFAULTS_PREFERENCES = { 
      agent_preferences: { 
        shortcuts_enabled: true,
        classic_ui_enabled: true,
        shortcuts_mapping: [],
        notification_timestamp: nil,
        starred_ticket_filters: [],
        starred_problem_filters: [],
        starred_change_filters: [],
        starred_release_filters: [],
        starred_task_filters: [],
        starred_onboarding_request_filters: [],
        starred_offboarding_request_filters: [],
        starred_alert_filters: [],
        starred_journey_request_filters: [],
        starred_journey_request_activity_filters: [],
        starred_workspace_filters: [],
        starred_workspaces: [],
        theme_preference: 'light'
        # Add new pref for agents here
      }, 
      user_preferences: {
        # Add new pref for users here
      }
    }

    STARRED_FILTERS = [:ticket, :task, :problem, :change, :release, :onboarding_request, :offboarding_request, :alert, :journey_request, :journey_request_activity, :workspace].freeze

    def merge_preferences=(pref = {})
      self.preferences = (self.preferences_without_defaults || {}).deep_merge(pref)
    end

    def clear_preferences=(pref = {})
      self.preferences = (self.preferences_without_defaults || {}).merge(pref)
    end

    def notification_timestamp
      preferences[:agent_preferences][:notification_timestamp]
    end

    def notification_timestamp=(timestamp)
      self.merge_preferences= { agent_preferences: { notification_timestamp: timestamp}}
    end

    def ticket_ui_preference=(mapping)
      self.merge_preferences=  { agent_preferences: {ticket_ui_preference: mapping}}
    end

    def ticket_ui_preference
      preferences[:agent_preferences][:ticket_ui_preference] 
    end

    def workspace_ui_preference=(mapping)
      self.merge_preferences = { agent_preferences: {client_ui_preference: mapping}}
    end

    def workspace_ui_preference
      preferences[:agent_preferences][:client_ui_preference]
    end

    def theme_preference=(value)
      self.merge_preferences= { agent_preferences: {theme_preference: value}}
    end

    def theme_preference
      preferences[:agent_preferences][:theme_preference] 
    end

    def jrny_guest_user_info=(value)
      self.merge_preferences = { user_preferences: {jrny_guest_user_info: value} }
    end

    def jrny_guest_user_info
      preferences.dig(:user_preferences, :jrny_guest_user_info)
    end

    def ocs_in_sync=(value)
      self.merge_preferences = { user_preferences: {ocs_in_sync: value} }
    end

    def auto_translate_disabled=(value)
      self.merge_preferences = { agent_preferences: {auto_translate_disabled: value} }
    end

    def ocs_in_sync?
      preferences[:user_preferences][:ocs_in_sync]
    end

    def clear_ocs_in_sync
      self.clear_preferences = {user_preferences: preferences[:user_preferences].except(:ocs_in_sync)}
    end

    STARRED_FILTERS.each do |_module|
      define_method "starred_#{_module}_filters="  do |ids|
        self.merge_preferences = { agent_preferences: { "starred_#{_module}_filters": ids } }
      end
      define_method("starred_#{_module}_filters") do
        preferences[:agent_preferences]["starred_#{_module}_filters".to_sym]
      end
    end

    [:problem, :change, :release, :task, :onboarding_request, :offboarding_request, :alert, :post_incident_report, :journey_request, :journey_request_activity].each do |_module|
      define_method "#{_module}_ui_preference="  do |mapping|
        self.merge_preferences = {agent_preferences: {"#{_module}_ui_preference": mapping}}
      end 
      define_method("#{_module}_ui_preference") do
        preferences[:agent_preferences]["#{_module}_ui_preference".to_sym] 
      end
    end

    def time_format
      @time_format || preferences.dig(:user_preferences, :time_format) || account&.time_format || FsTimeFormat::TIME_FORMATS[:default]
    end

    def time_format=(tm_format)
      tm_format = tm_format.in?(FsTimeFormat::TIME_FORMATS.values) ? tm_format : time_format
      self.merge_preferences = { user_preferences: { time_format: tm_format } }
      @time_format = tm_format
    end

    def demo_account_admin?
      preferences.dig(:agent_preferences, :user_type) == :demo_account_admin
    end

    def last_app_login_time
      preferences.dig(:user_preferences, :last_app_login_time)
    end

    def preferences_with_defaults
      DEFAULTS_PREFERENCES.deep_merge(preferences_without_defaults || {})
    end

    def starred_workspaces
      preferences[:agent_preferences][:starred_workspaces]
    end

    def starred_workspaces=(ids)
      self.merge_preferences = { agent_preferences: { 'starred_workspaces': ids } }
    end
  end
end
