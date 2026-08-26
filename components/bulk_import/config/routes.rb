# frozen_string_literal: true

BulkImport::Engine.routes.draw do

  bulk_import_routes = proc do
    scope '/:entity_type' do
      post 'bulk', to: 'bulk_import_job#bulk', constraints: { entity_type: /tickets|notes|requesters|agents/ }
      get 'bulk/:job_id', to: 'bulk_import_job#bulk_job_status', constraints: { entity_type: /tickets|notes|requesters|agents/ }
    end
  end

  public_routes_for(bulk_import_routes)

end
