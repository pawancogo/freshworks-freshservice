# frozen_string_literal: true

module DocumentGenerator
  module BulkActionsUtils
    module_function

    def filter_documents(document_ids, privilege:)
      accessible_ids = Account.current.catalog_requested_documents
                              .permissible(privilege)
                              .where(id: document_ids).ids
      inaccessible_ids = document_ids.map(&:to_i) - accessible_ids
      { accessible_ids: accessible_ids, inaccessible_ids: inaccessible_ids }
    end

    def enqueue_destroy_worker(document_ids)
      SidekiqWorker.enqueue(DocumentGenerator::BulkDestroyWorker, document_ids: document_ids)
    end

    def enqueue_download_worker(document_ids)
      SidekiqWorker.enqueue(DocumentGenerator::BulkDownloadWorker, document_ids: document_ids)
    end

    def build_destroy_response(filter_result)
      accessible_count = filter_result[:accessible_ids].size
      inaccessible_count = filter_result[:inaccessible_ids].size
      inaccessible_ids = filter_result[:inaccessible_ids]
      total = accessible_count + inaccessible_count

      if inaccessible_count.zero?
        { data: response_data(total, accessible_count, inaccessible_count), status: :ok }
      else
        status_val = accessible_count.zero? ? 'failed' : 'success'
        data = response_data(total, accessible_count, inaccessible_count, status_val)
        data[:errors] = { ids: inaccessible_ids, code: 'access_denied', message: 'You are not authorized to perform this action' } if inaccessible_ids.any?
        { data: data, status: ((status_val == 'success') ? :multi_status : :bad_request) }
      end
    end

    def build_download_response(request_id)
      { data: { status: 'processing', message: '', request_id: request_id }, status: :accepted }
    end

    def response_data(total, success, failed, status = 'success')
      { status: status, total_count: total, success_count: success, failed_count: failed }
    end
  end
end
