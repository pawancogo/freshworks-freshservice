# frozen_string_literal: true
module Sandbox
  module Transformer
    class DocumentTemplateTransformer
      def transform_data(hash_data, import_mapper_info)
        hash_data[:state] = DocumentTemplate.states[hash_data[:state].to_s] if hash_data[:state].present?
        hash_data[:configs] = hash_data[:configs].to_json if hash_data[:configs].present?
      end
    end
  end
end
