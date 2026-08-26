# frozen_string_literal: true
module Solution
  class Article
    class PushToCentral
      def initialize(article:, model_properties: , payload_type:)
        @article = article
        @model_properties = model_properties
        @payload_type = payload_type
      end

      def call
        @article.safe_send(:push_to_central_v2, article_event_params)
      end

      private

      def article_event_params
        @article.collect_properties_v2.merge( { payload_type: @payload_type, central_properties: @model_properties})
      end
    end
  end
end
