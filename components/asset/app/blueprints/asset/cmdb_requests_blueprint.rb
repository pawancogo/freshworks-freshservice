# frozen_string_literal: true
module Asset
  class CmdbRequestsBlueprint < ApplicationBlueprint
    view :cmdb_request do
      fields :quantity
    end
  end
end
