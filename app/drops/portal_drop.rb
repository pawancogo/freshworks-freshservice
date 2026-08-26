class PortalDrop < BaseDrop
  
  include Rails.application.routes.url_helpers
  
  self.liquid_attributes += [:name, :language]

  def initialize(source)
    super source
  end

  def context=(current_context)
    @current_tab = current_context['current_tab']
    @current_page = current_context['current_page_token']
    @context = current_context
    
    super
  end

  # Portal branding related information
  def logo_url
    source.logo_url_from_cache
  end

  def sharing_ticket_title
    I18n.t('portal.tickets.share_ticket')
  end

  def search_allowed?
    # Have to remove condition for change while implementing search in change
    @current_tab && @current_tab != 'service_catalog' && !@current_tab.starts_with?("employee_onboarding")
  end

  def portal_name
    self[:name]
  end

  def linkback_url
    @linkback_url ||= source.preferences.fetch(:logo_link, support_home_path)
  end

  def contact_info
    @contact_info ||= source.preferences[:contact_info].presence
  end

  def both_portal
    # removed the conv-ui so if it used in conv-ui we should return false
    false
  end

  # Portal links
  def login_url
    @login_url ||= support_login_path(url_options)
  end
  
  def can_signup_feature
    allowed_in_portal? :signup_link
  end

  def can_submit_ticket_without_login
    allowed_in_portal? :anonymous_tickets
  end

  def home_url
    @home_url ||= support_home_path
  end
  
  def signup_url
    @signup_url ||= support_signup_path(url_options)
  end

  def logout_url
    @logout_url ||= logout_path(url_options)
  end
  
  def new_ticket_url
    @new_ticket_url ||= new_support_ticket_path(url_options)
  end

  def profile_url
    @profile_url ||= edit_support_profile_path(url_options)
  end

  def user
    @user ||= portal_user
  end

  def has_user_signed_in
    @has_user_signed_in ||= user ? true : false
  end

  def has_alternate_login
    feature?(:google_signin)
  end

  def solutions_home_url
    @solutions_home_url ||= send("#{namespace}_solutions_path")
  end

  def tickets_home_url
    @tickets_home_url ||= send("#{namespace}_tickets_path")
  end
  
  def changes_home_url
    @changes_home_url ||= send("#{namespace}_changes_path")
  end

  def onboarding_home_url
    @onboarding_home_url ||= support_employee_onboarding_index_path
  end

  def offboarding_home_url
    @offboarding_home_url ||= support_offboarding_index_path
  end

  def ticket_export_url
    @ticket_export_url ||= configure_export_support_tickets_path
  end

  def pending_approvals_url
    @pending_approvals_url ||= pending_support_approvals_path
  end

  def current_tab
    @current_tab ||= @current_tab
  end

  def current_page
    @current_page ||= @current_page
  end

  def tabs
    @tabs ||= load_tabs
    (@tabs.size > 1) ? @tabs : []
  end

  def has_forums
    @has_forums ||= feature?(:forums)
  end

  # Access to Solution articles
  def has_solutions
    @has_solutions ||= (allowed_in_portal?(:open_solutions) && (RequestStore.store[:visible_folders_count]&.nonzero? || !!folders_present?))
  end

  def solution_categories
    @solution_categories ||= begin
      scoper = ::Account.current.multiple_portals_itsm_enabled? ? @source.accessible_solution_categories : @source.solution_categories
      scoper.where(is_default: false).includes(:folders).exclude_archived_ws
    end
  end
  
  def folders
    @folders ||= (solution_categories.map do |c|
      c.folders.visible(portal_user, portal: portal_for_folder_visibility)
    end.reject(&:blank?) || []).flatten
  end

  def recent_articles
    @recent_articles ||= source.recent_articles
  end

  # !MODEL-ENHANCEMENT Need to make published articles for a 
  # folder to be tracked inside the folder itself... similar to fourms
  def articles_count
    @articles_count ||= folders.reduce(0) { |count, folder| count + folder.published_articles.count(:all) }
  end

  def url_options
    @url_options ||= { :host => source.host }    
  end

  def paid_account
    @paid_account ||= portal_account.paid?
  end
  
  def settings
    @settings ||= source.template.preferences
  end

  def portal_announcements(options = {})
    @portal_announcements ||= begin
      local_scope = announcement_scoper.select("#{Itil::Announcement.table_name}.id, title, planned_start_date")
      local_scope = local_scope.limit(options[:limit]) if options[:limit]
      local_scope.map{ |announcement|
        {
          :title => announcement.title,
          :time => announcement.planned_start_date,
          :url => send("#{namespace}_announcement_path", announcement)
        }
      }
    end
  end

  def itil_announcements
    @itil_announcements ||= announcement_scoper.includes([{user: :avatar}, :replied_by_user]).paginate(page: @page, 
      per_page: @per_page )
  end

  def show_announcements_url
    @show_announcements_url ||= send("#{namespace}_announcements_path")
  end

  def home_title
    I18n.t('header.tabs.home')
  end

  def service_catalog_items_url
    support_catalog_items_path
  end

  def support_solutions_url
    support_solutions_path
  end

  def portal_phone
    @source.preferences && @source.preferences[:contact_info]
  end

  def portal_popular_articles
    Sharding.run_on_replica do
      @portal_popular_articles ||= @source.popular_articles(user).map {|article|
        {
          :title => article.title,
          :url => article.external? ? article.url : support_solutions_article_path(article),
          :target => article.external? ? "_blank" : ""
        }
      }
    end
  end

  def popular_services
    @portal_popular_services ||= ::Catalog::Item.popular_services.from_portal_workspaces.map { |item| { name: item.name, display_id: item.display_id } }
  end

  def portal_service_item_url id
    support_catalog_item_path(:id => id)
  end

  def portal_user_approvals
    @portal_approvals ||= portal_account.approvals.all_approvals(portal_user.id).requested_approvals.includes([:user, :approvable, :member])
  end

  def portal_user_recent_tickets
    @portal_user_recent_tickets ||= portal_user.portal_recent_tickets(4)
  end

  def support_service_catalog_feature?
    portal_account.features_included? :service_catalog
  end

  def portal_user_recent_approvals
    return nil if portal_user.nil?
    latest_approvals.list
  end

  def pending_approvals_count
    return nil if portal_user.nil?
    latest_approvals.count
  end

  def includes_feature?(feature_name)
    portal_features.include?(feature_name)
  end

  def project_management_access?
    portal_user.requester_with_pm_access?
  end

  def switch_to_agent_portal?
    !!(portal_user&.occasional_agent?)
  end

  def esm_enhancements_enabled?
    true
  end
  
  private

  def portal_features
    @portal_features ||= Support::PortalFeatures.list
  end

  def latest_approvals
    @latest_approvals ||= Support::LatestApprovals.new
  end

    def load_tabs
      tabs = [  
        [ support_home_path,        :home,        true,            'icon-house' ],
        [ support_solutions_path,   :solutions,   has_solutions,   'icon-book' ],
        [ support_tickets_path,     :tickets,     portal_user,     'icon-ticket' ],
        [ support_catalog_items_path, :service_catalog, portal_user && support_service_catalog_feature?, 'icon-cart'],
        [ support_employee_onboarding_index_path, :employee_onboarding, portal_user && portal_user.onboarding_user? , 'icon-ticket' ],
        [ support_changes_path, :changes, has_changes? , 'icon-ticket' ]
      ]

      @load_tabs ||= tabs.map { |s|
        HashDrop.new( :name => s[1].to_s, :url => s[0], 
          :label => (s[4] || I18n.t("header.tabs.#{s[1].to_s}")), :tab_type => s[1].to_s, :tab_class => s[3].to_s ) if s[2]
      }.reject(&:blank?)
    end

    def announcement_scoper
      key, args, except = :visible_to, user, :select
      portal_account.itil_announcements.esm_applicable.from_portal_workspaces.active_announcements.send(key, *args).except(except)
    end

    def folders_present?
      solution_categories.detect { |cat| cat.folders.visible(portal_user).exists? }
    end

    def has_changes?
      portal_user && portal_account.portal_config?(:request_for_change) && portal_user.user_allowed_req_groups?
    end

  def portal_for_folder_visibility
    return @_portal_for_folder_visibility if defined?(@_portal_for_folder_visibility)
    @_portal_for_folder_visibility = (::Account.current.multiple_portals_itsm_enabled? ? @source : nil)
  end
end
