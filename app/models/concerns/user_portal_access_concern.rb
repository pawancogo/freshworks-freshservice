# frozen_string_literal: true

module UserPortalAccessConcern
  extend ActiveSupport::Concern
  include Users::PortalAccessHandler

  PORTAL_ACCESS_SYNC_DELAY = 1.minute.to_i

  def compute_accessible_portal
    # sort portal by all_users condition if required
    ::Portal.find_each do |portal|
      return portal if accessible_portal?(portal)
    end
    nil
  end

  def accessible_portal?(portal)
    ::Users::PortalMapper.portal_accessible_for?(user: self, portal: portal, login_config:  portal.login_config)
  end

  def generate_portal_mapping!(current_portal = nil)
    if current_portal.present? && accessible_portal?(current_portal) && current_portal.login_config.login_type_specific?
      add_portal_to_user_mapping(user: self, user_portal_mapping: nil, portal_id: current_portal.id)
      sync_portal_mappings_with_freshid([portal_sync_info(current_portal)])
    end
    SidekiqWorker.enqueue_in(PORTAL_ACCESS_SYNC_DELAY, UserPortalSyncWorker, { user_id: id })
  end

  def cached_accessible_portal_ids
    @accessible_portal_ids ||= portals.ids
  end

  def portal_sync_info(portal)
    { id: freshid_portal_id(portal), portal_id: portal.id, version: updated_at.to_i }
  end

  def sync_portal_mappings_with_freshid(portals_to_map = [], portals_to_unmap = [])
    return if portals_to_map.blank? && portals_to_unmap.blank?

    fid_map_portal_info = portals_to_map.map { |info| info.slice(:id, :version) }
    fid_unmap_portal_info = portals_to_unmap.map { |info| info.slice(:id, :version) }
    response = ::Freshid::V2::Models::UserPortalMapping.map_and_unmap_portals(
      ::Account.current.freshid_account_id,
      freshid_uuid,
      fid_map_portal_info,
      fid_unmap_portal_info
    )
    ::Rails.logger.info "Freshid portal sync response: #{response.inspect}"
  end

  def sync_portal_mappings_with_search_service
    push_to_central_v2
  end

  def freshid_portal_id(portal)
    portal.preferences['freshid_portal']['portal_id'].to_s
  end
end
