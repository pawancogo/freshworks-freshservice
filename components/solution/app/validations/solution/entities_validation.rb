# frozen_string_literal: true

module Solution
  class EntitiesValidation < ApiValidation
    attr_accessor :dir, :sort_by

    validates :dir,
          custom_inclusion: { in: Solution::Constants::SORT_BY_DIRECTIONS, ignore_string: :allow_string_param },
          allow_nil: true,
          allow_blank: true,
          on: :index
    validates :dir, presence: { message: :missing_direction }, on: :index, if: -> { sort_by.present? && dir.blank? }
  end
end
