module Cmdb::LocationsImportHelper
  include Cmdb::CmdbHelper
  include Cmdb::ImportHelper

  def get_location_fields
    default_location_fields = @default_fields.map { |e| (I18n.t("cmdb.location.#{e}")).downcase.strip }
    raw default_location_fields.to_json
  end
end
