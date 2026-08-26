# frozen_string_literal: true

module Asset
  module BulkActionsConcern
    extend ActiveSupport::Concern

    included do
      skip_before_action :load_object, only: %i[bulk_delete_forever bulk_restore]
      before_action :parse_ids, only: %i[bulk_delete_forever bulk_restore]
      before_action :validate_bulk_actions, only: %i[bulk_delete_forever bulk_restore]
      before_action :bulk_load_objects, only: %i[bulk_delete_forever bulk_restore]
    end

    def bulk_restore
      @failed_ids = @items.each_with_object([]) do |item, failure_arr|
        item.deleted = item.disabled = false
        failure_arr << item.display_id unless item.save
      end
      render_bulk_action_response
    end

    def bulk_delete_forever
      @removable_asset_ids = []
      @failed_ids = @items.each_with_object([]) do |item, failure_arr|
        if item.update(trashed: true)
          @removable_asset_ids << item.id
        else
          failure_arr << item.display_id
        end
      end
      SidekiqWorker.enqueue(Asset::DestroyCmdbConfigItems, { asset_ids: @removable_asset_ids })
      render_bulk_action_response
    end

    private

    def parse_ids
      params[:ids] = params[:ids].split(',') if params[:ids].is_a?(String)
      # If nil, error will be thrown in bulk_actions_validation
      params[:ids]&.map!(&:to_i)
    end

    def validate_bulk_actions
      bulk_actions_validation = BulkAssetActionsValidation.new(params)
      render_custom_errors(bulk_actions_validation, true) unless bulk_actions_validation.valid?
    end

    def bulk_load_objects
      # Wrap params is tied to the controller and not action. Hence we need to allow the cname param also.
      # However, we are not allowing any params within cname.
      params.permit(*ApiConstants::DEFAULT_PARAMS, 'ids', cname => {})
      @items = scoper.permissible(current_user).where('display_id IN (?) AND (deleted = 1 OR disabled = 1)', params[:ids])
      @unprivileged_ids = params[:ids] - @items.map(&:display_id)
    end

    def render_bulk_action_response
      failed_count = @unprivileged_ids.size + (@failed_ids&.size || 0)
      if failed_count.zero?
        head :no_content
      else
        total_count = params[:ids].size
        @response_data = {
          success: 'partial',
          total_count: total_count,
          success_count: total_count - failed_count,
          failed_count: failed_count,
          errors: bulk_error_response
        }
        render '/response', status: :multi_status
      end
    end

    def bulk_error_hash
      {
        access_denied: {
          ids: @unprivileged_ids
        },
        failed_items: {
          ids: @failed_ids
        }
      }
    end

    def bulk_error_response
      bulk_error_hash.each_with_object([]) do |(error_code, value), result|
        next if value[:ids].empty?
        error_hash = {
          ids: value[:ids],
          code: error_code
        }.tap { |hsh| hsh[:message] = ErrorConstants::ERROR_MESSAGES[error_code] if ErrorConstants::ERROR_MESSAGES.key?(error_code) }
        result.push(error_hash)
      end
    end
  end
end
