# frozen_string_literal: true

module Solution
  class ArticleTemplate < ApplicationRecord
    self.table_name = :solution_article_templates
    self.primary_key = :id

    belongs_to_account
    belongs_to :created_by, class_name: 'User', optional: true
    belongs_to :modified_by, class_name: 'User', optional: true
    has_many :active_articles, -> { where(deleted: false) }, class_name: 'Solution::Article', foreign_key: :template_id

    SEARCHABLE_COLUMNS = %w(title description content_un_html).freeze
    scope :active, -> { where(deleted: false) }
    scope :search, ->(term) {
      return active if term.blank?
      pattern = "%#{ActiveRecord::Base.sanitize_sql_like(term.to_s)}%"
      conditions = SEARCHABLE_COLUMNS.map { |column| arel_table[column].matches(pattern) }
      active.where(conditions.reduce(:or))
    }
    scope :with_usage_count, -> {
      left_joins(:active_articles)
        .select("#{table_name}.*", 'COUNT(solution_articles.id) AS usage_count')
        .group("#{table_name}.id")
    }

    xss_sanitize only: [:content], article_sanitizer: [:content]

    before_save :update_content
    before_validation :set_created_by
    before_update :set_modified_by

    def as_blueprint(options = {view: :show, root: :article_template})
      Solution::ArticleTemplateBlueprint.render_as_json(self, options)
    end

    def soft_delete
      update!(deleted: true, deleted_at: Time.current)
    end

    private

    def set_created_by
      self.created_by_id ||= User.current.id
    end

    def set_modified_by
      self.modified_by_id = User.current.id
    end

    def update_content
      return unless will_save_change_to_content?
      self.content_un_html = Helpdesk::HtmlSanitizer.plain(content)
    end
  end
end
