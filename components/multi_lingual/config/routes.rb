# frozen_string_literal: true

MultiLingual::Engine.routes.draw do

  multi_lingual_routes = proc do
    # resources :multi_linguals
  end

  manage_translation_privte_routes = proc do
    resources :manage_translations, path: '/:module/manage-translations', controller: 'manage_translations', only: [] do
      collection do
        get 'languages'
        post 'download-master'
        post ':language/download', action: :download
        post ':language/upload', action: :upload
        delete ':language', action: :delete
      end
    end
  end

  private_routes_for(manage_translation_privte_routes, scope: '/ws/:workspace_id')

  public_routes_for(multi_lingual_routes, {
    scope: '/multi_linguals'
  })
  private_routes_for(multi_lingual_routes, {
    scope: '/multi_linguals'
  })

end
