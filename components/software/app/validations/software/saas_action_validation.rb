# frozen_string_literal: true
class Software::SaasActionValidation < ApiValidation
  attr_accessor :application_id, :user_ids, :aktion

  validates :application_id, required: true, if: -> { @action.eql?('status') }
  validates :user_ids, required: true, data_type: { rules: String, allow_nil: false }, if: -> { @action.eql?('status') }
  validates :aktion, required: true, data_type: { rules: String, allow_nil: false }, if: -> { @action.eql?('status') }
end
