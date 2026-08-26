# frozen_string_literal: true
module Channel
  class CentralPayloadFilterValidation < ApiValidation
    include Channel::Internal::DevopsChannelConstants

    attr_accessor :module, :id, :applied_action, :applied_entity, :data

    validates :module, data_type: { required: true, rules: String }, custom_inclusion: { in: MODULE_MAPPING.keys }
    validates :id, data_type: { required: true, rules: String }
    validates :applied_action, data_type: { required: true, rules: String }, custom_inclusion: { in: ALLOWED_ACTIONS }
    validates :applied_entity, data_type: { required: true, rules: String }, custom_inclusion: { in: ALLOWED_ENTITIES }
    validates :data, data_type: { rules: Array, required: true }, presence: true,
              array: { data_type: { rules: Hash, required: true },
                       hash: { id: { custom_numericality: { only_integer: true, greater_than: 0, required: true } },
                               url: { data_type: { required: true, rules: String } } } }
  end
end
