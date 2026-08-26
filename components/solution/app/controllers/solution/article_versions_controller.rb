# frozen_string_literal: true
module Solution
  class ArticleVersionsController < Solution::ApplicationController
    skip_before_action :validate_filter_params, :load_object, :load_objects, raise: false

    def index
      render_data(versions_json)
    end

    def show
      render_data(version.as_blueprint)
    end

    def update
      if version.update(permitted_params)
        render_data(version.as_blueprint)
      else
        render_custom_errors(version)
      end
    end

    def restore
      if version.restore
        render_data(version.current.as_blueprint)
      else
        render_custom_errors(version)
      end
    end

    private

    def versions_json
      Solution::ArticleVersionBlueprint.render_as_json(versions, view: :skeleton, root: :article_versions, meta: paginated_meta, published_ids: published_ids)
    end

    def published_ids
      Solution::ArticleVersion.published_ids(versions)
    end

    def version
      @_version ||= params[:version_id] ? scoper.find(params[:version_id]) : current_account.solution_article_versions.find(params[:id])
    end

    def article
      @_article ||= current_account.solution_articles.find(params[:article_id])
    end

    def versions
      @_versions ||= scoper.includes([:created_by, :updated_by]).order(created_at: :desc, id: :desc).paginate(per_page: per_page, page: params[:version_id] ? current_page : page)
    end

    def scoper
      @_scoper ||= params[:article_id] ? article.versions : current_account.solution_article_versions
    end

    def paginated_meta
      PaginationBlueprint.support(collection: versions)
    end

    def permitted_params
      params[cname].permit(:name)
    end

    def current_page
      (scoper.order(created_at: :desc).ids.index(version.id) / per_page ) + 1
    end
  end
end
