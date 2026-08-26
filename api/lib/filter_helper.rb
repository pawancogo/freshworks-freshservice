# frozen_string_literal: true
module FilterHelper
  def es_model_filter(filter_options)
    return scoper.none if filter_options[:es_params].blank? && !@es_params_not_required
    query_handler = Search::V2::QueryHandler.new({
      account_id:   current_account.id,
      context:      filter_options[:context],
      es_models:    filter_options[:es_models],
      current_page: show_page,
      offset:       show_per_page * (show_page.to_i - 1),
      types:        filter_options[:doc_types],
      es_params:    es_params_hash(filter_options),
      fallback:     filter_options[:fallback]
    })
    results = query_handler.query_results

    if filter_options[:with_total_count]
      { results: results, total_count: query_handler.total_entries }
    else
      results
    end
  end

  def es_params_hash(filter_options)
    es_params_hash = {
      search_terms: filter_options[:es_params],
      request_id: UUIDTools::UUID.timestamp_create.hexdigest,
      account_id: current_account.id,
      size: show_per_page,
      offset: show_per_page * (show_page.to_i - 1),
      from: show_per_page * (show_page.to_i - 1)
    }
    es_params_hash[:deleted] = filter_options[:incl_delete] if filter_options[:incl_delete].present?
    es_params_hash[:freshquery] = filter_options[:freshquery] if filter_options[:freshquery].present?
    es_params_hash[:sort_by] = filter_options[:sort_by] if filter_options[:sort_by].present?
    es_params_hash[:sort_direction] = filter_options[:sort_direction] if filter_options[:sort_direction].present?
    es_params_hash[:user_exclude_id] = filter_options[:user_exclude_id] if filter_options.key?(:user_exclude_id)
    es_params_hash[:search_term] = filter_options[:search_term] if filter_options[:search_term].present?
    es_params_hash
  end

  def show_page
    params[:page] ? params[:page].to_i : ApiSearchConstants::DEFAULT_PAGE
  end

  def show_per_page
    params[:per_page] ? params[:per_page].to_i : ApiSearchConstants::MAX_ITEMS_PER_PAGE
  end

  def db_filter_validation(fq_name, db_params)
    Freshquery::Runner.instance.validate_and_transform_es_query(fq_name, db_params.to_json)
  end

  def db_model_filter(filter_params)
    results = build_scoped_results(filter_params)
    results = results.where(filter_params[:query_str]).preload(filter_params[:preloader]).order(filter_params[:order_by])&.uniq
    if filter_params[:with_total_count]
      { results: paginate_items(results), total_count: results.size }
    else
      paginate_items(results)
    end

  end

  def build_scoped_results(filter_params)
    return scoper unless filter_params.key?(:scoper_join)

    joins = filter_params[:scoper_join]
    if joins.is_a?(Array)
      apply_multiple_joins(joins)
    else
      scoper.joins(joins)
    end
  end

  def apply_multiple_joins(joins)
    scoper.joins(*joins)
  end

  def service_status
    @service_errors = 'Search service is not avalable now. Try after sometime!'
    scoper.none
  end

  def encode_fql_query_param
    @query.gsub!(/:[\s]*''/, ":'%20'")
  end

  def encode_single_quote
    @query.split(/[\s]+(AND|OR)[\s]+/i).each do |tok|
      next unless tok.include? ':'
      tok.split(':').each do |tval|
        next unless tval.start_with?("'")
        val = tval[1..(tval.rindex(/'/) - 1)]
        next unless val.include? "'"
        sval = val.gsub(/'/, '%27')
        @query.gsub!(val, sval)
        @single_quote[sval] = val
      end
    end
  end

  def encode_quote_for_fs_query(value)
    return value unless value.start_with?("'")
    val = value[1..(value.rindex(/'/) - 1)]
    return value unless (val.include? "'") || (val.include? '"')
    sval = val.gsub(/'/, "\\\\'")
    sval = sval.gsub(/"/, '\\\\"')
    return "'#{sval}'"
  end

  def decode_fql_query_param(rquery)
    # This method is to decode fql query that around the " "(double inverted comma)
    rquery = decode_single_quote(rquery)
    rquery.gsub!(/:\[\"%20\"\]/, ':[""]')
    rquery
  end

  def decode_single_quote(rquery)
    @single_quote.each do |key, val|
      rquery.gsub!(/\"#{key}\"/, "\"#{val}\"")
    end
    rquery
  end

  def decode_fql_query_param_string(rquery, match_partial_string = false)
    # This method is to decode fql query that around the ' '(double inverted comma)
    @single_quote.each do |key, val|
      rval = val.gsub(/'/, "\\\\\\\\'")
      if match_partial_string # for old arch DropDown values
        rquery.gsub!("#{key}", "#{rval}")
      else
        rquery.gsub!(/\'#{Regexp.escape(key)}\'/, "\'#{rval}\'")
      end
    end
    rquery.gsub!(/:\[\"%20\"\]/, ':[""]')
    rquery
  end

  def decode_db_query_param(dquery, squote_hash)
    dquery = decode_db_single_quote(dquery, squote_hash)
    dquery.gsub!(/:\s*null/, ' is null')
    dquery.gsub!(/:\s*'%20'/, ':\'\'')
    dquery.gsub!(/:\s*>/, '>')
    dquery.gsub!(/:\s*</, '<')
    dquery.gsub!(':', '=')
    dquery
  end

  def decode_db_single_quote(dquery, squote_hash)
    squote_hash.each do |key, val|
      dquery["'#{key}'"] = ActiveRecord::Base.connection.quote(val)
    end
    dquery
  end

  def combine_ws_id_with_query(query, ws_id)
    return "workspace_id:#{ws_id}" if query.blank?
    "#{query} AND workspace_id:#{ws_id}"
  end

  def build_search_term_query(search_term, searchable_fields)
    sanitized_term = ActiveRecord::Base.connection.quote("%#{search_term}%")
    conditions = searchable_fields.map { |field| "#{field} LIKE #{sanitized_term}" }
    "(#{conditions.join(' OR ')})"
  end

  def combine_queries(existing_query, search_query)
    return search_query if existing_query.blank? || existing_query.strip.empty?

    if existing_query.strip.start_with?('(') && existing_query.strip.end_with?(')')
      "#{existing_query} AND #{search_query}"
    else
      "(#{existing_query}) AND #{search_query}"
    end
  end

  def json_query_format?
    params[:query].start_with?("[") && params[:query].end_with?("]")
  end

  def transform_json_query_to_es_format(json_string, join_operator = "AND")
    filters = JSON.parse(json_string)

    query_parts = filters.filter_map do |filter|
      field = filter["condition"]
      values = filter["value"]
      operator = filter["operator"]

      case operator
      when "is_in"
        values_list = values.map { |v| "#{field}:#{v}" }
        (values_list.size == 1) ? values_list.first : "(#{values_list.join(' OR ')})"
      else
        Rails.logger.warn "Unsupported operator: #{operator}"
        nil
      end
    end

    query_parts.join(" #{join_operator} ")
  end

  def department_and_case?(query)
    (query.scan(/(?=department_id\s*)/).count > 1) && (query.scan(/(?=\sand\s)/i).count > 0)
  end

  def dropdown_errors(msg)
    msg.map { |val| val.to_s.include?('It should be one of these values:') ? 'It should be one of the choice value.' : val }
  end

  class <<  self
    def escape_single_quote(value)
      value.gsub(/'/, '%27')
    end

    def unescape_single_quote(value)
      (value =~ /%27/) ? value.gsub!(/%27/, "'") : value
    end
  end
end
