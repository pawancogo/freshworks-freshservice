# frozen_string_literal: true

class Portal::Version::Publish
  def initialize(portal:, params: {})
    @portal = portal
    @account = Account.current
    @params = params
  end

  def call
    return false unless draft
    draft.assign_attributes(@params)
    draft.publish!
    handle_try_it_out
    true
  end

  private

  def draft
    @_draft ||= @portal.versions.new.draft
  end

  def handle_try_it_out
    return unless @portal.try_it_out?
    migrate_child_portals
    set_account_flags
    set_portal_flags(@portal)
  end

  def migrate_child_portals
    return if @account.support_v2?
    @account.portals.where("portals.id != #{@portal.id}").each do |portal|
      publish_draft(portal)
      set_portal_flags(portal)
      rescue Exception => e
        Rails.logger.error("Error while migrating child portal: #{portal.id}, account_id: #{Account.current.id}, error message: #{e.message}")
    end
  end

  def set_account_flags
    @account.enable_support_v2
    @account.enable_portal_designer!
  end

  def set_portal_flags(portal)
    portal.enable_portal_designer!
    portal.clear_all_try_it_out!
  end

  def publish_draft(portal)
    draft = portal.versions.new.draft
    draft ? draft.publish! : Portal::Version.reset_all_to_default(portal)
  end
end
