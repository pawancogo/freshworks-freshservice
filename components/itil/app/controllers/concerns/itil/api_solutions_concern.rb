# frozen_string_literal: true
module Itil
  module ApiSolutionsConcern
    extend ActiveSupport::Concern

    included do
      include ::Search::V2::AbstractController
      include Itil::Permissions
    end

    ESV2_AGENT_MODELS = {
      'article' => { model: 'Solution::Article',  associations: [ folder: [:category] ] }
    }

    def search_solution
      params[:search_key].present? ? search_key_related_search : model_related_search
      render_view(blueprint, @search_results, 200, view: :private_search_index)
    end

    private

    def merge_article_type_fq(es_params, article_type)
      article_type_query = ::Search::Utils.build_freshquery({ 'art_type': article_type })
      es_params[:freshquery] = es_params[:freshquery].present? ? "#{es_params[:freshquery]} AND #{article_type_query}" : "#{article_type_query}"
    end

    def search_key_related_search
      search_and_assign
    end

    def model_related_search
      search_by_subject
      search_by_description if @search_results.blank?
    end

    def search_by_subject
      @es_search_term = @parent.subject
      search_and_assign
    end

    def search_by_description
      if @parent.description.blank?
        where_cond = {}.tap do |hsh|
          hsh[:art_type] = params[:article_type] if params[:article_type].present?
          hsh[:language] = Solution::Language.current_language(params[:language]) if params[:language].present?
          hsh[:workspace_id] = params[:workspace_id] if Workspace.multi_workspace_mode? && params[:workspace_id].present?
        end
        @search_results = current_user.visible_articles.where(where_cond).includes(folder: [:category])
      else
        @es_search_term = @parent.description
        search_and_assign
      end
    end

    def search_and_assign
      search(ESV2_AGENT_MODELS) do |results|
        @search_results = results
      end
    end
  end
end
