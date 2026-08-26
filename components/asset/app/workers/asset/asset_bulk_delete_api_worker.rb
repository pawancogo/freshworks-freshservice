# frozen_string_literal: true
module Asset
  class AssetBulkDeleteApiWorker < AsyncApiJobs::Worker
    sidekiq_options queue: :async_api_public, retry: 0

    private

    def process_bulk_delete_assets(request)
      @response_hash_key_name = :assets
      success_count = 0
      aggregated_response = { assets: [] }
      request['current_user_id'] = nil # use conditional check with request['channel'] while extending this worker for other cases
      request['asset_ids'].each do |display_id|
        response_code, response = make_internal_api("/api/channel/device42/assets/#{display_id}", {}, request['current_user_id'], :delete) # use request['channel'] to set channel/private API while extending this worker
        current_response = {}
        if response_code == 204
          current_response['display_id'] = display_id
          current_response['success'] = true
          success_count += 1
        else
          current_response['display_id'] = display_id
          current_response['success'] = false
          current_response['errors'] = (response_code == 404) ? 'not found' : response['errors']
        end
        aggregated_response[:assets] << current_response
      end
      [aggregated_response, success_count]
    end
  end
end
