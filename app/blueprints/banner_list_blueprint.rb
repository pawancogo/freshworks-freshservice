class BannerListBlueprint < ApplicationBlueprint
  fields  :criticality, :index, :message, :close, :filterParams
  field :copilotLicenseBanner, if: ->(_field_name, obj, _options) { obj.key?(:copilotLicenseBanner) }
end
