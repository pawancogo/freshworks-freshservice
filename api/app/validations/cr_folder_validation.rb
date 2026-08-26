# frozen_string_literal: true
class CrFolderValidation < ApiValidation
  attr_accessor :id, :name
  validates :name, required: true, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
end
