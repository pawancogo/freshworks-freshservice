# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class FilterParams
      attr_reader :params

      def initialize(params)
        @params = params.dup
      end

      def call
        sanitize_filter_params
      end

      private

      def sanitize_filter_params
        set_default_filter_values
        @params[:order_by] = @params[:order_by].to_sym
        @params
      end

      def set_default_filter_values
        @params[:filter].blank? && @params[:filter] = ReferenceForm::FieldConstants::FILTER_TYPES[:all]
        @params[:order_by].blank? && @params[:order_by] = ReferenceForm::FieldConstants::SORT_BY_FIELDS[:label]
        @params[:order_type].blank? && @params[:order_type] = ReferenceForm::FieldConstants::SORT_BY_DIRECTIONS[:asc]
      end
    end
  end
end
