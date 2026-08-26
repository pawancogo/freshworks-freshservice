# Class to add document insert/updates to ES
#
class Search::V2::Operations::DocumentAdd
  include SearchCentralMigration
  def initialize(args)
    args.symbolize_keys!

    @klass      = args.delete(:klass_name)
    @type       = args.delete(:type)
    @account_id = args.delete(:account_id)
    @doc_id     = args.delete(:document_id)
    @timestamps = args.delete(:timestamps)
    @data       = args.delete(:data)
    @url        = args.delete(:url)
    @params     = args
    @payload_type = @params[:uuid].split('-')[1]
  end

  def perform
    entity = @data || entity_scoper
    if entity
      # All dates to be stored in UTC
      Time.use_zone('UTC') do
        if SearchV2::SearchPoller::ESV2_IGNORED_MODELS.exclude?@klass
          SearchService::Client.new(@account_id).write_object(entity, @params[:version], @params[:parent_id], @type, @url, @params[:uuid]) unless global_search_central_migration?(@payload_type)
        end
        SearchService::Client.new(@account_id).write_count_object(entity, @params[:version], @params[:count_document], @params[:uuid]) if @params[:count_document] && !analytics_search_central_migration?(@payload_type)
      end
    end
  end

  def entity_scoper
    return @klass.constantize.find_by(account_id: @account_id, id: @doc_id) if Account.current.ticket_archival? && @klass.eql?('Helpdesk::Archived::Ticket')
    @klass.constantize.unscoped.find_by(account_id: @account_id, id: @doc_id)
  end
end