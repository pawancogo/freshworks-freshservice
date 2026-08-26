# frozen_string_literal: true
module Asset
  class AssetCandidatesController < Asset::ApplicationController
    around_replica_for(actions: %i[index])
    before_action :render_count, only: :index
    before_action :validate_params, :validate_service_asset, only: :associate_asset
    after_action :link_asset_to_candidate, only: :associate_asset, if: -> { response.successful? && @item&.errors.empty? }

    def index
      super
      render_view(AssetCandidateBlueprint, @items, :ok, blueprinter_options)
    end

    def dismiss
      if @item.update(deleted: true)
        head :no_content
      else
        render_errors(@item.errors)
      end
    end

    def associate_asset
      if @item.update(params[cname].permit(:asset_id))
        render_view(AssetCandidateBlueprint, @item, :ok, blueprinter_options)
      else
        render_custom_errors
      end
    end

    private

    def render_count
      render_data({ asset_candidates: [], meta: { count: scoper.unmapped.active.count } }) and return if count?
    end

    def load_objects
      @items = scoper.unmapped.where(conditions).order(id: :desc).paginate(page: page, per_page: per_page)
    end

    def validate_filter_params
      params.permit(AssetCandidateConstants.permissible_filter_params)
      validator = AssetCandidateValidator.call(params)
      render_errors(validator.errors, validator.error_options) unless validator.valid?
    end

    def scoper
      current_account.asset_candidates.alert_integrations.permissible(current_user)
    end

    def feature_name
      ServiceConstants.services_features
    end

    def blueprinter_options
      if index?
        { root: :asset_candidates, view: :private_api_index, meta: get_meta }
      else
        { root: :asset_candidate, view: :private_api_show }
      end
    end

    def conditions
      { deleted: params[:trashed].to_s.to_bool }
    end

    def get_tabs_count
      key = params[:trashed].to_s.to_bool ? 'active_candidates_count' : 'dismissed_candidates_count'
      { key => scoper.unmapped.count - @items.total_entries }
    end

    def get_meta
      ListMetaBuilder.new(@items).as_json.merge!(get_tabs_count)
    end

    def count?
      params[:only].eql?('count')
    end

    def validate_params
      ParamsHelper.assign_and_clean_params(AssetCandidateConstants.field_mappings, params[cname])
      validator = AssetCandidateValidator.call(params)
      render_errors(validator.errors, validator.error_options ) unless validator.valid?
    end

    def validate_service_asset
      @mapped_asset = current_account.config_items.services.active.permissible(current_user).find(params[:service_id])
    end

    def error_options_mappings
      AssetCandidateConstants.field_mappings
    end

    def link_asset_to_candidate
      Ams::LinkAssetCandidateService.call(candidate_id: @item.meta['asset_mapping_id'], asset_id: @mapped_asset.display_id, asset_ref_id: @mapped_asset.id)
    end
  end
end
