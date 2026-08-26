# Class to remove document from ES
#
class Search::V2::Operations::DocumentRemove
  include SearchCentralMigration

  def initialize(args)
    args.symbolize_keys!

    @klass      = args.delete(:klass_name)
    @type       = args.delete(:type)
    @account_id = args.delete(:account_id)
    @doc_id     = args.delete(:document_id)
    @timestamps = args.delete(:timestamps)
    @url        = args.delete(:url)
    @params     = args
    @payload_type = @params[:uuid].split('-')[1]
  end

  def perform
    return delete_object_with_version if SearchV2::SearchPoller::ESV2_DELETE_V2_MODELS.include?(@klass)
    if SearchV2::SearchPoller::ESV2_IGNORED_MODELS.exclude?@klass
      SearchService::Client.new(@account_id).delete_object(@type, @doc_id, @url, @params[:uuid]) unless global_search_central_migration?(@payload_type)
    end
    SearchService::Client.new(@account_id).delete_object(@params[:count_document], @doc_id, false, @params[:uuid]) if @params[:count_document] && !analytics_search_central_migration?(@payload_type)
  end

  def delete_object_with_version
    SearchService::Client.new(@account_id).delete_object_v2(@type, @doc_id, @params[:version], @params[:uuid]) unless global_search_central_migration?(@payload_type)
    SearchService::Client.new(@account_id).delete_object_v2(@params[:count_document], @doc_id, @params[:version], @params[:uuid])  if @params[:count_document] && !analytics_search_central_migration?(@payload_type)
  end
end