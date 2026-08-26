# frozen_string_literal: true
class Freddy::Acl::SolutionArticle
  SUGGESTION_COUNT = 10

  def initialize(params:)
    @params = params
    @account = Account.current
  end

  def call
    Solution::ArticleBlueprint.render_as_hash(articles, view: :freddy_acl, root: 'solution_articles')
  end

  private

  def user
    @account.users.find_by(id: @params[:user_id]).make_current
  end

  # in V1 Freddy ACL call, ids will be present in params, in V2 ACL call, solution_article_ids will be present in params and ids be empty
  def articles
    article_query = @account.solution_articles.order(order).visible.visible_to(user)
    ids = @params[:ids].presence || @params[:solution_article_ids].presence
    article_query = article_query.where(id: ids) if ids.present?
    if Account.current.mee_channel_sa_intent_disabled? && @params[:scope].to_s.casecmp('GROUP').zero?
      article_query = article_query.joins(:folder).where('solution_folders.visibility <= 2') # exclude private
    end
    article_query.limit(SUGGESTION_COUNT)
  end

  def order
    Arel.sql(ActiveRecord::Base.send(:sanitize_sql_array, ['field(solution_articles.id,?)', @params[:ids].presence || @params[:solution_article_ids].presence]))
  end
end
