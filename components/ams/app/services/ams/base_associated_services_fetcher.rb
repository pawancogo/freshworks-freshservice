# frozen_string_literal: true

module Ams
  class BaseAssociatedServicesFetcher
    ASSOCIATION_TYPE = 'services'.freeze
    Result = Struct.new(:payload, :status, keyword_init: true)

    attr_reader :page, :per_page

    def initialize(page:, per_page:)
      @page = normalise_pagination_param(:page, page)
      @per_page = normalise_pagination_param(:per_page, per_page)
    end

    def call
      cmdb_requests = fetch_cmdb_requests
                        .order(:created_at)
                        .paginate(page: page, per_page: per_page)
      cmdb_requests_list = cmdb_requests.to_a
      total_entries = cmdb_requests.total_entries

      data_retriever = Itam::AssociatedCisAndServicesDataRetriever.new(cmdb_requests_list, ASSOCIATION_TYPE)
      enriched_cmdb_requests = data_retriever.call

      return not_found_result if data_retriever.parsed_response.blank?

      log_invalid_ids(data_retriever.invalid_ids) if data_retriever.invalid_ids.any?
      Result.new(payload: build_payload(enriched_cmdb_requests, total_entries), status: 200)
    end

    private

    # Subclasses override: return an AR scope of Itam::Cmdb::Request rows (unordered, unpaginated).
    def fetch_cmdb_requests
      raise NotImplementedError
    end

    # Subclasses override: render enriched cmdb_requests via the appropriate blueprint view.
    def build_payload(_cmdb_requests, _total_entries)
      raise NotImplementedError
    end

    def normalise_pagination_param(param, value)
      parsed = value.to_i
      parsed.positive? ? parsed : ApiConstants::DEFAULT_PAGINATE_OPTIONS[param]
    end

    def not_found_result
      Result.new(payload: nil, status: 404)
    end

    def log_invalid_ids(invalid_ids)
      errors = invalid_ids.flat_map do |category, errors_array|
        errors_array.map { |err| err.merge('category' => category) }
      end
      Rails.logger.info("Device42 returned invalid IDs for associated services: #{errors.to_json}")
    end

    # total_entries is calculated before D42 call is made
    # D42 response may have fewer entries than total_entries due to invalid entries or other issues
    # but total_entries is used for pagination meta to provide correct information about total available entries.
    def request_meta(total_entries)
      {
        total_count: total_entries,
        per_page: per_page.to_i,
        total_pages: (total_entries / per_page.to_f).ceil
      }
    end
  end
end
