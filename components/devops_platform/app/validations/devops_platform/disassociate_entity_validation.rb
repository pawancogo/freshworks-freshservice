# frozen_string_literal: true
module DevopsPlatform
  class DisassociateEntityValidation < ApiValidation
    include Constants

    attr_accessor :disassociate_ids
    validates :disassociate_ids, required: true, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  end
end
