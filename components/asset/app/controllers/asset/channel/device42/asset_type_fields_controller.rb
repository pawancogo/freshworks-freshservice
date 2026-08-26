# frozen_string_literal: true
module Asset
  module Channel
    module Device42
      class AssetTypeFieldsController < Asset::AssetTypeFieldsController
        include CommonConcern

        def fields
          fields = default_fields_hash(@asset_type).concat(custom_type_fields)
          fields.first[:fields] << Cmdb::CmdbConstants::DEVICE42_ID_FIELD
          @response_data = { asset_type_fields: fields }
          render '/response'
        end
      end
    end
  end
end
