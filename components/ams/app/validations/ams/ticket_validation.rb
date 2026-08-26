# frozen_string_literal: true

module Ams
  class TicketValidation
    def self.call(params, item = nil, allow_string_param = false)
      const_get(params[:action].classify).new(params, item, allow_string_param)
    end

    class Update < ApiValidation
      # TODO: Add validations for other parameters also.
      attr_accessor :assets, :detach, :priority, :status, :reopened

      validates :assets, data_type: { rules: Hash }, allow_nil: false, hash: { ids: { data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, ignore_string: :allow_string_param, greater_than: 0 }, allow_nil: false }, custom_length: { maximum: Ams::Constants::MAX_ASSET_IDS, message: "More than #{Ams::Constants::MAX_ASSET_IDS} asset ids are passed for association" } }, hostname: { data_type: { rules: String } }, detach: { data_type: { rules: 'Boolean' } } }

      validates :priority, allow_nil: false, custom_inclusion: { in: TicketConstants::PRIORITY_NAMES_BY_KEY.keys }, custom_numericality: { only_integer: true, ignore_string: :allow_string_param }

      validates :status, allow_nil: false,
          custom_inclusion: { in: ->(_) { Account.current.ticket_status_values_from_cache.reject(&:deleted).map(&:status_id) }, ignore_string: :allow_string_param },
          custom_numericality: { only_integer: true, ignore_string: :allow_string_param }
    end
  end
end
