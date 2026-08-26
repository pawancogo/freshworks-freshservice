# frozen_string_literal: true

module SanitizeSetter
  extend ActiveSupport::Concern
  include ActionView::Helpers::SanitizeHelper

  class_methods do
    def sanitize_setter(*attrs)
      attrs.flatten.each do |attr|
        define_method(:"#{attr}=") do |value|
          if value.is_a?(String)
            super(RailsFullSanitizer.sanitize(value.dup))
          else
            super(value)
          end
        end
      end
    end
  end
end
