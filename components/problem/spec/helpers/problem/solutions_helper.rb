# frozen_string_literal: true
module Problem
  module SolutionsHelper
    def update_params(action = 'link')
      { type: action }
    end

    def invalid_update_param(action = 'link')
      { type: action, attachments: 'test' }
    end

    def cntr_params(problem, article)
      { problem_id: problem.display_id, id: article.id, type: 'itil_problems' }
    end

    def invalid_cntr_params
      { problem_id: problem.display_id, id: 'problem_cause_invalid', type: 'itil_problems' }
    end

    def index_cntr_params(obj, type = 'itil_problems')
      { type: type, problem_id: obj.display_id }
    end

    def invalid_index_cntr_params(obj = problem, type = 'itil_problems')
      { type: type, problem_id: obj.display_id, test: '1' }
    end

    def def_ws_params(obj, art_type, ws_id = 1)
      default_search_cntr_params(obj, art_type).merge!(workspace_id: ws_id)
    end

    def ws_params(obj, ws_id = 1)
      search_cntr_params(obj).merge!(workspace_id: ws_id)
    end

    def def_lang_params(obj, art_type, lang_key = 'fr')
      default_search_cntr_params(obj, art_type).merge!(language: lang_key)
    end

    def lang_params(obj, lang_key = 'fr')
      search_cntr_params(obj).merge!(language: lang_key)
    end

    def search_cntr_params(obj, search_key = 'test', art_type = 1, type = 'itil_problems')
      { type: type, problem_id: obj.display_id, search_key: search_key, article_type: art_type }
    end

    def default_search_cntr_params(obj, art_type = 1, type = 'itil_problems')
      { type: type, problem_id: obj.display_id, article_type: art_type }
    end

    def invalid_search_params(obj, type = 'itil_problems')
      { type: type, problem_id: obj.display_id }
    end

    def invalid_search_param(obj, type = 'itil_problems')
      { type: type, problem_id: obj.display_id, test: 'test' }
    end

    def itil_feature_error
      'The Itil Modules feature(s) is/are not supported in your plan. Please upgrade your account to use it.'
    end

    def json_resp(item = nil, view = :private_problem_association, root = :articles)
      Solution::ArticleBlueprint.render_as_json(item, view: view, root: root)
    end
  end
end
