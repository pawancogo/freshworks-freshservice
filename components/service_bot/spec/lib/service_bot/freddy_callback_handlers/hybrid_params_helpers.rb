# frozen_string_literal: true
module HybridParamsHelpers
  def intent_meta_hybrid(articles: [], items: [])
    output = []
    articles.each_with_object([]) do |article|
      output << {
        "id_at_source": article.id,
        "document_type": "solution_articles"
      }
    end
    items.each_with_object([]) do |item|
      output << {
        "id_at_source": item.id,
        "document_type": "service_items"
      }
    end
    output
  end
end
