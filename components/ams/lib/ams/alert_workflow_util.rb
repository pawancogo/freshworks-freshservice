# frozen_string_literal: true

# Usage: To identify the ams account type based on temp flags
#     Case 1 : (Existing Accounts without Alert Workflows)
#             ams_automator - false
#             alert_rules_migration - false
#     Case 2 : (Alert Rules Migration Accounts)
#             ams_automator - true
#             alert_rules_migration - true
#     Case 3 : (Newly Onboarded Accounts with Alert Workflows)
#             ams_automator - true
#             alert_rules_migration - false
module Ams
  module AlertWorkflowUtil
    extend self

    def legacy_ams_account?
      !Account.current.alert_automator? && !Account.current.alert_rules_migration?
    end

    def alert_rules_migration_account?
      Account.current.alert_rules_migration?
    end

    def alert_automator_only_account?
      Account.current.alert_automator?
    end
  end
end
