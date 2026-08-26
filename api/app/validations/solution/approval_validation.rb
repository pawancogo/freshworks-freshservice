# frozen_string_literal: true
class Solution::ApprovalValidation < ApiValidation
  attr_accessor :approval_status, :remark
  # Not supporting to cancel solution article approval. if in future other modules required to cancel approval and going to modify below validation
  # then make sure that handle solution article case also.
  validates :approval_status, required: true, custom_inclusion: { in: Itil::Approval::APPROVAL_TOKEN_BY_KEY.keys[0..2] }
  validates :remark, data_type: { rules: String, allow_nil: true }
  validates :remark, required: true, if: -> { approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]) }
end
