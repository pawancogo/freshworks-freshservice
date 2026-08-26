module Agents
  module Preferences   
  
    def preferences
      self.user.preferences[:agent_preferences]
    end

    # Helpers for getting and settings user based keyboard shortcuts enable/disable
    def shortcuts_enabled?
      preferences[:shortcuts_enabled]
    end

    def shortcuts_enabled=(enabled)
      update_preferences({:shortcuts_enabled => enabled})
    end

    # Helpers for getting and setting classic ui switch toggle
    def classic_ui_enabled?
      preferences[:classic_ui_enabled]
    end

    def classic_ui_enabled=(enabled)
      update_preferences({ classic_ui_enabled: enabled })
    end

    # Helpers for getting and setting ui migration banner dismissal
    def dew_migration_banner_dismissed?
      preferences[:dew_migration_banner_dismissed]
    end

    def dew_migration_banner_dismissed=(dismissed)
      update_preferences({ dew_migration_banner_dismissed: dismissed })
    end

    # Removing accessibility preference for all agents in ember_dashboard.
    def accessibility_enabled?
      false
    end

    # Removing accessibility preference for all agents in ember_dashboard. TODO: Deprecate agent controller action (toggle_accessibility).
    def accessibility_enabled=(enabled)
    end

    def freshchat_restore_id
      preferences[:freshchat_restore_id]
    end

    def freshchat_restore_id=(token)
      update_preferences(freshchat_restore_id: token)
    end

    # Helpers for getting and settings user based keyboard shortcuts key mapping
    def shortcuts_mapping
      preferences[:shortcuts_mapping]
    end

    def shortcuts_mapping=(mapping)
      update_preferences({:shortcuts_mapping => mapping})
    end

    def custom_dashboard
      preferences.try(:[],:custom_dashboard)
    end

    def custom_dashboard=(mapping)
      update_preferences({custom_dashboard: mapping})
    end

    def work_schedule_banner_disabled?
      preferences[:work_schedule_banner_disabled]
    end

    def work_schedule_banner_disabled=(bool)
      update_preferences({ work_schedule_banner_disabled: bool })
    end

    def holiday_theme_enabled?
      preferences[:holiday_theme_enabled]
    end

    def holiday_theme_toggled?
      preferences.key?(:holiday_theme_enabled)
    end

    def holiday_theme_enabled=(bool)
      update_preferences({ holiday_theme_enabled: bool })
    end

    def per_page_count=(per_page_count)
      update_preferences({ per_page_count: per_page_count })
    end

    private

      def update_preferences(settings = {})
        self.user.merge_preferences = { :agent_preferences => settings }
      end

  end
end