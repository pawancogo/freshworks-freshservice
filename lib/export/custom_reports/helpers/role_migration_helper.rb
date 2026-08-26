# frozen_string_literal: true
module Export::CustomReports::Helpers
  class RoleMigrationHelper
    class << self
      include Export::CustomReports::Constants::RolesConstants

      # we will do this expansion based on customer ask
      # NOTE: both report permissions and analytics expanded permissions will be available to customer if we do this
      def expand_analytics_permissions
        begin
          Account.current.roles.find_each(batch_size: 100) do |role|
            # If View Analytics is enabled then enable all child permissions ( give all report permissions )
            enable_all_analytics_permissions(role) if role.abilities.include?(:view_itil_advanced_reports)
          end
        rescue => e
          Rails.logger.error("[ExpandAnalyticsPermission] failed for acc: #{Account.current.id}, exp=> #{e.inspect}, #{e.backtrace.first}")
        end
      end

      # migrate report related role permissions to analytics
      # migration logic discussed in FS-54299
      def migrate_report_permissions
        Account.current.roles.find_each(batch_size: 100) do |role|
          begin
            role_abilities = role.abilities
            # If View Analytics is enabled then enable all child permissions ( give all report permissions )
            if role_abilities.include?(:view_itil_advanced_reports)
              enable_all_analytics_permissions(role)
            else
              analytics_permissions_needs = prepare_analytics_permissions(role_abilities)
              # if view analytics (parent) is not enabled but we need to provide sub analytics permission then we need to enable view analytics
              save_role_with_advance_reports(role, analytics_permissions_needs) if analytics_permissions_needs.present?
            end
          rescue => e
            Rails.logger.error("[AnalyticsRoleMigration] failed for acc: #{Account.current.id}, rid: #{role.id} exp=> #{e.inspect}, #{e.backtrace.first}")
          end
        end
        Rails.logger.info("[AnalyticsRoleMigration] completed for acc: #{Account.current.id}")
      end

      private

      def save_role_with_advance_reports(role, permissions)
        old_priv = role.privileges
        old_report_priv = role.report_privileges
        role.set_report_privileges(permissions)
        role.privilege_list = role.abilities + [:view_itil_advanced_reports]
        RoleUpdateService.new({role_obj: role}).call
        Rails.logger.info("[AnalyticsRoleMigration] done for acc: #{Account.current.id},#{role.id},#{old_priv},#{role.privileges},#{old_report_priv},#{role.report_privileges}")
      end

      def enable_all_analytics_permissions(role)
        old_priv = role.report_privileges
        role.set_report_privileges(ALL_REPORT_PERMISSIONS)
        role.update_columns(report_privileges: role.report_privileges) if role.report_privileges_changed?
        Rails.logger.info("[AnalyticsRoleMigration] done for acc: #{Account.current.id},#{role.id},#{old_priv},#{role.report_privileges}")
      end

      def prepare_analytics_permissions(role_abilities)
        analytics_permissions = []
        REPORTS_MODULE_NAMES.each do |module_name|
          if no_permission?(module_name, role_abilities)
            # no permission enabled for ticket module and ticket default report is enabled then give analytics view access
            analytics_permissions.concat(ANALYTICS_PERMISSION_GROUPS[:"#{module_name}_view_access"]) if module_name == 'ticket' && role_abilities.include?(:view_default_ticket_reports)
          elsif view_edit_delete?(module_name, role_abilities) || view_edit?(module_name, role_abilities)
            analytics_permissions.concat(ANALYTICS_PERMISSION_GROUPS[:"#{module_name}_full_access"])
          else
            analytics_permissions.concat(ANALYTICS_PERMISSION_GROUPS[:"#{module_name}_view_access"])
          end
        end
        # give view timesheet access if default reports enabled
        # timesheet default report case
        analytics_permissions.concat(ANALYTICS_PERMISSION_GROUPS[:timesheet_view_access]) if role_abilities.include?(:view_default_ticket_reports)
        analytics_permissions
      end

      def view_edit_delete?(module_name, role_abilities)
        (REPORT_PERMISSION_GROUPS[:"#{module_name}_view_edit_delete"] - role_abilities).empty?
      end

      def view_edit?(module_name, role_abilities)
        (REPORT_PERMISSION_GROUPS[:"#{module_name}_view_edit"] - role_abilities).empty?
      end

      def no_permission?(module_name, role_abilities)
        (REPORT_PERMISSION_GROUPS[:"#{module_name}_view_edit_delete"] & role_abilities).empty?
      end
    end
  end
end
