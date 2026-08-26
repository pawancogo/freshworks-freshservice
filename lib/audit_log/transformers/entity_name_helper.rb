# frozen_string_literal: true
module AuditLog
  module Transformers
  module EntityNameHelper
    extend ActiveSupport::Concern

    def get_user_name(user_id)
      get_user_attribute(user_id)
    end

    def get_user_attribute(user_id, attribute_name: :name)
      if user_id.nil?
        AuditLog::Transformers::TransformerConstants::NONE
      else
        user = ::Account.current.users.find_by(id: user_id)
        user.nil? ? I18n.t("audit_log.jolt_common.description.forgotten_user") : user.send(attribute_name)
      end
    end
    def get_category_name(category_id)
      if category_id.nil?
        AuditLog::Transformers::TransformerConstants::NONE
      else
        category = ::Account.current.catalog_categories.find_by(id: category_id)
        category.nil? ? I18n.t("audit_log.jolt_common.description.deleted_category") : category.name
      end
    end

    def get_department_name(department_id)
      if department_id.nil?
        AuditLog::Transformers::TransformerConstants::NONE
      else
        department = ::Account.current.departments.find_by(id: department_id)
        return department.name unless department.nil?
        ::Account.current.msp_enabled? ? I18n.t("audit_log.jolt_common.description.msp_deleted_department") : I18n.t("audit_log.jolt_common.description.deleted_department")
      end
    end

    def get_location_name(location_id)
      if location_id.nil?
        AuditLog::Transformers::TransformerConstants::NONE
      else
        location = ::Account.current.cmdb_locations.find_by(id: location_id)
        location.nil? ? I18n.t("audit_log.jolt_common.description.deleted_location") : location.name
      end
    end

    def get_group_name(group_id)
      if group_id.nil?
        I18n.t("audit_log.jolt_common.description.none")
      else
        group = ::Account.current.groups_from_cache.detect { |group| group.id == group_id }
        group.nil? ? I18n.t("audit_log.jolt_common.description.deleted_group") : group.name
      end
    end

    def get_group_names(group_ids)
      return get_group_name(group_ids) unless group_ids.is_a?(Array)
      group_ids.map { |group_id| get_group_name(group_id) }.join(', ')
    end

    def get_role_names(role_ids)
      if role_ids.blank?
        get_none_value
      else
        role_names = ::Account.current.roles_from_cache.filter_map { |role| role.name if role_ids.include?(role.id) }.join(', ')
        role_names.presence || I18n.t('audit_log.jolt_common.description.deleted_role')
      end
    end

    def get_workspace_names(workspace_ids)
      if workspace_ids.blank?
        get_none_value
      else
        workspace_names = ::Account.current.workspaces_from_cache.filter_map { |ws| ws.name if workspace_ids.include?(ws.display_id) }.join(', ')
        workspace_names.presence || I18n.t('audit_log.jolt_common.description.deleted_workspace')
      end
    end

    def get_canned_response_folder_name(folder_id)
      if folder_id.nil?
        get_none_value
      else
        folder = ::Account.current.canned_response_folders.find_by(id: folder_id)
        folder.nil? ? I18n.t("audit_log.jolt_common.description.deleted_folder") : folder.display_name
      end
    end

    def process_canned_response_folder_changes(folder_changes)
      old_folder_name, new_folder_name = get_canned_response_folder_name(folder_changes[0]), get_canned_response_folder_name(folder_changes[1])
      I18n.t("audit_log.jolt_common.description.update_quotes", field:  I18n.t("admin.audit_log.canned_response.folder_id"), previous_val: old_folder_name, new_val: new_folder_name)
    end

    def get_none_value
      I18n.t("audit_log.jolt_common.description.none")
    end
  end
  end
end
