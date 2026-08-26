# frozen_string_literal: true
module Search
  module AlertConcern
    private

    def alerts_es_params
      search_term = (params[:term] || '')
      exact_match = SearchUtil.es_exact_match?(search_term)
      Hash.new.tap do |hsh|
        hsh[:search_term] = Search::Utils.extract_term(search_term, exact_match) if search_term
        hsh[:account_id] = Account.current.id
        hsh[:size]  = @size
        hsh[:from]  = @offset
        hsh[:filter] =  if params[:data_hash].present?
          construct_alert_filter_params(JSON.parse(params[:data_hash]))
        else
          format_current_options(@current_options)
        end
        unless params[:search_sort] == 'relevance'
          hsh[:order_by] = params[:search_sort] if params[:search_sort].present?
          hsh[:order_type] = :desc
        end
      end
    end

    def construct_alert_filter_params(parsed_filter_params)
      parsed_filter_params.map do |filter_obj|
        condition, value = filter_obj.flatten
        value = construct_workspace_value(condition, value)
        { 'condition' => condition, 'operator' => 'is_in', 'value' => value }
      end.to_json
    end

    def format_current_options(options)
      options.map do |condition, value|
        value = construct_workspace_value(condition, value)
        { 'condition' => condition, 'operator' => 'is_in', 'value' => value }
      end.to_json
    end

    def construct_workspace_value(condition, value)
      if condition == 'workspace_id' && value == '1'
        User.current.user_workspace_display_ids_for_privileges([:view_alerts])
      elsif condition == 'workspace_id'
        value.split(',').map(&:to_i)
      else
        value.split(',')
      end
    end
  end
end
