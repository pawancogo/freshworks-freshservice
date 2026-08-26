module LookupFields::ActsAs::Datasource
  extend ActiveSupport::Concern

  module ClassMethods
    include LookupFields::Constants

    def acts_as_datasource(args = {})
      cattr_accessor :select_only, :display, :finder, :persona, :es_template, :finder_msp, :es_template_msp, :lookup_joins
      self.select_only = args[:select_only] || [:id, :name]
      self.display = args[:display] || :name
      self.finder = args[:finder] || :name
      self.persona = args[:persona] if args[:persona]
      self.es_template = args[:es_template] if args[:es_template]
      self.finder_msp = args[:finder_msp] if args[:finder_msp]
      self.es_template_msp = args[:es_template_msp] if args[:es_template_msp]
      self.lookup_joins = args[:joins] || nil
    end

    def lookup_choices_for(search_string, conditions, persona, _include_workspace = false)
      search_context = Account.current.msp_ws_multi_select? ? WorkspaceStrategies::Helpers::Lookup.fetch(:search_template, es_template, es_template_msp) : es_template
      (search_context ? lookup_search(search_string, conditions, persona)
      : lookup_clause(conditions, persona).where(" #{fetch_finder_clause(search_string, conditions).join(' or ')} "))&.map do |object|
        result = { id: object.id, value: CGI.unescapeHTML(object.name) }
        result[:workspace_id] = object.try(:workspace_id) if select_only.include?(:workspace_id)
        result
      end
    end

    # method will return workspace hash for single workspace id, array of workspace hashes for array of workspace ids.
    def build_workspace_object(workspace_ids)
      if workspace_ids.is_a?(Integer)
        workspace = Account.current.workspaces_from_cache.find { |w| w.display_id == workspace_ids }
        workspace ? { id: workspace.display_id, name: workspace.name } : {}
      elsif workspace_ids.is_a?(Array)
        Account.current.workspaces_from_cache.filter_map { |w| { id: w.display_id, name: w.name } if workspace_ids.include?(w.display_id) }
      else
        {}
      end
    end

    def validate_lookup_value(id, conditions, persona, column = nil, options = {})
      clause = lookup_clause(conditions, persona, options)
      if id.is_a?(Array)
        values = column.present? ? clause.where(sanitize(["#{column} IN (?)", id])) : clause.where(id: id)
        return (values.length == id.length)
      else
        (column.present? ? clause.where(sanitize(["#{column} = ?", id])) : clause.where(id: id)).first
      end
    end

    def lookup_value(id, persona = nil)
      return unless id.present?
      if id.is_a?Array
        id.delete('-1') # to remove unassigned values sent from ticket list view filter
        lookup_scoper(persona).where(account_id: Account.current.id, id: id).select(select_only).map { |x| [x.id, format_lookup_display(x)] }
      else
        format_lookup_display(lookup_scoper(persona).where(account_id: Account.current.id).select(select_only).find_by(id: id))
      end
    end

    def lookup_value_with_ws(id, persona = nil)
      return if id.blank?
      if id.is_a?(Array)
        id.delete('-1') # to remove unassigned values sent from ticket list view filter.
        select_only = (self.select_only + ['workspace_users.workspace_id']).join(', ') if model_name.name.eql?('User')
        base_query = lookup_scoper(persona).left_joins(lookup_joins).where(account_id: Account.current.id, id: id).select(select_only)
        if Account.current.msp_account_with_client_acl?
          base_query.filter_map { |x| [x.id, format_lookup_display(x), x.try(:workspace_id)] if permissible_workspace_ids.include?(x.try(:workspace_id)) }
        else
          base_query.map { |x| [x.id, format_lookup_display(x), x.try(:workspace_id)] }
        end
      else
        format_lookup_display(lookup_scoper(persona).where(account_id: Account.current.id).select(select_only).find_by(id: id))
      end
    end

    def permissible_workspace_ids
      User.current.user_workspaces(:manage_tickets).map(&:display_id)
    end

    def lookup_data(data, persona = nil)
      lookup_scoper(persona).where(account_id: Account.current.id).find_by(name: data)&.id if data.present?
    end

    def lookup_datasource_objects(id, datasource)
      return [] if id.blank?
      id.reject! { |val| val.to_s.eql?('-1') } if id.is_a?(Array)
      lookup_scoper(datasource).where(account_id: Account.current.id, id: id)
    end

    def supported_filters(persona)
      LookupFields::Constants::DATA_SOURCE_FILTERS[persona] + (LookupFields::Constants::HIDDEN_FILTERS[persona] || [])
    end

    def supported_view_filters(persona, module_name = nil)
      sources = fetch_datasources('data_sources', module_name)
      Hash[sources.map { |i| [i[1], i[2]] }][persona]
    end

    def format_lookup_display(object, options = {})
      object.try(display)
    end

    private

    def translated_key(key)
      I18n.t key
    end

    def lookup_search(search_string, conditions, persona, page = 1, per_page = 30, exact_match = false)
      begin
        freshquery = build_freshquery(conditions, persona)
        es_params = build_es_params(search_string, freshquery, page, per_page)
        type = name.demodulize.downcase
        es_models = build_es_models(type, conditions)
        search_context = Account.current.msp_ws_multi_select? ? WorkspaceStrategies::Helpers::Lookup.fetch(:search_template, es_template, es_template_msp) : es_template
        Search::V2::QueryHandler.new({
          account_id:   Account.current.id,
          context:      search_context,
          exact_match:  exact_match,
          es_models:    es_models,
          current_page: page,
          offset:       per_page * (page.to_i - 1),
          types:        [type],
          es_params:    es_params,
          fallback:     true
        }).query_results
      rescue
        lookup_clause(conditions, persona, { only_active: true }).where(" #{fetch_finder_clause(search_string, conditions).join(' or ')} ")
      end
    end

    def build_freshquery(conditions, persona)
      _filters = supported_filters(persona)
      freshquery = lookup_search_scoper(persona)
      conditions.each do |cond_hash|
        freshquery.unshift("(~name: '#{cond_hash['value']}' OR ~workspace_name: '#{cond_hash['value']}')") if cond_hash['name'].eql?('workspace_name')
        freshquery.unshift("(~name: '#{cond_hash['value']}' OR ~belongs_to_workspace_names: '#{cond_hash['value']}' OR ~emails: '#{cond_hash['value']}' OR ~phone: '#{cond_hash['value']}' OR ~mobile: '#{cond_hash['value']}')") if cond_hash['name'].eql?('belongs_to_workspace_names')

        if _filters.include?(cond_hash['name'].to_sym) || cond_hash['name'].eql?('workspace_id') || cond_hash['name'].eql?('belongs_to_workspace_ids')
          condition_name = condition_name_mappings(:freshquery)[cond_hash['name']] || cond_hash['name']
          case cond_hash['operator']
          when 'is'
            condition_string = " #{condition_name}: #{cond_hash['value'].to_i} "
            cond_hash['name'].eql?('belongs_to_workspace_ids') ? freshquery.push("( #{condition_string} or helpdesk_agent: true )") : freshquery.push(condition_string)
          when 'in'
            # this case is reserved for future when 'in' operator is supported.
            query = []
            cond_hash['value'].each do |value|
              query.push(" #{condition_name}: #{value.to_i} ")
            end
            cond_hash['name'].eql?('belongs_to_workspace_ids') ? freshquery.push("( #{query.join('or')} or helpdesk_agent: true )") : freshquery.push("( #{query.join('or')} )")
          when 'includes_any'
            ids = cond_hash['value'].map(&:to_i).join(',')
            freshquery.push("#{condition_name} IN (#{ids})")
          when 'does_not_include' || 'is_not'
            ids = cond_hash['value'].map(&:to_i).join(',')
            freshquery.push("#{condition_name} NOT IN (#{ids})")
          when 'is_greater_than_or_equal'
            freshquery.push(" #{condition_name}:> #{cond_hash['value'].to_i} ")
          when 'is_less_than_or_equal'
            freshquery.push(" #{condition_name}:< #{cond_hash['value'].to_i} ")
          end
        end
      end
      freshquery.join('and')
    end

    def build_es_params(search_string, freshquery, page = 1, per_page = 30)
      {
        search_term: search_string,
        account_id: Account.current.id,
        size: per_page,
        from: per_page * (page.to_i - 1),
        freshquery: freshquery
      }
    end

    def build_es_models(type, conditions = [])
      { type => { model: name } }
    end

    def lookup_clause(conditions, persona, _ = {})
      where_clause = fetch_where_clause(conditions, persona)
      scope = lookup_scoper(persona).where(account_id: Account.current.id).joins(fetch_join_clause(conditions, persona)).where(where_clause.join(' and '))
      # fetch all agents from users nd client specific contacts from workspace users.
      workspace_condition = conditions.find { |cond| cond['name'] == 'belongs_to_workspace_ids' }
      scope = scope.left_joins(:workspace_users).where("workspace_users.workspace_id IN (?) OR users.helpdesk_agent = true", Array(workspace_condition['value']).map(&:to_i)) if workspace_condition.present?
      # Handle workspace name joins
      workspace_name_keys = %w[workspace_name belongs_to_workspace_names]
      if conditions.any? { |cond| workspace_name_keys.include?(cond['name']) }
        if @table_name != 'users'
          scope = scope.joins(:workspace)
        elsif @table_name == 'users'
          # For users table, join through workspace_users since users don't have direct workspace_id
          scope = scope.joins(:member_workspaces)
        end
      end
      scope.select(select_only)
    end

    def fetch_where_clause(conditions, persona)
      _filters = supported_filters(persona)
      conditions.each_with_object([]) do |cond_hash, where_clause|
        if _filters.include?(cond_hash['name'].to_sym) || cond_hash['name'].eql?('workspace_id')
          condition_name = condition_name_mappings[cond_hash['name']] || cond_hash['name']
          if cond_hash['value'].respond_to?(:to_i) && cond_hash['value'].to_i.eql?(0)
            where_clause.push(sanitize(["#{condition_name} IS NULL"]))
          elsif cond_hash['value'].is_a?(Array)
            where_clause << sanitize(["#{condition_name} IN (?)", cond_hash['value'].map(&:to_i)])
          else
            where_clause.push(sanitize(["#{condition_name} = ?", "#{cond_hash['value'].to_i}"]))
          end
        end
      end
    end

    def fetch_join_clause(conditions, persona)
      _filters = supported_filters(persona)
      conditions.each_with_object([]) do |cond_hash, join_clause|
        table = join_for[cond_hash['name'].to_sym] if _filters.include?(cond_hash['name'].to_sym)
        join_clause.push(table) if table
      end
    end

    def fetch_finder_clause(search_string, conditions = [])
      finder_attributes = Account.current.msp_ws_multi_select? ? WorkspaceStrategies::Helpers::Lookup.fetch(:search_finder, finder, finder_msp) : finder
      if finder_attributes.is_a?(Array)
        finder_attributes.each_with_object([]) do |attribute, finder_clause|
          finder_clause.push(sanitize([" #{attribute} like ? ", "#{search_string}%"]))
        end
      else
        [sanitize([" #{finder_attributes} like ? ", "#{search_string}%"])]
      end
    end

    def sanitize(array)
      ActiveRecord::Base.send(:sanitize_sql_array, array)
    end

    def persona?
      persona.present?
    end

    def lookup_scoper(persona)
      all
    end

    def es_template
      nil
    end

    def lookup_search_scoper(persona)
      []
    end

    def join_for
      {}
    end

    def condition_name_mappings(query_type = nil)
      {}
    end
  end
end
