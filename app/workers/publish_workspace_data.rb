# frozen_string_literal: true
class PublishWorkspaceData < BaseWorker
  sidekiq_options queue: :delete_workspace

  def perform(args)
    Sharding.select_shard_of(args[:current_account_id]) do
      @account = Account.fetch_by_id(args[:current_account_id]).make_current
      @workspace = @account.workspaces.find_by(display_id: args[:workspace_id]).make_current
      @account.users.find_by(id: args[:user_id]).make_current
      publish_service_items if args[:publish_service_items]
      publish_solution_articles if args[:publish_solution_articles]
    end
  end

  private

  def publish_service_items
    @workspace.catalog_items.where(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]).find_in_batches(batch_size: 100) do |items|
      items.each { |item| item.update(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }
    end
  end

  def publish_solution_articles
    @workspace.solution_articles.where(status: Solution::Article::STATUS_KEYS_BY_TOKEN[:draft]).find_in_batches(batch_size: 100) do |articles|
      articles.each { |article| article.update(status: Solution::Article::STATUS_KEYS_BY_TOKEN[:published]) }
    end
  end
end
