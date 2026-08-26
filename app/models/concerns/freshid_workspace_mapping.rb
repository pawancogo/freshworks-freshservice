# frozen_string_literal: true

module FreshidWorkspaceMapping
  extend ActiveSupport::Concern

  included do
    def self.sync_workspace_mappings_for_user(user)
      return unless Account.current&.er_rbac_platform_integration? && user&.freshid_user_id.present?

      user.workspace_privileges.each do |ws_privilege|
        next if ws_privilege.workspace.blank?

        ws_privilege.send(:map_user_to_workspace_in_freshid)
      end
    end
  end

  private

  def map_user_to_workspace_in_freshid
    return unless freshid_mapping_eligible?

    workspace_mapping_params = { product_workspace_id: workspace.id.to_s }
    workspace_mapping_params[:is_leader] = true if respond_to?(:leader) && leader

    freshid_params = build_freshid_params(
      product_workspaces_to_map: [workspace_mapping_params]
    )

    response = Freshid::V2::Models::UserWorkspace.map_user_to_workspace(
      freshid_params,
      Account.current.org_domain
    )

    Users::Permissions::VersionManager.increment_if_successful(response)
    response
  end

  def unmap_user_from_workspace_in_freshid
    return unless freshid_mapping_eligible?
    freshid_params = build_freshid_params(
      product_workspace_ids_to_unmap: [workspace.id.to_s]
    )

    response = Freshid::V2::Models::UserWorkspace.unmap_user_from_workspace(
      freshid_params,
      Account.current.org_domain
    )

    log_freshid_error(freshid_params, response) unless response_successful?(response)

    Users::Permissions::VersionManager.increment_if_successful(response)
    response
  end

  def freshid_mapping_eligible?
    Account.current.er_rbac_platform_integration? && user.freshid_user_id.present? && workspace.present?
  end

  def build_freshid_params(workspace_params)
    {
      user_id: user.freshid_user_id.to_s,
      account_id: Account.current.freshid_account_id.to_s,
      workspace_relation: self.class::FRESHID_WORKSPACE_RELATION
    }.merge(workspace_params)
  end

  def sync_leader_status_to_freshid
    return unless Account.current.er_rbac_platform_integration? && user.freshid_user_id.present? && workspace.present?

    params = {
      user_id: user.freshid_user_id.to_s,
      account_id: Account.current.freshid_account_id.to_s,
      product_workspace_id: workspace.id.to_s,
      is_leader: leader,
      workspace_relation: self.class::FRESHID_WORKSPACE_RELATION
    }
    org_domain = Account.current.org_domain

    response = Freshid::V2::Models::UserWorkspace.update_user_workspace_mapping_properties(params, org_domain)

    Users::Permissions::VersionManager.increment_if_successful(response)
    response
  end

  def response_successful?(response)
    response&.dig(:status) == true
  end

  def log_freshid_error(freshid_params, response)
    Rails.logger.error(
      '[FreshID Workspace Mapping] unmap_user_from_workspace failed - ' \
      "User: #{user.freshid_user_id}, " \
      "Workspace: #{workspace.id}, " \
      "Params: #{freshid_params.inspect}, " \
      "Response: #{response.inspect}"
    )
  end
end
