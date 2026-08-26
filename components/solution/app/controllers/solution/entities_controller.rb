# frozen_string_literal: true
module Solution
  class EntitiesController < Solution::ApplicationController
    include Solution::EntitiesCounts
    include Solution::SoftDeleteFilter
    skip_before_action :validate_filter_params, :load_object, only: [:index]
    before_action :check_feature, :check_folder_permission
    before_action :validate_index_params, only: [:index]

    def index
      render_data({entity: entities_json, meta: meta})
    end

    private

    def check_folder_permission
      return if folder
      render_request_error(:folder_access_denied, 403, user_id: current_user.id, folder_id: params[:folder_id])
    end

    def validate_index_params
      filter = Solution::EntitiesValidation.new(params, nil, true)
      render_errors(filter.errors, filter.error_options) unless filter.valid?(action)
    end

    def articles
      @_articles ||= apply_deleted_filter(folder.articles)
    end

    def ordered_articles
      @_ordered_articles ||= ::Articles::OrderBy.new(articles: articles, params: params)
    end

    def folder
      @_folder ||= begin
        if Solution::SoftDeleteFilter.trash_view?(params)
          # For trash view, just check if folder exists in account (no visibility check needed)
          current_account.folders.with_deleted.find_by(id: params[:folder_id])
        else
          # For normal view, check visibility and managing access
          Solution::Folder.all_visible_and_managing_folders(current_account).find_by(id: params[:folder_id])
        end
      end
    end

    def entities_json
      folder_entities.call.each_with_object([]) do |entity, output|
        hash = {type: (entity.is_a?(Solution::Folder) ? 'folder' : 'article')}
        hash.merge!(entity.as_blueprint(view: :folders_entities, subfolder_counts: subfolder_counts_for_folders, article_counts: article_counts_for_folders))
        output.push(hash)
      end
    end

    def subfolder_counts_for_folders
      @subfolder_counts_for_folders ||= subfolder_counts(entities_folder_ids)
    end

    def article_counts_for_folders
      @article_counts_for_folders ||= article_counts(entities_folder_ids)
    end

    def entities_folder_ids
      @entities_folder_ids ||= params[:sort_by] ? folder_entities.bottom_scope_paginated.ids : folder_entities.top_scope_paginated.ids
    end

    def managed_by
      return if params[:filter].in?(%w[assigned_approvals insights])
      if check_published_and_delete_privilege?
        articles.map(&:id)
      else
        article_ids = []
        can_manage_folder_ids = current_account.folders.all_managing_folders(current_account).ids
        ordered_articles.call.each do |article|
          article_ids << article.id if can_manage_folder_ids.include?(article.folder_id)
        end
        article_ids
      end
    end

    def check_published_and_delete_privilege?
      current_user.agent.all_solutions_permission(:publish_solution) || current_user.agent.all_solutions_permission(:delete_solution)
    end

    def meta
      folder_entities.meta.merge(
        articles_count: articles.count,
        folders_count: folder_children.count,
        managed_by: managed_by
      )
    end

    def folder_entities
      @_folders_articles_combined ||= HybridPaginator.new(
        top_scope: top_scope_for_pagination,
        bottom_scope: bottom_scope_for_pagination,
        per_page: params[:per_page],
        page: params[:page])
    end

    def folder_children
      @_folder_children ||= apply_deleted_filter(folder.children).order(:position)
    end

    def top_scope_for_pagination
      if params[:sort_by]
        ordered_articles.call
      else
        folder_children
      end
    end

    def bottom_scope_for_pagination
      if params[:sort_by]
        folder_children
      else
        ordered_articles.call
      end
    end

    def check_feature
      return if current_account.solution_folder_hierarchy_allowed?
      render_base_error(:require_feature, :forbidden, feature: :folder_hierarchy)
    end
  end
end
