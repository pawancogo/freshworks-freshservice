# frozen_string_literal: true
module ServiceBot
  module Msteams
    class TenantBlueprint < ApplicationBlueprint
      view :tenant do
        field :remote_integratable_id, name: :id
      end

      view :app_configs do
        include_view :tenant
        fields :auth_required, :msteams_rsc_supported, :feature_configs
      end
    end
  end
end
