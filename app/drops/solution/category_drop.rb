class Solution::CategoryDrop < BaseDrop
  
  include Rails.application.routes.url_helpers
  
  self.liquid_attributes += [:name, :description]
  
  def initialize(source)
    super source
  end

  def name #overwritted to make it html_safe
    source.translated_name.html_safe
  end
  
  def id
    source.id
  end
  
  def url
    support_solution_path(@source)
  end

  def folders_count
    @folders_count ||= folders.length
    RequestStore.store[:visible_folders_count] = (RequestStore.store[:visible_folders_count] || 0) + @folders_count
    @folders_count
  end

  def folders
    @folders ||= begin
      current_portal = ::Portal.current_or_main if ::Account.current.multiple_portals_itsm_enabled?
      @source.folders.from_portal_workspaces.visible(portal_user, portal: current_portal)
    end
  end
 
end