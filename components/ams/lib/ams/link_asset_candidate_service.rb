# frozen_string_literal: true

module Ams
  class LinkAssetCandidateService < ApplicationService
    def initialize(candidate_id:, asset_id:, asset_ref_id:)
      @candidate_id = candidate_id
      @asset_id = asset_id
      @asset_ref_id = asset_ref_id
    end

    def call
      link_asset_candidate
    end

    private

    attr_reader :candidate_id, :asset_id, :asset_ref_id

    def link_asset_candidate
      ProxyService.new(build_params, link_asset_candidate_endpoint, :PUT).perform
    end

    def build_params
      {
        asset_id: asset_id,
        asset_ref_id: asset_ref_id
      }
    end

    def link_asset_candidate_endpoint
      format(Constants::CHANNEL_ENDPOINTS[:link_asset_candidate], { id: candidate_id })
    end
  end
end
