# frozen_string_literal: true
module Itil
  class RequestTransformer < Blueprinter::Transformer
    def transform(result_hash, object, options = {})
      obj = object.requestable if object.is_a?(Cmdb::Request)
      result_hash.tap { |result_hash| result_hash["#{obj.class.name.demodulize.downcase}_id"] = obj.display_id }
    end
  end
end
