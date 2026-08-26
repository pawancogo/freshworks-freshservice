# frozen_string_literal: true
module Itil
  class WatchersValidation < ::ApiValidation
    attr_reader :user_id, :type
    attr_accessor :ids

    validates :user_id, required: true, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: false }, on: [:create, :destroy]
    validates :ids, required: true, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, on: :unwatch_multiple
    validate :check_ids_count, if: -> { @ids && errors[:ids].blank? }, on: :unwatch_multiple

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
