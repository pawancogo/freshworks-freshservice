# frozen_string_literal: true
class Solution::KnowledgeCues::FieldTransformer < Blueprinter::Transformer
  def transform(result_hash, object, options = {})
    result_hash.merge!(object.trending)
  end
end
