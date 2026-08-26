# frozen_string_literal: true
module Asset
  module AssetTypesTestHelper
    def asset_type_index_pattern(asset_types, mkp_source: false)
      asset_type_list = []
      asset_types.each do |asset_type|
        asset_type_list << asset_type_pattern(asset_type, mkp_source: mkp_source)[:asset_type]
      end
      {
        asset_types: asset_type_list
      }
    end

    def asset_type_pattern(asset_type, mkp_source: false)
      pattern = {
        asset_type: {
        id: Integer,
        name: asset_type.label,
        description: asset_type.description,
        parent_asset_type_id: asset_type.parent_ci_type,
        visible: !asset_type.disabled,
        created_at: %r{^\d{4}[- /.](0[1-9]|1[0-2])[- /.](0[1-9]|[12][0-9]|3[01])T\d{2}:\d{2}:\d{2}Z$},
        updated_at: %r{^\d{4}[- /.](0[1-9]|1[0-2])[- /.](0[1-9]|[12][0-9]|3[01])T\d{2}:\d{2}:\d{2}Z$}
        }
      }
      pattern[:asset_type][:default_name] = asset_type.name if mkp_source
      pattern
    end

    def asset_type_update_pattern(asset_type, mkp_source: false)
      asset_type.reload
      asset_type_pattern(asset_type, mkp_source: mkp_source)
    end

    def get_sample
      @account.ci_types.sample
    end
  end
end
