# frozen_string_literal: true
class Asset::RelationshipCentralAssociationTransformer < Blueprinter::Transformer
  def transform(result_hash, obj, options = {})
    result_hash[:primary].merge!(_model: obj.primary_type.underscore.gsub('/', '_'))
    result_hash[:secondary].merge!(_model: obj.secondary_type.underscore.gsub('/', '_'))
    result_hash
  end
end
