# frozen_string_literal: true
module ModelUtilitiesConcerns
  module OrderByConcern
  extend ActiveSupport::Concern

  included do
    scope :order_by, ->(order_column, order_direction = "asc") {
      # Ensure order_column is a valid column name
      if column_names.include?(order_column.to_s) && %w[asc desc].include?(order_direction)
        reorder("#{order_column} #{order_direction}")
      else
        all # Return records with default scope
      end
    }
  end
  end
end
