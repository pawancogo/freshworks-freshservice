# frozen_string_literal: true

module ApiSearch
  module SearchSolutionsHelper
    def solutions_response_pattern(articles, ticket)
      requester = ticket.requester
      portal_host = ticket.portal_host
      articles.map do |article|
        {
          id: article.id,
          title: article.title,
          description: article.description,
          description_text: article.desc_un_html,
          is_published: article.published?,
          category_name: article.folder.category.translated_name_for(language: article.language),
          is_folder_visible: !!article.folder.visible?(requester),
          is_external: article.external?,
          url: article.external? ? article.url : support_solutions_article_url(article, host: portal_host),
          article_type: article.art_type
        }.merge!(workspace_param(article))
      end
    end

    def workspace_param(article)
      { workspace_id: article.workspace_id }
    end

    def stub_search_service_request(article_id_list)
      stub_request(:post, stub_path).
        to_return(status: 200, body: stub_response_body(article_id_list).to_json, headers: {})
    end

    def stub_response_body(article_id_list)
      {
        total: article_id_list.length,
        results: article_id_list.map { |id| {id: id, document: 'article'} }
      }
    end

    def stub_path
      SearchService::Constants::QUERY_PATH % { account_id: @account.id }
    end
  end
end
