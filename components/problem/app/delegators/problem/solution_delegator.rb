# frozen_string_literal: true
module Problem
  class SolutionDelegator < BaseDelegator
    attr_accessor :article, :problem_article, :article_id

    validate :article_presence, if: -> {
      @type.in?([Problem::SolutionConstants::LINK, Problem::SolutionConstants::UNLINK])
    }

    validate :article_type, if: -> { errors[:article_id].blank? &&
      @type.eql?(Problem::SolutionConstants::LINK)
    }

    validate :problem_article_presence, if: -> { errors[:article_id].blank? &&
      @type.eql?(Problem::SolutionConstants::UNLINK)
    }

    def initialize(record, options)
      @problem = record
      @article_id = options[:article_id]
      @type = options[:type]
      super(record)
    end

    private

    def article_presence
      where_cond = {}.tap do |hsh|
        hsh[:id] = @article_id
        hsh[:workspace_id] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, @problem.workspace_id] if Workspace.multi_workspace_mode? && @type.eql?(Problem::SolutionConstants::LINK)
      end
      @article = User.current.visible_articles.where(where_cond).first
      errors.add(:article_id, :item_not_found) if @article.blank?
    end

    def article_type
      return unless @problem.resolution_exists?(@article.art_type)
      errors.add(:article_id, :duplicate_value)
    end

    def problem_article_presence
      @problem_article = @problem.problem_articles.find_by(article_id: @article_id)
      errors.add(:article_id, :item_not_found) if @problem_article.blank?
    end
  end
end
