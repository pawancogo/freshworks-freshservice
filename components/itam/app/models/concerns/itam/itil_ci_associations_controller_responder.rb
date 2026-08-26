# frozen_string_literal: true
module Itam
  module ItilCiAssociationsControllerResponder
    extend ActiveSupport::Concern

    def render_itil_ci_response(response_data, invalid_ids = [], all_empty = false)
      response_payload = response_data
      invalid_ids = invalid_ids
      all_empty = all_empty
      if invalid_ids.present?
        response_payload[:errors] = invalid_ids.flat_map do |category, errors_array|
          errors_array.map do |err|
            {
              category: category,
              id: err['id'],
              code: err['code'],
              msg: err['msg']
            }
          end
        end
      end

      @json_response = response_payload.to_json
      status_code =
        if all_empty && invalid_ids.present?
          400 # Bad Request
        elsif !all_empty && invalid_ids.present?
          207 # Multi-Status
        else
          200  # OK
        end

      render '/json_response', status: status_code
    end

    def get_response(cmdb_requests, cmdb_requests_total_entries)
      Itam::Cmdb::RequestBlueprint.render_as_hash( cmdb_requests, { view: :associated_cis, root: :data, meta: request_meta(cmdb_requests_total_entries) })
    end

    def request_meta(cmdb_requests_total_entries)
      {
        total_count: cmdb_requests_total_entries,
        per_page: params[:per_page].to_i,
        total_pages: (cmdb_requests_total_entries / params[:per_page].to_f).ceil
      }
    end
  end
end
