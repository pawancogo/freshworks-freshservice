# frozen_string_literal: true
class Solution::KnowledgeCueTicketValidation < ApiValidation
  attr_accessor :user_id, :is_helpful, :message, :group_id, :responder_id, :description_html

  validates :user_id, required: true, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: false, ignore_string: :allow_string_param  }, if: -> { action?(:feedback) }
  validates :is_helpful, required: true, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }, if: -> { action?(:feedback) }
  validates :message, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT }, if: -> { action?(:feedback) }
  validates :description_html, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT }, required: true, if: -> { action?(:assign) }
  validates :group_id, :responder_id, custom_numericality: { only_integer: true, force_allow_string: true }, if: -> { action?(:assign) }

  private

  def action?(context_name)
    validation_context.eql?(context_name)
  end
end
