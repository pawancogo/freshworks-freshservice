# frozen_string_literal: true
class Role
  module FreshidMethods
    def create_freshid_role
      execute_freshid_operation(:create) do |attributes|
        freshid_role = Freshid::V2::Models::ProductUserRole.create(attributes, org_domain)
        handle_create_response(freshid_role)
      end
    end

    def update_freshid_role
      execute_freshid_operation(:update) do |attributes|
        freshid_role = Freshid::V2::Models::ProductUserRole.new(id: fid_uid).update(attributes, org_domain)
        handle_update_response(freshid_role)
      end
    end

    def delete_freshid_role
      execute_freshid_operation(:delete) do |attributes|
        success = Freshid::V2::Models::ProductUserRole.new(id: fid_uid).destroy(attributes, org_domain)
        handle_delete_response(success)
      end
    end

    private

    def execute_freshid_operation(operation)
      attributes = send("freshid_role_#{operation}_attributes")
      log_info_with_tags("#{operation.capitalize} freshid role attributes :: #{attributes}")
      yield(attributes)
    end

    def handle_create_response(freshid_role)
      if freshid_role.is_a?(Hash) && freshid_role.key?(:role_id)
        fid_role_id = freshid_role[:role_id]
        save_freshid_role_id(fid_role_id)
        log_success_message(:create, fid_role_id)
      else
        log_failure_message(:create)
      end
    end

    def handle_update_response(freshid_role)
      if freshid_role.is_a?(Hash) && freshid_role.key?(:product_role)
        log_success_message(:update, fid_uid)
        Users::Permissions::VersionManager.increment_if_successful(freshid_role)
      else
        log_failure_message(:update)
      end
    end

    def handle_delete_response(success)
      if success
        log_success_message(:delete, fid_uid)
      else
        log_failure_message(:delete)
      end
    end

    def org_domain
      Account.current.organisation_domain
    end

    def freshid_role_create_attributes
      base_freshid_attributes.merge(
        permissions: combined_abilities.map(&:to_s)
      )
    end

    def freshid_role_update_attributes
      base_freshid_attributes.merge({
        add_permissions: permissions_to_add.map(&:to_s).presence,
        remove_permissions: permissions_to_remove.map(&:to_s).presence
      }.compact)
    end

    def freshid_role_delete_attributes
      {
        organisation_id: Account.current.organisation.org_uid,
        product_account_id: Account.current.id.to_s,
        product_role_id: id.to_s
      }
    end

    def base_freshid_attributes
      {
        organisation_id: Account.current.organisation.org_uid,
        product_account_id: Account.current.id.to_s,
        product_role_id: id.to_s,
        display_name: name,
        is_default: default?,
        role_type: freshid_role_type
      }
    end

    def combined_abilities
      (abilities + report_abilities) - Helpdesk::Roles::DUMMY_PRIVILEGES
    end

    def permissions_to_add
      (permission_changes[:new] - permission_changes[:old]) - Helpdesk::Roles::DUMMY_PRIVILEGES
    end

    def permissions_to_remove
      (permission_changes[:old] - permission_changes[:new]) - Helpdesk::Roles::DUMMY_PRIVILEGES
    end

    def permission_changes
      @permission_changes ||= {
        old: fetch_role_abilities(:before),
        new: fetch_role_abilities(:after)
      }
    end

    def fetch_role_abilities(direction)
      privs = previous_change_value(:privileges, direction)
      report_privs = previous_change_value(:report_privileges, direction)
      Array(role_abilities(privs)) + Array(role_report_abilities(report_privs))
    end

    def previous_change_value(key, direction)
      changes = previous_changes[key] || []
      (direction == :before) ? changes.first : changes.last
    end

    def role_abilities(privileges)
      Role.new(privileges: privileges).abilities
    end

    def role_report_abilities(report_privileges)
      Role.new(report_privileges: report_privileges).report_abilities
    end

    def save_freshid_role_id(fid_role_id)
      return unless fid_role_id
      update_column(:fid_uid, fid_role_id)
      log_info_with_tags("Saved freshid role with ID=#{fid_role_id} for product role ID=#{id}")
    end

    def log_success_message(operation, fid_uid)
      log_info_with_tags("Successfully #{operation}d freshid role with fid_uid=#{fid_uid} for product user role id=#{id}")
    end

    def log_failure_message(operation)
      log_error_with_tags("Failed to #{operation} freshid role for product role id: #{id}")
    end

    def log_info_with_tags(msg)
      Rails.logger.tagged('FRESHID') { Rails.logger.info(msg) }
    end

    def log_error_with_tags(msg)
      Rails.logger.tagged('FRESHID') { Rails.logger.error(msg) }
    end
  end
end
