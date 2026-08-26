# frozen_string_literal: true
module QueryEngine
  module FieldMapper
    module BaseMapper
      extend ActiveSupport::Concern

      class_methods do
        def get_mapped_field(field)
          dictionary[field]
        end

        def dictionary
          raise NotImplementedError, 'Dictionary is not present, please define in super class'
        end
      end
    end
  end
end
