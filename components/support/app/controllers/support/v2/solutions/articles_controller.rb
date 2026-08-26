# frozen_string_literal: true

class Support::V2::Solutions::ArticlesController < Support::V2::BaseController

  before_action :handle_freddy_trace_id, only: [:show]
  before_action :check_permission, only: :show
  DEFAULT_PER_PAGE = 5
  def show
    render_response(payload: article.as_blueprint(view: :support_show))
  end

  def popular
    render_response(payload: popular_articles.as_blueprint(view: :popular))
  end

  private

  # Filters that renders or redirects
  def require_login
    check_portal_scope(:open_solutions)
  end

  def check_permission
    permission_denied_response unless article_visible? && accessible_in_portal?(category_id: article.folder.category_id)
  end
  # Filters that renders or redirects

  def article_visible?
    article.folder.visible?(current_user, portal: current_portal) && (article.published? || (current_user&.agent? && privilege?(:view_solutions)))
  end

  def permission_denied_response
    current_user ? forbidden : require_user
  end

  def article
    @article ||= current_account.solution_articles.from_non_archived_workspaces.includes(:folder).from_portal_workspaces.find(params[:id])
  end

  def popular_articles
    params[:per_page] = DEFAULT_PER_PAGE unless params[:per_page]
    current_portal.popular_articles(current_user).paginate(page_params)
  end

  def handle_freddy_trace_id
    return unless params[:trace_id]
    ServiceBot::Freddy::Feedback.new(trace_id: params[:trace_id], property: "solutions_read_more_clicked:#{params[:id]}", params: params).call
  end
end
