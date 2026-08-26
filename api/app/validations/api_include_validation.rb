#frozen_string_literal: true
class ApiIncludeValidation < ApiValidation
  attr_accessor :include, :include_array
  validates :include, data_type: { rules: String }
  validate :validate_include, if: -> { errors[:include].blank? && include }


  def initialize(params, const_params)
    @include_params= const_params
    super(params)
  end

  def validate_include
    @include_array = include.split(',').map!(&:strip)
    unless include_array.present? && (include_array - @include_params ).blank?
      errors.add(:include, :not_included, list: @include_params.join(', '))
    end
  end
end
