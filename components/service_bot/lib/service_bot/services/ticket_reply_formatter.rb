# frozen_string_literal: true

module ServiceBot
  module Services
    class TicketReplyFormatter
      def initialize
        @parts = []
      end

      def add_heading(text)
        @parts << "<p><strong>#{text}</strong></p>"
        self
      end

      def add_paragraph(text)
        @parts << "<p>#{text}</p>"
        self
      end

      def add_formatted_content(content)
        @parts << "<p>#{format_for_html(content)}</p>"
        self
      end

      def add_articles(articles, options = {})
        articles.each do |article|
          @parts << build_article_html(article, options)
        end
        self
      end

      def add_service_items(items, trace_id:)
        items.each do |item|
          @parts << build_item_html(item, trace_id)
        end
        self
      end

      def add_citations(suggested_articles, external_articles = [])
        @parts << "<p><strong>#{I18n.t('answer_bot.templates.view_sources')}</strong></p>"

        if suggested_articles.present?
          suggested_articles.each do |article|
            @parts << citation_link(article.direct_url, article.title)
          end
        end

        if external_articles.present?
          external_articles.each do |article|
            @parts << citation_link(article[:document_uri], article[:title_text])
          end
        end

        self
      end

      def add_field_map(label_value_map)
        label_value_map.each do |field|
          @parts << "<p><strong>#{field[:label]}:</strong><br>#{field[:value]}</p>"
        end
        self
      end

      def to_html
        @parts.compact.join("")
      end

      private

      def format_for_html(content)
        content.gsub(/\r?\n/, "<br>")
      end

      def build_article_html(article, options = {})
        html = "<p>📖 <a href=\"#{article.direct_url}\">#{article.title}</a>"

        if article.description.present?
          description = article.desc_un_html.truncate(250)
          html += "<br>#{description}"

          if should_add_full_article_link?(article)
            article_url = build_article_url(article, options)
            html += "<br><a href=\"#{article_url}\">#{I18n.t('answer_bot.templates.read_full_article')}</a>"
          end
        end

        html + "</p>"
      end

      def build_item_html(item, trace_id)
        url = item.respond_to?(:catalog_item_url) ? item.catalog_item_url : item[:url]
        name = item.respond_to?(:name) ? item.name : item[:name]
        short_description = item.respond_to?(:short_description) ? item.short_description : item[:short_description]
        cost = item.respond_to?(:cost) ? item.cost : item[:cost]
        currency_symbol = item[:currency_symbol]

        html = "<p>📦 "
        html += format_item_name_with_url(url, name, trace_id)
        html += "<br>#{short_description}" if short_description.present?
        html += format_item_cost(cost, currency_symbol)
        html + "</p>"
      end

      def format_item_name_with_url(url, name, trace_id)
        if url.present?
          "<a href=\"#{url}?trace_id=#{trace_id}\">#{name}</a>"
        else
          name
        end
      end

      def format_item_cost(cost, currency_symbol)
        if cost.present? && currency_symbol.present?
          "<br>💰 #{currency_symbol}#{cost}"
        elsif cost.present?
          "<br>💰 #{cost}"
        else
          ""
        end
      end

      def citation_link(url, title)
        "<p>📖 <a href=\"#{url}\">#{title}</a></p>"
      end

      def should_add_full_article_link?(article)
        article.external? || article.desc_un_html.length > 250
      end

      def build_article_url(article, options)
        return article.direct_url if article.external?

        trace_id = options[:trace_id]
        conversation_id = options[:conversation_id]

        if trace_id.present? && conversation_id.present?
          "#{article.direct_url}?trace_id=#{trace_id}&conversation_id=#{conversation_id}"
        else
          article.direct_url
        end
      end
    end
  end
end
