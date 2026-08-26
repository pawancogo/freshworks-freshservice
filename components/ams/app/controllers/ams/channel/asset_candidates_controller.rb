# frozen_string_literal: true

module Ams
  module Channel
    class AssetCandidatesController < Ams::ChannelController
      before_action :validate_params, :set_source_type, only: [:create]
      before_action :validate_filter_params, only: [:destroy]
      skip_before_action :build_object, only: [:create], raise: false
      def create
        response = Asset::AssetCandidateCreateService.call(params[cname], Asset::AssetCandidateValidation)
        if response.success
          render_data(response.item, status: :created)
        else
          render_custom_errors(response.item, response.error_options_present)
        end
      end

      # DELETE /api/channel/ams/asset-candidates?source_id=1
      def destroy
        SidekiqWorker.enqueue(Asset::AssetCandidateDestroyWorker, { source_id: params[:source_id], source_type: Cmdb::AssetCandidate.source_types[:alert_integrations] })
        head :accepted
      end

      private

      def feature_name
        Asset::ServiceConstants.services_features
      end

      def validate_params
        params[cname] = params[cname].permit(:source_id, :discovered_asset_name, :workspace_id, meta: :asset_mapping_id)
      end

      def validate_filter_params
        params.permit(*ApiConstants::DEFAULT_PARAMS, :source_id)
        validator = Asset::AssetCandidateValidator.call(params)
        render_errors(validator.errors, validator.error_options) unless validator.valid?
      end

      def set_source_type
        params[cname].merge!({ source_type: Cmdb::AssetCandidate.source_types[:alert_integrations] })
      end

      wrap_parameters(*[:asset_candidate, exclude: [], format: [:json]])
    end
  end
end
