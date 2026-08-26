# frozen_string_literal: true
module DocumentGenerator
  class TemplateFilterValidation < FilterValidation
    attr_accessor :include, :include_array

    validates :include, data_type: { rules: String }
    validate :validate_include, if: -> { errors[:include].blank? && include }

    def validate_include
      valid_includes = DocTemplate::Constants::INDEX_FILTER_VALID_INCLUDES
      @include_array = include.split(',').map!(&:strip)
      invalid_includes = (@include_array - valid_includes) if @include_array.present?
      return if invalid_includes.blank?
      errors.add(:include, :not_included, list: valid_includes.join(', '))
    end
  end
end
