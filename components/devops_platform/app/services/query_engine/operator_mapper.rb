# frozen_string_literal: true
module QueryEngine
  module OperatorMapper
    DICTIONARY = {
      is: 'equal',
      is_not: 'notEqual',
      contains: 'like',
      does_not_contain: 'notLike',
      includes: 'in',
      any_of: 'in',
      does_not_include: 'notIn',
      none_of: 'notIn',
      is_empty: 'equal',
      is_not_empty: 'notEqual',
      starts_with: 'like',
      ends_with: 'like'
    }.with_indifferent_access.freeze

    def self.get_mapped_operator(operator)
      DICTIONARY[operator]
    end
  end
end
