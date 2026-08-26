# frozen_string_literal: true

module Articles
  class OrderBy
    def initialize(articles:, params:)
      @articles = articles.where(language: params[:language])
      @params = params
    end

    def call
      case @params[:sort_by]
      when 'status', 'thumbs_up', 'thumbs_down', 'hits', 'inserted_into_tickets', 'updated_at'
        @articles.reorder("#{@params[:sort_by]} #{@params[:dir]}")
      when 'folder'
        article_order_with_folder
      when 'author'
        article_order_with_author
      else
        @articles
      end
    end

    def article_order_with_folder
      @articles.joins(:folder).reorder("solution_folders.name #{@params[:dir]}")
    end

    def  article_order_with_author
      @articles.left_joins(:user).reorder("users.name #{@params[:dir]}", "users.#{User.last_name} #{@params[:dir]}")
    end
  end
end
