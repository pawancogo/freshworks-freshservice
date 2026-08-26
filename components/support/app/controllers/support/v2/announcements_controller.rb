# frozen_string_literal: true

class Support::V2::AnnouncementsController < Support::V2::BaseController
  skip_before_action :require_login
  before_action :restrict_portal
  before_action { check_feature(:forums) }
  before_action :check_agent, only: [:show]

  # GET /support/v2/announcements
  def index
    render_response(payload: {
      announcements: announcements.as_blueprint,
      meta: page_meta(announcements),
    })

  end

  # GET /support/v2/announcements/:id.json
  def show
    if announcement
      render_response(payload: announcement.as_blueprint)
    else
      current_user ? forbidden : require_login
    end
  end

  private

  def scoper
    current_account.itil_announcements.esm_applicable.from_portal_workspaces.active_announcements.visible_to(current_user)
  end

  def announcements
    @announcements ||= scoper.includes(user: :avatar).paginate(page_params)
  end

  def announcement
    @_announcement ||= scoper.includes(user: :avatar).find_by(id: params[:id])
  end

  def restrict_portal
    render_response(status: :found, redirect_url: support_login_path) if Support::PortalFeatures.portal_restricted_for_non_logged_in?
  end

  def agent_redirect_url
    itil_announcement_path(params[:id])
  end
end
