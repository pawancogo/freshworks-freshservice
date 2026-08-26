# frozen_string_literal: true
module SearchService
  class ParallelRequest < Request
    def initialize(path, method, uuid, payload, headers, account_id, additional_info = {})
      @logger = SearchService::Logger.new(uuid, Search::Utils::SEARCH_LOGGING[:request])
      @account_id = account_id
      @additional_info = (additional_info || {})
      @typhoeus_request = Typhoeus::Request.new(path, method: method, body: payload, headers: headers, accept_encoding: 'gzip, deflate', timeout: @additional_info.fetch(:timeout, TIMEOUT))
      attach_callbacks
    end
  end
end
