# frozen_string_literal: true
module React
  module Constants
    include React::PathConstants

    URL_MAPPER = {
      %r{^/b/(?:ws/[0-9]+/)?admin/} => :admin,
      %r{^/b/ai-studio} => :ai_agents,
      %r{^/b/documents} => :documents,
      %r{^/b/} => :react
    }.freeze

    # reverse mapping to get url from module name
    MODULE_URL_MAP = URL_MAPPER.invert.freeze

    # Parent route name should be declare with index('_routeName_.index').
    ROUTES = {
      # reference to adding new react routes, given below
      # 'react_home': { name: 'tickets/list' }
      'timesheets': { name: 'time-sheets' },
      'documents': { name: 'documents' },
      'checklist_templates': { name: 'admin/checklist/list' },
      'change_risk_policy': { name: 'admin/change-risk-policies' },
      'knowledge_base_settings': { name: 'admin/knowledge-base' },
      'ai_agents': { name: 'ai-studio' }
    }

    URL_PATH_CHECKER_FOR_FULL_PAGE = []
    ESM_LOCAL_MODULES = []
    ESM_LOCAL_MODULES_WITH_BO = []
    WS_URL_SUPPORTED_MODULES = %w(shared-fields status-pages alert-field-manager change-risk-policies xla-policies).freeze
  end
end
