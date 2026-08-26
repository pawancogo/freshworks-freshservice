# frozen_string_literal: true
class Asset::AssetSearchWithFilter

  SEARCH_CONTEXT = 'full_text_search'
  NULL_TO_ZERO_INDEXED_FIELDS = %w(location_id department_id user_id agent_id)
  PERMITTED_OPTIONS = [:page, :include, :trashed, :uuid, :per_page, :sort_by, :sort_direction, :with_total_entries, :fallback, :channel_api]

  private_class_method :new

  def self.search(search_arg)
    search_obj = new
    search_obj.search(search_arg)
  end

  def self.filter(filter_arg)
    filter_obj = new
    filter_obj.filter(filter_arg)
  end

  def self.query_hash(query_hash)
    new.query(query_hash)
  end

  def search(search_arg)
    @search_query = sanitize_query('search', search_arg)
    self
  end

  def filter(filter_arg)
    @filter_query = sanitize_query('filter', filter_arg)
    self
  end

  def query(query_hash_arg)
    @query_hash = query_hash_arg
    self
  end

  def results(options)
    options = options.slice(*PERMITTED_OPTIONS)
    payload = build_query_hash(options)
    search_obj = Search::V2::QueryHandler.new(payload)
    options[:with_total_entries] ? [search_obj.query_results, search_obj.total_entries] : search_obj.query_results
  end

  private

  attr_reader :search_query, :filter_query, :query_hash

  def sanitize_query(query_type, query)
    if query_type == 'search'
      query = query[1..-2] # search query will be enclosed in double quotes.
      sanitized_query = query.split(':').map(&:strip).join(':').prepend('~')
    elsif query_type == 'filter'
      sanitized_query = query.gsub(/(?<=#{NULL_TO_ZERO_INDEXED_FIELDS.join('|')})\s*:\s*null/i, ':0') # null is indexed to 0 in search side for the fields in NULL_TO_ZERO_INDEXED_FIELDS.
      sanitized_query.gsub!(/.not_analyzed/, '') # .not_analyzed is appended to state_name from the transformation part in gem.
    end
    sanitized_query
  end

  def build_query_hash(options)
    es_params = contruct_es_params(options)
    es_model_hash = Asset::AssetConstants::ASSET_ASSOCIATIONS
    es_model_hash['configitem'][:associations] = options[:include].eql?('type_fields') ? Asset::AssetConstants::TYPE_FIELDS_PRELOAD : []
    {
      account_id:     Account.current.id,
      context:        SEARCH_CONTEXT,
      exact_match:    false,
      es_models:      es_model_hash,
      current_page:   options[:page],
      offset:         es_params[:offset],
      types:          ['configitem'],
      es_params:      es_params,
      fallback:       options[:fallback]
    }
  end

  def contruct_es_params(options)
    per_page = options[:per_page]
    sort_by = options[:sort_by].presence || Asset::AssetConstants::DEFAULT_ORDER_BY
    sort_direction = options[:sort_direction].presence || Asset::AssetConstants::DEFAULT_ORDER_TYPE
    page = options[:page]
    es_params = {
      search_term:    '',
      account_id:     Account.current.id,
      request_id:     options[:uuid],
      size:           per_page,
      offset:         per_page * (page - 1),
      from:           per_page * (page - 1),
      sort_by:        sort_by,
      sort_direction: sort_direction
    }
    es_params[:freshquery] = build_freshquery(options)
    es_params
  end

  def build_freshquery(options)
    user = User.current
    is_trashed = options[:trashed]&.to_bool || false
    trashed_query = Search::Utils.build_freshquery({deleted: is_trashed, disabled: is_trashed}, is_trashed ? 'OR' : 'AND')

    if options[:channel_api].present?
      permission_query = nil
      trashed_query = nil unless is_trashed
    # We're excluding workspace_id query construction for query_hash as it's already handled in ServiceFilterHelper
    elsif !query_hash&.include?('workspace_id')
      fq = Workspace::PermissibleQuery::AssetsGlobalSearch.build(user).to_s
      permission_query = fq if fq.present?
    else
      if user.agent&.group_assets_permission
        permission_query = Search::Utils.build_freshquery({"group_id": user.privileged_groups(:view_ci), "agent_id": user.id})
      elsif user.agent&.assigned_assets_permission
        permission_query = Search::Utils.build_freshquery({"agent_id": user.id})
      end
    end

    fresh_query = [search_query, filter_query, query_hash, trashed_query, permission_query].compact
    fresh_query.each_with_index do | query, i|
      fresh_query[i] = "( #{query} )" if i > 0
    end
    fresh_query.join(' AND ')
  end
end
