# frozen_string_literal: true

module Ams
  module ConfigsHelper
    def save_alert_config
      # not required to be created for every testcase
      ams_workspace = Workspace.primary_workspace.make_current
      Config.clear_cache_for(:alert_management, ams_workspace.display_id)
      return Config.alert_management(ams_workspace) if Config.alert_management(ams_workspace)

      Config.alert_management = {
        ams_account_id: rand(1..10),
        secret: SecureRandom.hex(140),
        url: SecureRandom.hex(140),
        workspace: ams_workspace,
      }
      Config.alert_management(ams_workspace)
    end

    def destroy_alert_config
      Workspace.primary_workspace.make_current
      Config.destroy_alert_management!
    end
  end
end
