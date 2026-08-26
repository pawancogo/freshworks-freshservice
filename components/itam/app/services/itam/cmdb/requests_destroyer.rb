# frozen_string_literal: true
module Itam
  module Cmdb
    class RequestsDestroyer
      def initialize(model_requests, new_requests)
        @existing_requests = model_requests
        @new_requests = new_requests
      end

      def destroy_stale_requests
        new_request_item_ids = @new_requests.pluck(:item_id)
        removed_requests = format_requests(@existing_requests) - @new_requests
        @existing_requests.each { |request| new_request_item_ids.exclude?(request.item_id) && request.destroy } # Remove db requests if not present in new_requests
        removed_requests
      end

      private

      def format_requests(requests)
        requests.map { |req| { item_id: req.item_id, item_type: req.item_type, added_by: req.added_by } }
      end
    end
  end
end
