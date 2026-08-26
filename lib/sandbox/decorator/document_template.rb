# frozen_string_literal: true

module Sandbox
  module Decorator
    class DocumentTemplate
      include Sandbox::Constants
      def decorate_data(diff)
        diff[:document_template].each do |operation, file_data|
          return if !operation.in?([OPERATION_MODIFIED, OPERATION_CONFLICT])
          file_data.each do |file_name, model_data|
            next if model_data[:configs].blank?
            diff[:document_template][operation][file_name] = decorate_modified_files(model_data)
          end
        end
      end

      private

      def decorate_modified_files(model_data)
        model_data.delete(:configs)
        model_data[:e_signature_configs] = []
        model_data
      end
    end
  end
end
