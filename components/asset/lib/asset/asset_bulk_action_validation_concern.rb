# frozen_string_literal: true
module Asset
  module AssetBulkActionValidationConcern
    def process_invalid_ids(items, input_ids, invalid_ids)
      invalid_ids.concat(input_ids - items.map(&:id)) if items.size < input_ids.size
      invalid_ids.present? ? invalid_ids.map { |id| { id: id, http_code: ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], error: render_404_error(:ids, id), success: false } } : []
    end

    def render_404_error(field, item_id)
      render_bulk_api_errors(:invalid_id, field, nil, ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], BaseError.new(:invalid_id, id: item_id).message)
    end

    def render_bulk_api_errors(code, field, nested_field, http_code, message)
      { code: code, field: field, nested_field: nested_field, http_code: http_code, message: message }
    end
  end
end
