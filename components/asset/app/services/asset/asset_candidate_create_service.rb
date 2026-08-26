# frozen_string_literal: true

class Asset::AssetCandidateCreateService < ApplicationService

  attr_accessor :validator, :allow_string_param, :skip_validation, :asset_candidate_payload

  def initialize(asset_candidate_payload, validator_class)
    self.asset_candidate_payload = asset_candidate_payload
    self.validator = validator_class.new(asset_candidate_payload)
  end

  def call
    return build_response(false, validator, error_options_present: true) unless validator.valid?
    create_asset_candidate
  end

  def create_asset_candidate
    build_asset_candidate
    if @item.save
      build_response(true, @item, error_options_present: false)
    else
      build_response(false, @item, error_options_present: false)
    end
  end

  private

  def build_asset_candidate
    @item = current_account.asset_candidates.new(asset_candidate_payload)
  end

  def build_response(success_status, item, error_options_present:)
    Asset::AssetResponse.new(success_status, item, error_options_present)
  end
end
