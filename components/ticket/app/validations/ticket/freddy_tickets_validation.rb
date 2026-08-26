# frozen_string_literal: true
module Ticket
  class FreddyTicketsValidation < ApiValidation
    attr_accessor :articles, :groups, :regenerate, :target_lang, :filtered_articles
    validate :article_or_group_id_required, if: -> { action?(:generate_article_summary) }
    validates :filtered_articles, data_type: { rules: Hash }, allow_nil: true, if: -> { action?(:generate_article_summary) }
    validates :target_lang, required: true, data_type: { rules: String }, if: -> { action?(:generate_article_summary) }
    validates :regenerate, data_type: { rules: 'Boolean' }, if: -> { action?(:generate_ticket_summary) || action?(:resolved_similar_tickets_summary) || action?(:generate_resolution_notes) }

    private

    def action?(context_name)
      validation_context.eql?(context_name)
    end

    def article_or_group_id_required
      errors.add(:articles, 'articles_is_missing') and return if articles.nil?
      errors.add(:groups, 'groups_is_missing') and return if groups.nil?
      errors.add(:empty, 'articles_and_groups_empty') if groups.blank? && articles.blank?
    end
  end
end
