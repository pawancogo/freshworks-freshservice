# frozen_string_literal: true

class UserPortalSyncWorker < BaseWorker
  sidekiq_options queue: :user_portals_sync, retry: 6, backtrace: 10

  def perform(args)
    user = User.find(args[:user_id])

    portals_to_map, portals_to_unmap, accessible_portal_ids = compute_portals_to_map_unmap(user)
    ::Rails.logger.info "UserPortalSyncWorker update: user_id: #{user.id} portals_to_map #{portals_to_map} portals_to_unmap #{portals_to_unmap} accessible_portal_ids #{accessible_portal_ids}"
    user.sync_portal_mappings_with_freshid(portals_to_map, portals_to_unmap)

    persist_portal_mapping!(user, accessible_portal_ids, portals_to_map)
  rescue StandardError => e
    ::Rails.logger.error "UserPortalSyncWorker error: #{e.inspect} #{e.backtrace.join("\n")}"
    raise e
  end

  private

  def compute_portals_to_map_unmap(user)
    portals_to_map = []
    portals_to_unmap = []
    accessible_portal_ids = []
    existing_portal_ids = user.user_portal_mapping&.portal_ids || []
    ::Portal.all.each do |portal|
      login_config = portal.login_config
      next unless login_config.login_type_specific?

      is_accessible = ::Users::PortalMapper.portal_accessible_for?(user: user, portal: portal, login_config: login_config)
      portal_info = user.portal_sync_info(portal)
      if is_accessible
        portals_to_map << portal_info
        accessible_portal_ids << portal.id
      else
        portals_to_unmap << portal_info if existing_portal_ids.include?(portal_info[:portal_id])
      end
    end
    [portals_to_map, portals_to_unmap, accessible_portal_ids]
  end

  def persist_portal_mapping!(user, accessible_portal_ids, portals_to_map)
    user_portal_mapping = user.user_portal_mapping

    return cleanup_portal_mapping(user_portal_mapping) if accessible_portal_ids.empty?

    portal_versions = compute_fs_portal_versions(
      user_portal_mapping&.portal_versions || {},
      accessible_portal_ids,
      portals_to_map
    )
    if user_portal_mapping.blank?
      UserPortalMapping.create!(
        account_id: ::Account.current.id,
        user_id: user.id,
        portal_ids: accessible_portal_ids,
        portal_versions: portal_versions
      )
    else
      user_portal_mapping.update!(portal_ids: accessible_portal_ids, portal_versions: portal_versions)
    end
  end

  def compute_fs_portal_versions(existing_versions, accessible_portal_ids, portals_to_map)
    portal_versions = {}
    portals_to_map.each do |portal_info|
      portal_versions[portal_info[:portal_id].to_s] = portal_info[:version]
    end
    accessible_portal_ids.each do |portal_id|
      portal_versions[portal_id.to_s] ||= existing_versions[portal_id.to_s]
    end
    portal_versions
  end

  def cleanup_portal_mapping(portal_mapping)
    portal_mapping&.destroy!
  end
end
