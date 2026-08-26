class HelpdeskRestrictionToggleFeature < Features::Feature

  after_destroy :remove_permissible_domains

  private
  
  def remove_permissible_domains
    account.helpdesk_permissible_domains.destroy_all
    account.clear_helpdesk_permissible_domains_from_cache
  end

end 