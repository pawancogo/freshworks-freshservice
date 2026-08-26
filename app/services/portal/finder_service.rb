# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Portal::FinderService < ApplicationService
  def get_portal(portal_id)
    portal_id ? current_account.portals.find(portal_id) : current_account.main_portal_from_cache
  end
end
