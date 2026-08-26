# frozen_string_literal: true
module Asset
  class CmdbRequestTransformer < Blueprinter::Transformer
    def transform(result_hash, asset, options = {})
      cmdb_requests = options[:cmdb_requests_item].presence || {}

      cmdb_request = cmdb_requests[asset.id]
      return result_hash unless cmdb_request

      result_hash.merge!(Asset::CmdbRequestsBlueprint.render_as_hash(cmdb_request, view: :cmdb_request))
    end
  end
end
