# frozen_string_literal: true

class Support::V2::Solutions::FoldersController < Support::V2::BaseController
  include Solution::EntitiesCounts
  PER_PAGE = 10
  MAX_OTHER_FOLDERS_LIMIT = 30
  before_action :check_permission, only: [:show, :parent_path]
  around_replica_for(actions: %i[show parent_path])

  # GET /support/v2/solutions/folders/:id?page=1&per_page=10&exclude=other-folders
  def show
    render_response(payload: folder_json.merge(additional_meta))
  end

  def parent_path
    render json: { folders: ancestry.as_blueprint(view: :parent_path) }
  end

  private

  def ancestry
    folder.path
  end

  def require_login
    check_portal_scope(:open_solutions)
  end

  def check_permission
    return if folder && accessible_in_portal?(category_id: folder.category_id)
    current_user ? forbidden : store_location_and_unauthorized
  end

  def folder
    @_folder ||= begin
      portal = current_portal if ::Account.current.multiple_portals_itsm_enabled?
      current_account.folders.visible(current_user, portal: portal).from_portal_workspaces.find_by(id: params[:id])
    end
  end

  def articles
    @_articles ||= folder.published_articles.paginate(page_params)
  end

  def folder_json
    if load_entities?
      folder_ids = folder_entities.top_scope_paginated.ids
      folder.as_blueprint(view: :support_folders_articles_show,
        root: :folder,
        entities: Solution::FolderBlueprint.render_as_json(folder_entities.call, view: :support_folders_entities, subfolder_counts: subfolder_counts(folder_ids), article_counts: article_counts(folder_ids)),
        meta: folder_entities.meta)
    else
      folder.as_blueprint(view: :support_show,
        root: :folder,
        articles: articles,
        meta: page_meta(articles))
    end
  end

  def folder_entities
    @_folders_articles_combined ||= HybridPaginator.new(
        top_scope: folder.children.order(:position),
        bottom_scope: folder.published_articles,
        per_page: params[:per_page],
        page: params[:page])
  end

  def additional_meta
    { additional_meta: other_folders_json }
  end

  def other_folders_json
    return [] if params[:exclude].eql?("other-folders")
    other_folders.as_blueprint(view: :support, root: :other_folders)
  end

  # other folders in this category
  def other_folders
    folder.category.folders.visible(current_user, portal: current_portal).from_portal_workspaces.limit(MAX_OTHER_FOLDERS_LIMIT)
  end

  def load_entities?
    (params[:includes].eql?('entities') || request.format.html?) && current_account.solution_folder_hierarchy_allowed?
  end
end
