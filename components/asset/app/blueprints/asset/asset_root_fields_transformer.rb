# frozen_string_literal: true
module Asset
  class AssetRootFieldsTransformer < Blueprinter::Transformer
    def transform(result_hash, object, options = {})
      fields = Asset::FieldsWrapper.new.api_fields
      response = Asset::Services::AssetData.new({asset: object, fields: fields, source: 'api', association: options[:association]}).call
      response['author_type'] = Cmdb::CmdbHelper::AUTHORS_LABEL[object.author_type] # adding author_type to support backward compatibility
      response['id'] = object.id
      response['display_id'] = object.display_id
      response['device42_id'] = object.device42_id if RequestStore.read(:channel_api)
      response['workspace_id'] = object.workspace_id if RequestStore.read(:channel_api)
      result_hash.merge!(response)
    end
  end
end
