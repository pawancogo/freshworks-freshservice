class SearchV2::SearchPoller < BaseWorker

  ESV2_IGNORED_MODELS = ['Itil::ItTask','Task'].freeze
  ESV2_DELETE_V2_MODELS = %w(Helpdesk::Ticket Itil::Problem Itil::Change Itil::Release).freeze
  sidekiq_options queue: :es_v2, retry: 2, backtrace: 10, failures: :exhausted

  sidekiq_retries_exhausted do |job, exception|
    sidekiq_retry_handler(job, exception)
  end

  def perform(args)
    begin
      version = (args[:action_epoch] * 1000000).ceil
      Rails.logger.info "Version of search document - #{version}, Account ID: #{args[:account_id]}, Document ID: #{args.dig("#{args[:object]}_properties".to_sym, 'document_id')}, Document Class: #{args.dig("#{args[:object]}_properties".to_sym, 'klass_name')}"
      search_payload = args["#{args[:object]}_properties".to_sym].merge({
        'version' => version,
        uuid: args[:uuid]
      })
      case search_payload['action']
      when 'destroy'
        Search::V2::Operations::DocumentRemove.new(search_payload).perform
      else
        Search::V2::Operations::DocumentAdd.new(search_payload).perform
      end
    rescue Exception => e
      if [SearchService::Errors::OperationTimeoutException, Circuitbox::ServiceFailureError, SearchService::Errors::RequestTimedOutException, SearchService::Errors::ServiceUnavailableException].include?(e.class)
        Rails.logger.info("Search Poller Search Service exception encountered for account_id #{args[:account_id]} and the Args are : #{args.inspect} and exception is #{e.inspect} and backtrace is #{e.backtrace}")
      else
        Rails.logger.info("Search Poller exception encountered for account_id #{args[:account_id]} and the Args are : #{args.inspect} and exception is #{e.inspect} and backtrace is #{e.backtrace}")
      end
      NewRelic::Agent.notice_error(e, { arguments: args, search_service_error: true })
      raise e
    end
  end
end
