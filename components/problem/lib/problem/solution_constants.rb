# frozen_string_literal: true
module Problem
  module SolutionConstants
    TYPE = %w(type)
    LINK = 'link'
    UNLINK = 'unlink'
    TYPES =  [UNLINK, LINK].freeze
    ARTICLE_TYPE = %w(article_type)
    SEARCH_PARAMS = ApiConstants::DEFAULT_PARAMS | TYPE | ARTICLE_TYPE | %w(search_key workspace_id language)
    SEARCH_TERM_MIN_LENGTH = 2
  end
end
