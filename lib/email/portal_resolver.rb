# frozen_string_literal: true

# Resolves the portal record to use in email notifications based on
# notification intent rather than caller-specific recipient labels.
module Email::PortalResolver
  extend self

  RESOLUTION_TYPES = %i[requester non_user recipient workspace agent task_fulfiller global_module].freeze

  # resolution_type - one of:
  #   :requester - requester / requested for / initiator style resolution
  #   :non_user - recipient-agnostic workflow / bulk notification resolution
  #   :recipient - recipient-aware resolution for the recipient
  #   :workspace - workspace default resolution, independent of user access
  #   :agent - workspace default resolution for agent notifications
  #   :task_fulfiller - contextual resolution for approvals / task fulfilment flows
  #   :global_module - account-level resolution for global entities
  #
  # recipient        - notification recipient when recipient access matters
  # workspace        - workspace tied to the entity (optional)
  # requester        - requester / requested for / initiator (optional)
  # source_portal    - entity originating portal to prefer when still valid
  # Returns a Portal record or nil.
  def resolve(resolution_type:, recipient: nil, workspace: nil, requester: nil, source_portal: nil)
    return nil if !Account.current.multiple_portals_itsm_enabled?

    if Account.current.portals.count == 1
      Rails.logger.info("Only one portal in account, returning main portal from cache")
      return Account.current.main_portal_from_cache
    end

    # Some upstream `workspace` fallbacks (e.g. Itil::Approval#workspace,
    # Approval::Record::Base#workspace) return the Account when no workspace
    # is associated. Account does not respond to portal_ids_with_global_mapping,
    # so we normalize anything that isn't a Workspace to nil here.
    workspace = nil unless workspace.is_a?(Workspace)

    caller_trace = caller(1, 4).join("\n  ")
    Rails.logger.info("[PortalResolver] resolve called with resolution_type=#{resolution_type} workspace=#{workspace&.id} requester=#{requester&.id} recipient=#{recipient&.id}\n  Caller:\n  #{caller_trace}")

    portal =
      case resolution_type
      when :requester, :non_user
        resolve_for_recipient(user: requester, workspace: workspace, source_portal: source_portal)
      when :workspace, :agent
        resolve_for_workspace(workspace)
      when :recipient
        resolve_for_recipient(user: recipient, workspace: workspace, source_portal: source_portal)
      when :task_fulfiller
        task_fulfiller = recipient
        resolve_for_task_fulfiller(recipient: task_fulfiller, workspace: workspace, source_portal: source_portal, requester: requester)
      when :global_module
        resolve_for_global_module(user: recipient, workspace: workspace)
      else
        raise ArgumentError, "Unknown resolution_type: #{resolution_type}"
      end
    portal ||= Account.current.main_portal_from_cache
    Rails.logger.info("Portal resolved for resolution_type: #{resolution_type} is: #{portal.inspect}")
    portal
  rescue StandardError => e
    Rails.logger.error("Email::PortalResolver#resolve failed for resolution_type: #{resolution_type}, error: #{e.class}: #{e.message}\n#{e.backtrace.join("\n")}")
    Account.current.main_portal_from_cache
  end

  private

  def resolve_for_recipient(user:, workspace:, source_portal: nil)
    user_accessible_portals = accessible_workspace_portals(user, workspace)
    user_accessible_portals = user_accessible_portals(user) if workspace.blank?
    user_accessible_portals = [] unless valid_user?(user)
    return source_portal if workspace_portal?(source_portal, workspace) && accessible_portal?(source_portal, user_accessible_portals)

    oldest(user_accessible_portals) || oldest_workspace_portal(workspace)
  end

  def resolve_for_workspace(workspace)
    return Account.current.main_portal_from_cache if workspace.blank?
    # preferred_portal=preferred_portal(workspace)
    # return preferred_portal if preferred_portal.present?
    oldest_workspace_portal(workspace)
  end

  def resolve_for_global_module(user:, workspace:)
    accessible_portals = accessible_workspace_portals(user, workspace)
    accessible_portals = workspace_portals(workspace) if user.blank?
    accessible_portals = user_accessible_portals(user) if workspace.blank?

    oldest(accessible_portals) || Account.current.main_portal_from_cache
  end

  def resolve_for_task_fulfiller(recipient:, workspace:, requester: nil, source_portal: nil)
    recipient_accessible_portals = accessible_workspace_portals(recipient, workspace)
    recipient_accessible_portals = user_accessible_portals(recipient) if workspace.blank?

    return source_portal if workspace_portal?(source_portal, workspace) && accessible_portal?(source_portal, recipient_accessible_portals)

    requester_accessible_portals = []
    if valid_user?(requester)
      requester_accessible_portals = accessible_workspace_portals(requester, workspace)
      requester_accessible_portals = user_accessible_portals(requester) if workspace.blank?
    end
    common_portals = intersection(requester_accessible_portals, recipient_accessible_portals)

    oldest(common_portals) || oldest(recipient_accessible_portals) || oldest_workspace_portal(workspace)
  end

  def accessible_workspace_portals(user, workspace)
    return [] if user.blank? || workspace.blank?

    user_accessible_portal_ids = user.portals.ids
    workspace_portals(workspace).select { |portal| user_accessible_portal_ids.include?(portal.id) }
  end

  def user_accessible_portals(user)
    return [] if user.blank?

    user.portals.to_a.sort_by(&:created_at)
  end

  def workspace_portals(workspace)
    return [] if workspace.blank?

    Portal.where(id: workspace.portal_ids_with_global_mapping).sort_by(&:created_at)
  end

  def oldest_workspace_portal(workspace)
    oldest(workspace_portals(workspace))
  end

  def workspace_portal?(portal, workspace)
    portal.present? && workspace_portals(workspace).any? { |mapped_portal| mapped_portal.id == portal.id }
  end

  def accessible_portal?(portal, accessible_portals)
    portal.present? && accessible_portals.any? { |accessible_portal| accessible_portal.id == portal.id }
  end

  def intersection(set_a, set_b)
    ids = set_b.map(&:id).to_set
    set_a.select { |portal| ids.include?(portal.id) }.sort_by(&:created_at)
  end

  def oldest(portals)
    portals.min_by(&:created_at)
  end

  def valid_user?(user)
    user.present? && !user.deleted? && !user.forgotten?
  end
end
