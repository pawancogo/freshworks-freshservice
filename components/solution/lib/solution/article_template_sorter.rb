# frozen_string_literal: true
module Solution
  class ArticleTemplateSorter
    def initialize(params:)
      @sort_by = params[:sort_by]&.to_sym
      @direction = params[:dir].presence || :desc
      @search_term = params[:term]
    end

    def call
      case @sort_by
      when :title, :updated_at
        article_templates.reorder("#{@sort_by} #{@direction}")
      when :usage_count
        by_usage_count
      when :created_by
        by_created_by
      else
        article_templates.order(created_at: :desc, id: :desc)
      end
    end

    private

    def by_usage_count
      article_templates.left_joins(:active_articles)
        .group('solution_article_templates.id')
        .reorder("COUNT(solution_articles.id) #{@direction}")
    end

    def by_created_by
      article_templates.left_joins(:created_by)
        .reorder("users.name #{@direction}", "users.#{User.last_name} #{@direction}")
    end

    def article_templates
      @article_templates ||= Account.current.solution_article_templates.active.search(@search_term)
    end
  end
end
