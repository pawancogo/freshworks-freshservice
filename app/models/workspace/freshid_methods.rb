# frozen_string_literal: true
class Workspace 
  module FreshidMethods
    extend ActiveSupport::Concern
  # @param fid_sync_as [Symbol, nil] When set (e.g. :create), forces that FID sync path instead of
  #   inferring from +transaction_type+ (needed when replaying create sync outside AR callbacks,
  #   e.g. AlohaPostSignupFidSyncWorker).
  def create_or_update_workspace_at_fid(fid_sync_as: nil)
    org_domain = account.organisation_domain
    return if org_domain.blank?

    action = fid_sync_as || transaction_type
    if action == :create
      create_workspace(org_domain)
    else
      # update workspace if it exists in FreshID or create it if it doesn't
      fid_workspace = fetch_fid_workspace(org_domain)
      fid_workspace.nil? ? create_workspace(org_domain) : update_workspace(fid_workspace, org_domain)
    end
  rescue Exception => e
    log_error(e)
    raise e
  end

  def fetch_fid_workspace(org_domain)
    Freshid::V2::Models::Workspace.get_workspace(workspace_identifier_attributes, org_domain)
  end

  def create_workspace(org_domain)
    params = freshid_workspace_attributes.merge!(create_workspace_attributes)
    Rails.logger.info("create_workspace org_domain=#{org_domain.inspect} params=#{params.inspect}")
    res = Freshid::V2::Models::Workspace.create(params, org_domain)
    Rails.logger.info("create_workspace response=#{res.inspect}")
    raise 'Failed to create workspace' if res.nil? || res == false

    # Increment version after successful workspace creation
    Users::Permissions::VersionManager.increment_if_successful(res)
    res
  end

  def update_workspace(fid_workspace, org_domain)
    workspace_details = freshid_workspace_attributes.merge!(updated_workspace_attributes).except(:product_account_id)
    hash = workspace_identifier_attributes
    hash[:workspace_details] = workspace_details
    res = fid_workspace.update(hash, org_domain)
    raise ActiveRecord::Rollback, 'Failed to update workspace' if res.nil? || res == false

    # Increment version after successful workspace update
    Users::Permissions::VersionManager.increment_if_successful(res)
    res
  end

  def log_error(exception)
    Rails.logger.info "Error while creating/updating workspace - #{exception.message}"
    Rails.logger.info "Error while creating/updating workspace - #{exception.backtrace.join("\n\t")}"
  end

  def delete_workspace_at_fid
    org_domain = account.organisation_domain
    return if org_domain.blank?

    fid_workspace = Freshid::V2::Models::Workspace.get_workspace(workspace_identifier_attributes, org_domain)
    # delete only if there is a workspace exists in FreshID
    res = fid_workspace.nil? ? nil : fid_workspace.destroy(workspace_identifier_attributes, org_domain)

    # Increment version after successful workspace deletion
    Users::Permissions::VersionManager.increment_if_successful(res) unless res.nil?
    res
  end

  def workspace_identifier_attributes
    {
      product_account_id: account_id.to_s,
      workspace_identifier: {
        product_workspace_id: id.to_s
      }
    }
  end

  def freshid_workspace_attributes
    attributes = {
      product_account_id: account_id.to_s,
      product_workspace_id: id.to_s,
      name: name,
      product_display_id: display_id.to_s,
      state: state_name.upcase,
      template_type: template_type,
      workspace_extensions: { },
      workspace_strategy_request: {
        workspace_type: WorkspaceStrategies::Helpers::Workspace.fetch('workspace_type')
      }
    }

    attributes[:is_domain_validation_enabled] = (new_helpdesk_permissible_domains.present? && new_helpdesk_permissible_domains.length > 0) || email_domains.present?
    attributes
  end

  def create_workspace_attributes
    {
      allowed_email_domain_suffix: new_helpdesk_permissible_domains || [],
      primary: primary ? 1 : 0,
      restricted: restricted ? 1 : 0
    }
  end

  def updated_workspace_attributes
    {
      add_email_domain_suffix: new_helpdesk_permissible_domains || [],
      remove_email_domain_suffix: removed_helpdesk_permissible_domains || [],
      primary_value: primary ? 1 : 0,
      restricted_value: restricted ? 1 : 0
    }
  end
  end
end
