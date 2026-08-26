# frozen_string_literal: true
module Solution
  class ArticleTemplatesFilterValidation < FilterValidation
    SORT_BY_FIELDS = %w[title updated_at usage_count created_by].freeze
    SORT_DIRECTIONS = %w[asc desc].freeze

    attr_accessor :dir, :sort_by, :term

    validates :dir, custom_inclusion: { in: SORT_DIRECTIONS, ignore_string: :allow_string_param }, on: :index
    validates :sort_by, custom_inclusion: { in: SORT_BY_FIELDS, ignore_string: :allow_string_param }, on: :index

    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
    end
  end
end
