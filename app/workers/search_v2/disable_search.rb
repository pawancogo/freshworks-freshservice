class SearchV2::DisableSearch < BaseWorker
  include Search::V2::Utils
  sidekiq_options :queue => :es_v2, :retry => 2, :backtrace => true, :failures => :exhausted

  def perform(args)
    SearchService::Client.new(Account.current.try(:id) || args[:account_id]).tenant_destroy
  end

end