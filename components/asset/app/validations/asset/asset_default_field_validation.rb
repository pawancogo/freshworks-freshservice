# frozen_string_literal: true
module Asset
  class AssetDefaultFieldValidation < ApiValidation
    attr_accessor :group_by
    def initialize(request_params)
      super(request_params)
      @request_params = request_params
    end

    validates :group_by, custom_inclusion: { in: Cmdb::CmdbConstants::ALLOWED_GROUP_BY_VALUES }, if: -> { @request_params[:group_by].present? }
  end
end
