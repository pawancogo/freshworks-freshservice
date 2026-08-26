# frozen_string_literal: true

module SkillCore
  module Skillsets
    class FilterValidation < ::ApiValidation
      attr_accessor :per_page, :page

      validates :page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
      validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    end
  end
end
