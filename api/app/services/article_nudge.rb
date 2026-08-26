# frozen_string_literal: true
class ArticleNudge
  def initialize
    @account = Account.current
    @user = User.current
  end

  def nudge_sa_generator?
    manually_generated_articles.exists? && no_generated_articles?
  end

  def manually_generated_articles
    @_manual_articles ||= articles.manually_generated_by(@user)
  end

  private

  def no_generated_articles?
    !articles.ai_generated_by(@user).exists?
  end

  def articles
    @_articles ||= @account.solution_articles
  end
end
