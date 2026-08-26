class Support::AnnouncementsController < SupportController
  before_action { |c| c.requires_feature :forums }
  before_action :sanitize_params, only:[:index]

  def index 
    set_portal_page :announcements_home
  end

  def show
    return redirect_to itil_announcement_path(params[:id]) if agent_qualify_for_day_pass?

    @announcement = scoper.find_by(id: params[:id])
    # redirect to login page if announcement and current user is not available - through email
    return require_user unless current_user || @announcement
    return redirect_to(support_announcements_path, :notice => t('flash.general.access_denied')) unless @announcement
    @comments = @announcement.posts.includes({:user => :avatar}).except(:order).order("created_at desc")
    set_portal_page :announcement_view
  end

  private

    def scoper
      current_account.itil_announcements.esm_applicable.from_portal_workspaces.active_announcements.visible_to(current_user)
    end

    def sanitize_params
      params[:page] = params[:page].to_i
      params[:page] = 1 if params[:page] <= 0
    end
end
