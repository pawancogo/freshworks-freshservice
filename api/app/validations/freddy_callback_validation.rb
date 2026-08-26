# frozen_string_literal: true
class FreddyCallbackValidation < ApiValidation
  attr_accessor :context, :generated_text, :channel_name, :ti, :context_type, :internal

  validates :context, required: true
  validates :generated_text, required: false
  validates :messages, required: false
  validates :context_type, required: true
  validates :channel_name, presence: true, if: :not_internal?
  validates :ti, presence: true, if: :not_internal?

  def not_internal?
    internal.blank?
  end
end
