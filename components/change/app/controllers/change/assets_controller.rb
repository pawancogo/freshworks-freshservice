# frozen_string_literal: true
module Change
  class AssetsController < Change::ApplicationController
    include Itil::AssetsConcern

    def detach
      @itil_assets_delegator.cmdb_request.impact_analysis = true
      super
    end

    private

    def rook_key
      return :associated_impacted_services if filter_impacted_services?
      super
    end

    def view_name
      return :associated_impacted_services if filter_impacted_services?
      super
    end
  end
end
