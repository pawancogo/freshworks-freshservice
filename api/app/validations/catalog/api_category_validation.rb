# frozen_string_literal: true
module Catalog
  class ApiCategoryValidation < ::ApiValidation
  attr_accessor :name, :description
  validates :name, required: { allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :description, required: { allow_nil: false }
  end
end
