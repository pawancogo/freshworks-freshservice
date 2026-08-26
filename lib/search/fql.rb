# frozen_string_literal: false
class Search::Fql
  # FQL.new(:agent_id, 1).or('-group_id', 1).and(:requester_id, 1).to_s
  # ((FQL.new(:agent_id, 1) | FQL.new('-group_id', 1)) & FQL.new(:requester_id, 1)).to_s

  attr_accessor :query

  AND_OPERATOR = ' AND '
  OR_OPERATOR = ' OR '

  def initialize(key, value)
    @query = ''
    append_param(key, value) if key && value
  end

  def query=(constructed_fql)
    # This is used to replace existing FQL param with a constructed fql query
    # Before using this please ensure that the passed constructed_fql is constructed in the required FQL format
    @query = constructed_fql
  end

  def to_s
    @query
  end

  def or(key, value)
    append_param(key, value, OR_OPERATOR)
    self
  end

  def or_query(partial_query)
    append_query(partial_query, OR_OPERATOR)
    self
  end

  def and(key, value)
    append_param(key, value, AND_OPERATOR)
    self
  end

  def f_or(fql)
    append_fql(fql, OR_OPERATOR)
    self
  end

  def f_and(fql)
    append_fql(fql, AND_OPERATOR)
    self
  end

  def parenthesize
    @query.prepend('(').concat(')')
    self
  end

  class << self
    # Escape single quotes in a search term for use inside FQL single-quoted strings.
    # FQL represents a literal quote (') as backslash-quote (\').
    def escape_term(term)
      term.to_s.gsub("'", "\\\\'")
    end

    # create fql instance using a freshquery string
    def create_from_query(query)
      fql = new('', '')
      fql.query = +(query.to_s)
      fql
    end

    def workspace_ids_restricted_to_current_portal(workspace_ids)
      WorkspaceStrategies::Helpers::Portal.fetch('restrict_workspace_ids_to_portal', workspace_ids)
    end

    def with_non_arch_ws_cond(fquery, restrict_to_portal: false)
      workspace_ids = Workspace.fetch_accessible_workspace_ids(true)
      workspace_ids = workspace_ids_restricted_to_current_portal(workspace_ids) if restrict_to_portal
      ws_fql = Search::Fql.new('workspace_id', workspace_ids)
      fquery.present? ? Search::Fql.create_from_query(fquery).parenthesize.f_and(ws_fql).to_s : ws_fql.to_s
    end
  end

  private

  def append_param(key, value, operator = nil)
    if @query.present?
      @query << "#{operator}#{key}:#{Array.wrap(value).join(',')}" if value.present?
    else
      @query << "#{key}:#{Array.wrap(value).join(',')}" if value.present?
    end
  end

  def append_query(partial_query, operator)
    if @query.present?
      @query = "(#{@query}) #{operator} (#{partial_query})"
    else
      @query = partial_query
    end
  end

  def append_fql(fql, operator)
    @query.concat(operator).concat(fql.to_s)
  end
end
