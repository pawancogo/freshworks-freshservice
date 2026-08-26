# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class FilterFields
      attr_reader :params, :scoper

      def initialize(scoper, params)
        @fields = scoper
        @params = params
      end

      def call
        filter_and_sort
      end

      private

      def filter_and_sort
        if params[:filter] != ReferenceForm::FieldConstants::FILTER_TYPES[:all]
          @fields = @fields.select { |field| (params[:filter] == ReferenceForm::FieldConstants::FILTER_TYPES[:archived]) ? field.archived? : !field.archived? }
        end
        @fields = map_content_name.sort_by { |form_field| form_field.public_send(ReferenceForm::FieldConstants::SORT_BY_FIELDS[params[:order_by].to_sym].to_sym).downcase }
        @params[:order_type] == ReferenceForm::FieldConstants::SORT_BY_DIRECTIONS[:desc] && @fields = @fields.reverse
        @fields
      end

      def map_content_name
        @fields.each { |field| field.label = field.field_options['content_name'] if field.service_field_type == :custom_static_rich_text }
        @fields
      end
    end
  end
end
