# frozen_string_literal: true

module Asset
  class BulkAssetActionsValidation < ApiValidation
    attr_accessor :ids
    validates :ids, required: true, data_type: { rules: Array, allow_nil: false }
    validate :check_assets_count, unless: -> { errors[:ids].present? }

    def check_assets_count
      errors.add(:ids, I18n.t('helpdesk.flash.bulk_action_limit')) if @ids.length > ::ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
    end
  end
end
