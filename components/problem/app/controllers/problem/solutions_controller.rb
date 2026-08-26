# frozen_string_literal: true
module Problem
  class SolutionsController < Problem::ApplicationController
    include Itil::ApiSolutionsConcern
    include Itil::ApiChildObjectHelper
    include Problem::SolutionConstants

    skip_before_action :load_object, :after_load_object, only: [:update, :search_solution]
    before_action :load_parent_meta, :load_parent_object, :check_privilege, only: [:index, :update, :search_solution]
    before_action :validate_filter_params, only: :index
    before_action :validate_params, only: [:update, :search_solution]
    before_action :delegator_validation, only: :update

    def index
      super
      render_view(blueprint, articles, :ok, { view: :private_problem_association, root: :articles })
    end

    def update
      type.eql?(LINK) ? link_solution : unlink_solution
    end

    private

    def load_objects
      @items = scoper.includes(article: [:attachments, :cloud_files])
    end

    def scoper
      @parent.problem_articles
    end

    def articles
      @items.map(&:article)
    end

    def link_solution
      scoper.create(article_id: @solution_delegator.article.id)
      render_view(blueprint, @solution_delegator.article, :ok, { view: :private_problem_association, root: :article })
    end

    def unlink_solution
      @solution_delegator.problem_article.destroy
      head :ok
    end

    def validate_filter_params(additional_fields = [@parent_attr.to_s, 'type'])
      super
    end

    def validate_params
      validatable_params = update? ? params[cname] : params
      update? ? validatable_params.permit(*TYPE).require(*TYPE) :
        validatable_params.permit(*SEARCH_PARAMS, @parent_attr.to_s).require(*ARTICLE_TYPE)
      solution_validation(validatable_params)
    end

    def solution_validation(options)
      solution_val = Problem::SolutionValidation.new(options, nil, true)
      render_custom_errors(solution_val, true) unless solution_val.valid?(action)
    end

    def delegator_validation
      @solution_delegator = Problem::SolutionDelegator.new(@parent, {
        type: type,
        article_id: params[:id]
      })
      render_errors(@solution_delegator.errors, @solution_delegator.error_options) and return unless @solution_delegator.valid?
    end

    def allowed_to_access?
      return super unless update? && type.eql?(LINK)
      # Agent should have solution view privilege for attaching an article to problem
      super && current_user.privilege?(:view_solutions)
    end

    def support_language_filter?
      current_account.kbase_multilingual_enabled? && current_account.supported_languages.present?
    end

    def initialize_search_parameters
      super
      @klasses            = ['Solution::Article']
      @search_context     = :solutions_global_search
      @suggest            = true
      @no_render          = true
    end

    def construct_es_params
      super.tap do |es_params|
        es_params[:size] = @size
        es_params[:from] = @offset
        es_params.merge!(solution_article_es_params)
        merge_article_type_fq(es_params, params[:article_type])
        es_params
      end
    end

    def blueprint
      Solution::ArticleBlueprint
    end

    def type
      params[cname][:type]
    end

    def feature_name
      :itil_modules
    end
  end
end
