# frozen_string_literal: true
module TimeTracking
  module Actions
    module Base
      def make_tt_rest_call(request_path, method_name, request_body = {})
        begin
          tt_response = TimeTracking::Services::TimeEntryService.new(params: {}, parent_obj: nil, options: tt_rest_call_options(request_path, method_name, request_body), action: nil).api_call
          return {} if tt_response.blank?
          JSON.parse(tt_response).deep_symbolize_keys
        rescue => err
          Rails.logger.error("Error: while making #{method_name} API call for #{request_path}: account_id: #{Account.current.id}, error: #{err.message}")
          return {}
        end
      end

      private

      def tt_rest_call_options(request_path, method_name, request_body)
        {
          request_body: request_body,
          method_name: method_name,
          request_path: request_path,
          skip_user_privileges: true
        }
      end
    end
  end
end
