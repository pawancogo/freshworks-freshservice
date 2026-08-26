# frozen_string_literal: true

# Kairos webhook handler for solution article review reminders (legacy single job and staged reminders).
class ArticleReminder
  def initialize(params:)
    @params = params
    @account_id = @params[:account_id]
    @article_id = @params[:article_id].presence || @params[:id]
  end

  def call
    newrelic_begin_rescue do
      Sharding.select_shard_of(@account_id) do
        return if account.subscription_from_cache.suspended?
        return unless article.user
        process_reminder
      end
    end
  end

  private

  def article
    @_article ||= account.solution_articles.find(@article_id)
  end

  # +Account.fetch_by_id+ is memcache-backed and nil-safe; +Account.find+ would raise on bad ids.
  def account
    @_account ||= Account.fetch_by_id(@account_id)&.make_current
  end

  def process_reminder
    stage = @params[:reminder_stage]
    if stage.blank? || stage == 'on_date'
      article.remind!
    else
      article.send_reminder_email
      article.schedule_next_reminder(stage)
    end
  end
end
