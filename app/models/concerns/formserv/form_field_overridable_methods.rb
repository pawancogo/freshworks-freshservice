# frozen_string_literal: true
  module Formserv
    module FormFieldOverridableMethods
      extend ActiveSupport::Concern

      # This concern can be used to override the formserv field's callbacks and class methods

      # Methods overridden to bring compatibility with Formserv v41.0 gem
      def validate_value_uniqueness?
        !dependent?
      end

      def placeholder=(value)
        @placeholder = value || ''
      end
    end
  end
