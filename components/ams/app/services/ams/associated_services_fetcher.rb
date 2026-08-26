# frozen_string_literal: true

module Ams
  class AssociatedServicesFetcher < BaseAssociatedServicesFetcher
    # Backward compatibility for specs: Ams::AssociatedServicesFetcher::Result
    Result = BaseAssociatedServicesFetcher::Result

    attr_reader :parent

    def initialize(parent:, page:, per_page:)
      @parent = parent
      super(page: page, per_page: per_page)
    end

    private

    def fetch_cmdb_requests
      parent.cmdb_requests.services
    end

    def build_payload(cmdb_requests, total_entries)
      Itam::Cmdb::RequestBlueprint.render_as_hash(
        cmdb_requests,
        view: :associated_services,
        root: :associated_services,
        meta: request_meta(total_entries)
      )
    end
  end
end
