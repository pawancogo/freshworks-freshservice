# frozen_string_literal: true

Solution::Engine.routes.draw do

  solution_routes = proc do
    resources :categories, except: [:new, :edit], controller: 'solution/categories_v2', constraints: { id: /\d+/ } do
      member do
        delete :permanent_delete, path: 'delete_forever'
        put :restore, path: 'restore'
      end
    end
    resources :folders, except: [:new, :edit], controller: 'solution/folders_v2', constraints: { id: /\d+/ } do
      member do
        get :parent_path, path: 'parent-path'
        get :sub_folders, path: 'sub-folders'
        delete :permanent_delete, path: 'delete_forever'
        put :restore, path: 'restore'
      end
    end

    resources :articles, except: [:new, :edit], controller: 'solution/articles_v2', constraints: { id: /\d+/ } do
      member do
        put :send_for_approval
        put :outdate_child_articles
        delete :permanent_delete, path: 'delete_forever'
        put :restore, path: 'restore'
      end
      collection do
        get :search
        get :filter
      end
    end

    resources :article_templates, path: 'article-templates', only: [:index, :show, :create, :update, :destroy], controller: 'solution/article_templates' do
      collection do
        get :search
        delete :bulk_delete, path: 'bulk-delete'
      end
    end
  end

  solution_channel_routes = proc do
    resources :channel_categories, only: [:index, :show], controller: 'solution/channel_categories', constraints: { id: /\d+/ }
    resources :channel_folders, only: [:index, :show], controller: 'solution/channel_folders', constraints: { id: /\d+/ }
    resources :channel_articles, only: [:index, :show], controller: 'solution/channel_articles', constraints: { id: /\d+/ }
  end

  private_solution_routes = proc do
    # required CRUD is defined above. This is to enclose private-only routes for ember
    resources :articles, only: [], controller: 'solution/articles_v2', constraints: { id: /\d+/} do
      member do
        put :reset_ratings
        put :increment_insert_count
      end
      collection do
        patch :reorder
        put :bulk_update_author, action: 'bulk_update_user_id'
        put :bulk_update_status
        put :bulk_update_folder, action: 'bulk_update_folder_id'
        post :clone
        delete :bulk_delete
        put :bulk_restore, path: 'bulk_restore'
        post :generate
        get :meta
      end
      resources :approvals, only: [:update], controller: 'solution/approvals', constraints: { id: /\d+/ } do
        member do
          patch :approve_and_publish
        end
      end
      resources :versions, only: [:index], controller: 'solution/article_versions'
    end
    scope :articles do
      resources :versions, only: [:show, :update], controller: 'solution/article_versions', constraints: { id: /\d+/ } do
        member do
          post :restore
        end
      end
    end
    resources :entities, only: [:index], controller: 'solution/entities'
    resources :folders, only: [], controller: 'solution/folders_v2', constraints: { id: /\d+/ } do
      collection do
        put :reorder
        get :autocomplete
        get :meta
      end
    end
    resources :categories, only: [], controller: 'solution/categories_v2', constraints: { id: /\d+/ } do
      collection do
        put :reorder, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm)
      end
    end

    get 'trash/meta', to: 'solution/trash#meta', as: 'trash_meta'
    resources :inline_images, only: :create, controller: 'solution/inline_images'

    resources :cues, path: 'kbase_insights/cues', controller: 'solution/cues', only: [:show] do
      collection do
        get :suggested
        get :assigned
        get :search_articles
      end
      member do
        post :feedback
        post :assign
      end
    end

    resources :article_templates, path: 'article-templates', only: [:index, :show, :create, :update, :destroy], controller: 'solution/article_templates' do
      collection do
        get :search
        delete :bulk_delete, path: 'bulk-delete'
      end
    end
  end

  solution_config_routes = proc do
    post 'configs', to: 'solution/configs#update'
    get 'configs', to: 'solution/configs#index'
  end

  public_routes_for(solution_routes, {
    scope: '/solutions'
  })
  private_routes_for(solution_routes, {
    scope: '/solutions'
  })

  private_routes_for(private_solution_routes, {
    scope: '/solutions'
  })

  private_routes_for(solution_config_routes, {
    scope: '/solution'
  })

  private_routes_for(solution_channel_routes, {
    scope: "/solutions"
  })

end
