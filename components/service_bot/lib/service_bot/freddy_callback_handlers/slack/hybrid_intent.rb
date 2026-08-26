# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Slack::HybridIntent
  include ServiceBot::Message::Scope
  HANDLER = {
    private: ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PrivateHandler,
    public: ServiceBot::FreddyCallbackHandlers::Slack::Hybrid::PublicHandler
  }

  def initialize(params:)
    @params = params
  end

  def call
    post_suggestions_in_channel
  end

  private

  def post_suggestions_in_channel
    case
    when result_articles.present? && result_items.present?
      post_acl_advise_feedback_to_freddy
      post_hybrid_suggestions_in_channel
    when result_articles.present? && result_items.blank?
      post_article_intent_response_to_channel
    when result_articles.blank? && result_items.present?
      post_service_items_intent_response_to_channel
    else
      post_acl_advise_feedback_to_freddy
      post_cant_find_anything
    end
  end

  def post_acl_advise_feedback_to_freddy
    ServiceBot::Freddy::Feedback::HybridResponseAcl.new(params: @params, results_post_acl: hybrid_results).call
  end

  def post_article_intent_response_to_channel
    ServiceBot::FreddyCallbackHandlers::Slack::SolutionArticlesIntent.new(params: article_params).call
  end

  def post_service_items_intent_response_to_channel
    ServiceBot::FreddyCallbackHandlers::Slack::ServiceItemsIntent.new(params: service_item_params).call
  end

  # post hybrid suggestions in channel
  def post_hybrid_suggestions_in_channel
    HANDLER[type].new(params: @params, articles: result_articles, items: result_items, hybrid_results: hybrid_results).call
  end

  def type
    (dm_scope? || private_item_present? || private_article_present?) ? :private : :public
  end

  def private_item_present?
    agent_group_visibility? || requester_group_visibility?
  end

  def agent_group_visibility?
    result_items.map(&:agent_group_visibility).include?(WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level])
  end

  def requester_group_visibility?
    result_items.map(&:group_visibility).include?(Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level])
  end

  def private_article_present?
    result_articles.joins(:folder).where('solution_folders.visibility > 2').exists?
  end

  def post_cant_find_anything
    ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent.new(params: @params).call
  end

  def hybrid_results
    hybrid_helper.hybrid_results
  end

  def article_params
    hybrid_helper.article_params
  end

  def service_item_params
    hybrid_helper.service_item_params
  end

  def result_articles
    hybrid_helper.result_articles
  end

  def result_items
    hybrid_helper.result_items
  end

  def hybrid_helper
    @hybrid_helper ||= ServiceBot::Intents::HybridIntentHelper.new(params: @params)
  end
end
