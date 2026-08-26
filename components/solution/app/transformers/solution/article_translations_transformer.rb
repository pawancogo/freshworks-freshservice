# frozen_string_literal: true
class Solution::ArticleTranslationsTransformer < Blueprinter::Transformer
  def transform(result, article, options = {})
    result.merge!(translations: translations_for(article)) if Account.current.kbase_multilingual_enabled? && Account.current.supported_languages.any?
  end

  private

  def order_child_articles(current_article)
    (current_article.parent? ? current_article : current_article.parent).children.sort_by { |article| [-article.status, Language.by_code(article.language).name] }
  end

  def translations_for(article)
    order_child_articles(article).map do |child|
      {child.language => Solution::ArticleBlueprint.render_as_json(child, view: :translations)}
    end
  end
end
