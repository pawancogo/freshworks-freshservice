# frozen_string_literal: true
class UserRole
  module FreshidMethods
    # Mapping of resource types to their FreshID equivalents enum
    FRESHID_RESOURCE_TYPE_MAPS = {
      account: :ACCOUNT,
      workspace: :WORKSPACE,
      group: :GROUP
    }.freeze

    # Mapping of sub-resource types to their FreshID equivalents enum
    FRESHID_SUB_RESOURCE_TYPE_MAPS = {
      group: :GROUP
    }.freeze

    # Mapping of data scope to their FreshID equivalents enum
    FRESHID_DATA_SCOPE_MAPS = {
      'account' => :ACCOUNT,
      'entire_helpdesk' => :WORKSPACE,
      'member_groups' => :GROUP,
      'specified_groups' => :SPECIFIED_GROUP,
      'assigned_items' => :ASSIGNED_ITEMS
    }.freeze

    def create_freshid_user_role_mapping
      action = determine_action(:create)
      perform_freshid_user_role_action(action)
    end

    def update_freshid_user_role_mapping
      perform_freshid_user_role_action(:update)
    end

    def delete_freshid_user_role_mapping
      action = determine_action(:delete)
      perform_freshid_user_role_action(action)
    end

    private

    def perform_freshid_user_role_action(action)
      attributes, fid_uid_to_use = build_attributes_and_fid_uid_for(action)
      log_info_with_tags("#{action.capitalize} freshid user role mapping attributes :: #{attributes}")
      response =
        case action
        when :create
          Freshid::V2::Models::ProductUserRoleMapping.create(attributes, org_domain)
        when :update
          Freshid::V2::Models::ProductUserRoleMapping.new(id: fid_uid_to_use).update(attributes, org_domain)
        when :delete
          Freshid::V2::Models::ProductUserRoleMapping.new(id: fid_uid_to_use).destroy(attributes, org_domain)
        end
      process_response(action, response)
    end

    def process_response(action, response)
      case action
      when :delete
        if response
          log_success_message(:delete, fid_uid)
          Users::Permissions::VersionManager.increment_if_successful(response)
        else
          log_failure_message(:delete)
        end
      when :create, :update
        if response.is_a?(Hash) && response.key?(:role_info)
          user_role_mapping_id = response[:role_info].first[:user_role_mapping_id]
          save_freshid_user_role_mapping_id(user_role_mapping_id) if action == :create || (specified_groups_scope? && !destroyed?)
          log_success_message(action, user_role_mapping_id)
          Users::Permissions::VersionManager.increment_if_successful(response)
        else
          log_failure_message(action)
        end
      end
    end

    def determine_action(base_action)
      return base_action unless specified_groups_scope?
      count = spec_group_user_roles.count
      case base_action
      when :create
        (count == 1) ? :create : :update
      when :delete
        (count == 0) ? :delete : :update
      else
        base_action
      end
    end

    def build_attributes_and_fid_uid_for(action)
      if action == :create
        [fid_user_role_mapping_attrs, nil]
      else
        options = options_for_group_scope
        [fid_user_role_mapping_attrs(options), options[:fid_uid] || fid_uid]
      end
    end

    def fid_user_role_mapping_attrs(options = {})
      {
        organisation_id: Account.current.organisation.org_uid,
        product_account_id: Account.current.id.to_s,
        product_user_id: user_id.to_s,
        role_info: [build_role_info(options)]
      }
    end

    def build_role_info(options = {})
      role_info = {
        product_role_id: role_id.to_s,
        data_scope: fid_data_scope,
        applicable_resource_type: FRESHID_RESOURCE_TYPE_MAPS[:workspace],
        applicable_product_resource_id: workspace_id_for_fid.to_s
      }
      role_info[:user_role_mapping_id] = fid_uid || options[:fid_uid] if fid_uid.present? || options[:fid_uid].present?
      role_info[:sub_resources] = build_sub_resources(options) if specified_groups_scope? && (group_id.present? || options[:group_ids].present?)
      role_info
    end

    def build_sub_resources(options = {})
      [{
        applicable_sub_resource_type: FRESHID_SUB_RESOURCE_TYPE_MAPS[:group],
        applicable_product_sub_resource_ids: options[:group_ids].presence || [group_id.to_s]
      }]
    end

    def org_domain
      Account.current.organisation_domain
    end

    def workspace_id_for_fid
      Account.current.workspaces_from_cache_by_display_ids[workspace_id]&.id
    end

    def fid_data_scope
      (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && scope == User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']) ? FRESHID_DATA_SCOPE_MAPS['account'] : FRESHID_DATA_SCOPE_MAPS[User::TOKEN_MAPPING_BY_SCOPE[scope]]
    end

    def specified_groups_scope?
      scope == User::SCOPE_MAPPING_BY_TOKEN['specified_groups']
    end

    def options_for_group_scope
      return {} unless specified_groups_scope?
      {
        group_ids: spec_group_user_roles.map { |user_role| user_role.group_id.to_s },
        fid_uid: spec_group_user_roles.detect { |user_role| user_role.fid_uid.present? }&.fid_uid
      }
    end

    def spec_group_user_roles
      @spec_group_user_roles ||= user.user_roles.where(scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups']).select { |user_role| user_role.role_id == role_id && user_role.workspace_id == workspace_id }
    end

    def save_freshid_user_role_mapping_id(user_role_mapping_id)
      update_column(:fid_uid, user_role_mapping_id)
      log_info_with_tags("Saved freshid user role mapping with fid_uid=#{user_role_mapping_id} for product user role id=#{id}")
    end

    def log_success_message(operation, mapping_id)
      log_info_with_tags("Successfully #{operation}d freshid user role mapping with fid_uid=#{mapping_id} for product user role id=#{id}")
    end

    def log_failure_message(operation)
      log_error_with_tags("Failed to #{operation} freshid user role mapping for product user role id: #{id}")
    end

    def log_info_with_tags(msg)
      Rails.logger.tagged('FRESHID') { Rails.logger.info(msg) }
    end

    def log_error_with_tags(msg)
      Rails.logger.tagged('FRESHID') { Rails.logger.error(msg) }
    end
  end
end
