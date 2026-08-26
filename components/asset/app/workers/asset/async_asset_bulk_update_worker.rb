# frozen_string_literal: true
module Asset
  class AsyncAssetBulkUpdateWorker < AsyncApiJobs::Worker
    include Asset::AssetBulkActionValidationConcern

    sidekiq_options queue: :asset_bulk_update, retry: 2

    private

    def process_bulk_update_assets(request)
      @response_hash_key_name = :assets
      success_count = 0
      aggregated_response = { assets: [] }
      @current_user = User.find(request['current_user_id']).make_current
      @input_ids = request['asset_ids']
      load_items
      aggregated_response[:assets] = process_invalid_ids(@items, @input_ids, @invalid_ids)
      @items.each do |item|
        current_response = {}
        current_response[:id] = item.id
        if item.update(request['attributes'])
          success_count += 1
          current_response[:success] = true
          current_response[:http_code] = HTTP::Status::NO_CONTENT
        else
          current_response[:errors] = ErrorHelper.format_error(item.errors)
          current_response[:success] = false
        end
        aggregated_response[:assets] << current_response
      end
      [aggregated_response, success_count]
    end

    def load_items
      @invalid_ids = @input_ids.select(&:negative?) # marking negative ids as invalid.
      @input_ids = @input_ids - @invalid_ids
      @items = Cmdb::ConfigItem.active.permissible(@current_user).where('id in (?) AND deleted = 0', @input_ids)
    end
  end
end
