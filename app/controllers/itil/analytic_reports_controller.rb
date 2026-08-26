class Itil::AnalyticReportsController < ApplicationController

  include Itil::AnalyticReports::AccountHelper
  include FreshmarketerConcern
  include GettingStarted::AccountOnboardingConcern
  include ApplicationHelper # TODO [CLEANUP_CLASSIC_UI]: added only for classic_ui_enabled? - check and remove during cleanup

  before_action { |c| c.requires_feature :freshvisuals unless current_account.access_analytics? }
  before_action :redirect_stale_insights_path, only: [:analytics]
  before_action :set_selected_tab
  before_action :set_page_heading
  after_action :push_custom_event, only: [:analytics], if: -> { validate_custom_event }
  after_action :save_onboarding_progress, only: [:analytics], if: -> { can_save_progress? }


  def index
    redirect_to action: 'analytics'
    freshvisuals_url
  end

  def analytics
    freshvisuals_url
  end

  # TODO: LegacyReport: Cleanup
  def get_migration_progress
    render(json: {migration_complete: true}, status: :ok)
  end
  # TODO: LegacyReport: Cleanup
  
  protected
  
  def set_selected_tab
    @selected_tab = ai_insights_unified_analytics? ? :ai_insights_analytics : :new_analytics
  end

  # Page header must match the nav bar label. The nav bar entry that maps to
  # this page is rendered from `@selected_tab` (see ApplicationHelper#navigation_tabs),
  # so deriving the heading translation key from the same tab keeps the two in sync.
  # Examples:
  #   :ai_insights_analytics -> "AI insights & Analytics"
  #   :new_analytics         -> "Analytics"
  def set_page_heading
    @page_heading_key = "header.tabs.#{@selected_tab}"
  end

  private

  def ai_insights_unified_analytics?
    current_account.er_unified_analytics? && current_account.can_show_insights?
  end

  # When freddy_insights is removed or the account is downgraded, the user may
  # still land on /analytics/freddy-insights through a stale URL (bookmark,
  # history, or the iframe's fsRouteChange history.replaceState). Passing
  # route=freddy-insights through to Freshvisuals in that case produces a
  # broken page because the user no longer has access to that route.
  def redirect_stale_insights_path
    return unless insights_subpath_requested? && !current_account.can_show_insights?
    redirect_to analytics_path
  end

  def insights_subpath_requested?
    request.path.to_s.include?('/freddy-insights')
  end

  def freshvisuals_url
    theme_params = "&mode=#{classic_ui_enabled? ? 'classic' : 'dew'}&theme=#{current_user.theme_preference}"
    auth_params = "auth=#{user_authorization_token(current_user)}&appName=#{WorkspaceStrategies::Helpers::Analytics.fetch('client_name')}"
    @freshvisuals_url = "#{FRESHVISUALS_CONFIG['base_url']}"
    @freshvisuals_url << "?#{auth_params}"
    @freshvisuals_url << "#{theme_params}" if theme_params.present?
    extension = request.path.split('analytics/')[1]
    @freshvisuals_url << "&route=#{CGI.escape(extension)}" if extension.present?
  end
end
