# frozen_string_literal: true
class UserNudges
  class Generator
    def initialize
      @account = Account.current
      @user = User.current
    end

    def call
      nudges
    end

    private

    def nudges
      {
        sa_generator: {
          show_nudge: article_nudge.nudge_sa_generator?,
          manual_articles: article_nudge.manually_generated_articles.count
        },
        reply_suggester: {
          show_nudge: ticket_nudge.nudge_reply_suggester?
        },
        ticket_summary: {
          show_nudge: ticket_nudge.nudge_ticket_summary?
        },
        resolution_note: {
          show_nudge: ticket_nudge.nudge_resolution_note?
        },
        mandate_resolution_note: {
          show_nudge: ticket_nudge.nudge_mandate_resolution_note?
        }
      }
    end

    def article_nudge
      @article_nudge ||= ArticleNudge.new
    end

    def ticket_nudge
      @ticket_nudge ||= TicketNudge.new
    end
  end
end
