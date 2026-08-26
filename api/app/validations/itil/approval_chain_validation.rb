# frozen_string_literal: true
module Itil
  class ApprovalChainValidation < ApiValidation
    attr_reader :rule, :type

    validates :type, required: true, data_type: { rules: Integer }, custom_inclusion: { in: Itil::Approval::APPROVAL_TYPES_BY_KEY.keys }, if: -> { private_api? }
    validates :rule, required: true, data_type: { rules: Integer }, custom_inclusion: { in: Itil::Approval::APPROVAL_TYPES_BY_KEY.keys }, unless: -> { private_api? }
  end
end
