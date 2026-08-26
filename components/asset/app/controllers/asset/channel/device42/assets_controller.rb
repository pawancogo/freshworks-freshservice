# frozen_string_literal: true
module Asset
  module Channel
    module Device42
      class AssetsController < Asset::AssetsController
        include CommonConcern
        include AsyncApiJobsHelper

        before_action :set_accessors, only: [:create, :update]
        before_action :set_asset_state, only: :create
        before_action :restore_asset, only: :update
        skip_before_action :before_load_object, :load_object, :after_load_object, only: :bulk_destroy
        before_action :validate_id_count, only: :bulk_destroy

        def bulk_destroy
          request_id = request.uuid
          update_job_details_in_redis(Account.current.id, request_id, { 'status_id': ASYNC_API_JOB_STATUSES['QUEUED'], 'user_id': @current_user.id})
          store_in_s3('request', request_id, { asset_ids: @input_ids, current_user_id: current_user.id, channel: RequestStore.read(:channel_api)  })
          SidekiqWorker.enqueue(Asset::AssetBulkDeleteApiWorker, { request_id: request_id, action: 'bulk_delete_assets' })
          @response_data = async_api_response(request_id)
          status = :accepted
          render '/response', status: status
        end

        def active_assets_condition(wkp_condition)
          wkp_condition.present? ? wkp_condition.gsub('AND', '').strip : ''
        end

        def set_accessors # setting from_mkp_discovery true to update the last_updated_by_source in asset model callback
          @item.from_mkp_discovery = @item.skip_mandatory_check = @item.skip_default_unique_check = true
        end

        def set_asset_state
          asset_state_field = "asset_state_#{Cmdb::CiType.hardware.id}"
          return unless @item.ci_type.is_hardware? && @item.level_field_attributes[asset_state_field].blank?
          if @item.user_id.blank?
            asset_state = Cmdb::CmdbHelper::IN_STOCK
          else
            asset_state = Cmdb::CmdbHelper::IN_USE
          end
          @item.level_field_attributes[asset_state_field] = asset_state
        end

        private

        def check_active_asset
        end

        def valid_asset_type?
          @ci_type = Cmdb::CiType.find_by(id: @ci_type_id)
          render_errors({ asset_type_id: :invalid_ci_type}, {ci_type: @ci_type_id}) and return false if @ci_type.nil?
          @ci_type.enable_ancestors if @ci_type.disabled
          true
        end

        def restore_asset
          @item.deleted = @item.disabled = false unless @item.is_active?
        end

        def validate_id_count
          params.permit(Asset::AssetConstants::ASSETS_DELETE_FIELD, ApiConstants::DEFAULT_PARAMS)
          render_errors({ids: :missing_field}) and return if params[:ids].blank?
          @input_ids = params[:ids].split(',').map { |id|  id.to_i }
          render_request_error(:max_assets, 400) and return if @input_ids.size > ApiConstants::MAX_BULK_ITEMS
        end
      end
    end
  end
end
