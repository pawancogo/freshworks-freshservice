# frozen_string_literal: true
module Itil
  class ApiBulkActionsValidation < ApiValidation
    attr_accessor :ids, :group_id, :owner_id
    attr_reader :type

    validates :ids, required: true
    validates :ids, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, on: [:pick_up, :assign_multiple, :restore_multiple, :move_ws, :delete_multiple, :delete_forever]
    validates :group_id, custom_numericality: { only_integer: true, greater_than: 0 }, on: [:assign_multiple]

    validates :owner_id, required: true, custom_numericality: { only_integer: true, greater_than: 0 }, on: :assign_multiple
    validate :check_ids_count, if: -> { @ids && errors[:ids].blank? }

    def check_ids_count
      if filters_v2?
        errors.add(:ids, I18n.t('helpdesk.flash.enhanced_bulk_action_limit', count: Itil::ApiItilConstants::ITIL_BULK_ACTION_LIMIT_EXTENDED)) if @ids.length > Itil::ApiItilConstants::ITIL_BULK_ACTION_LIMIT_EXTENDED
      else
        errors.add(:ids, I18n.t('helpdesk.flash.bulk_action_limit')) if @ids.length > ::Itil::ApiItilConstants::ITIL_BULK_ACTION_LIMIT
      end
    end

    def filters_v2?
      case type
      when 'CHANGE', 'RELEASE'
        true
      else
        false
      end
    end
  end
end
