# frozen_string_literal: true
module Change
  class AssetCollisionValidation < ::ApiValidation
    attr_reader :planned_start_date, :planned_end_date, :item_ids, :change_id, :devices, :resources, :assets, :business_services

    validates :change_id, required: true, if: -> { ( @item_ids.blank? && !Account.current.itam_powered_from_device42? ) || ( Account.current.itam_powered_from_device42? && ci_ids_blank?) }

    validates :item_ids, required: true, data_type: { rules: Array, allow_nil: true },
      array: { data_type: { rules: Integer, allow_nil: false } }, if: -> { !Account.current.itam_powered_from_device42? && @change_id.blank? }

    validates :devices, data_type: { rules: Array, allow_nil: true },
      array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { Account.current.itam_powered_from_device42? && @change_id.blank? }

    validates :resources, data_type: { rules: Array, allow_nil: true },
      array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { Account.current.itam_powered_from_device42? && @change_id.blank? }

    validates :assets, data_type: { rules: Array, allow_nil: true },
      array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { Account.current.itam_powered_from_device42? && @change_id.blank? }

    validates :business_services, data_type: { rules: Array, allow_nil: true },
      array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { Account.current.itam_powered_from_device42? && @change_id.blank? }

    validates :planned_start_date, :planned_end_date, {
      data_type: { rules: String, message: :invalid_date_params, code: :invalid_date_params, allow_nil: false, allow_blank: false },
      date_time: { message: :invalid_date_params, code: :invalid_date_params, allow_nil: false, allow_blank: false },
      required: true
    }

    validate :invalid_params, if: -> { !Account.current.itam_powered_from_device42? &&
      errors[:change_id].blank? &&
      errors[:item_ids].blank? &&
      @change_id.present? &&
      @item_ids.present?
    }

    validate :invalid_params_combination, if: -> { Account.current.itam_powered_from_device42? &&
      errors[:change_id].blank? &&
      ci_errors_blank? &&
      @change_id.present? &&
      !ci_ids_blank?
    }

    private

    # Should throw error if both params are sent in params.
    # Change Details - should send change_id only
    # Change New - should send item_ids only
    def invalid_params
      @errors.add(:change_id, :change_id_or_item_ids)
      @errors.add(:item_ids, :change_id_or_item_ids)
    end

    def invalid_params_combination
      @errors.add(:change_id, :change_id_or_ci_ids)
      @errors.add(:ci_ids, :change_id_or_ci_ids)
    end

    def ci_ids_blank?
      [@devices, @resources, @assets, @business_services].all?(&:blank?)
    end

    def ci_errors_blank?
      Itam::Constants::CONFIG_ITEM_TYPE_NAMES.all? { |item_type| errors[item_type].blank? }
    end
  end
end
