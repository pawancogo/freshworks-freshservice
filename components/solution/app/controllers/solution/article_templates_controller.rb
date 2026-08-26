# frozen_string_literal: true
module Solution
  class ArticleTemplatesController < Solution::ApplicationController
    skip_before_action :validate_filter_params, :load_object, :build_object
    before_action :validate_params, only: [:create, :update, :index, :search]

    ARTICLE_TEMPLATE_PERMITTED_FIELDS = %w(title description content).freeze

    def create
      if new_template.save
        render_data(new_template.as_blueprint(options))
      else
        render_errors(new_template.errors)
      end
    end

    def show
      render_data(article_template.as_blueprint(options))
    end

    def update
      if article_template.update(template_params)
        render_data(article_template.as_blueprint(options))
      else
        render_errors(article_template.errors)
      end
    end

    def destroy
      article_template.soft_delete
      head :no_content
    end

    def index
      render_data(article_templates_json)
    end

    alias_method :search, :index

    def bulk_delete
      scoper.where(id: ids).update_all(deleted: true, deleted_at: Time.current)
      head :no_content
    end

    private

    def validate_params
      return if validator.valid?(action)
      render_errors(validator.errors)
    end

    def validator
      @_validator ||= begin
        case action
        when :create, :update
          ::Solution::ArticleTemplateValidation.new(template_params)
        when :index, :search
          ::Solution::ArticleTemplatesFilterValidation.new(params)
        end
      end
    end

    def new_template
      @_new_template ||= scoper.new(template_params)
    end

    def article_template
      @_article_template ||= scoper.find(params[:id])
    end

    def scoper
      @_scoper ||= Account.current.solution_article_templates.active
    end

    def ids
      @_ids ||= params[:ids].to_s.split(',')
    end

    def article_templates_json
      Solution::ArticleTemplateBlueprint.render_as_json(sorted_article_templates, options.merge(root: :article_templates, meta: paginated_meta))
    end

    def sorted_article_templates
      @_sorted_article_templates ||= Solution::ArticleTemplateSorter.new(params: params).call.paginate(per_page: per_page, page: page)
    end

    def paginated_meta
      PaginationBlueprint.support(collection: sorted_article_templates)
    end

    def template_params
      @_template_params ||= params[cname].permit(ARTICLE_TEMPLATE_PERMITTED_FIELDS)
    end

    def usage_count_map
      @_usage_count_map ||= Account.current.solution_article_templates.active.with_usage_count.count('solution_articles.id')
    end

    def options
      { view: :show, root: :article_template, usage_count_map: usage_count_map }
    end
  end
end
