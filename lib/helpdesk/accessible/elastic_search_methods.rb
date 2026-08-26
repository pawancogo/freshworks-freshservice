module Helpdesk::Accessible::ElasticSearchMethods
    SHARED_VISIBILITY = {
      :global_type => true, :user_type => false, :group_type => true
    }
    PERSONAL_VISIBILITY = {
      :global_type => false, :user_type => true, :group_type => false
    }
    GLOBAL_VISIBILITY = {
      :global_type => true, :user_type => true, :group_type => true
    }

    def es_group_accesses
      self.helpdesk_accessible.group_access_type? ? self.helpdesk_accessible.group_ids : []
    end

     def es_user_accesses
      self.helpdesk_accessible.user_access_type? ? self.helpdesk_accessible.user_ids : []
    end

    def es_access_type
      self.helpdesk_accessible.access_type
    end

    def accessible_from_es(model_name, options, visible_options = {}, sort_option = nil, id_data = nil, temp_type = nil, excluded_ids = nil, use_limit = false)
      begin
        return nil unless params[:search_string] || params[:q]
        args = esv2_args(model_name, options, visible_options, sort_option, temp_type, excluded_ids)
        args = construct_ws_query(args)
        args = construct_query_params(args, options[:size]) if use_limit
        return Search::V2::QueryHandler.new(args).query_results
      rescue Exception => e
        NewRelic::Agent.notice_error(e)
        nil
      end
    end

    def construct_query_params(search_args, size)
      search_args[:es_params][:size] = ( size.to_i > Search::Utils::MAX_PER_PAGE ) ? Search::Utils::MAX_PER_PAGE : size.to_i
      search_args
    end

    def construct_ws_query(search_args)
      workspace_query = "workspace_id: #{ws_ids_for_search}" if ws_ids_for_search
      workspace_query ||= "workspace_id: #{accessible_ws.join(',')}" if accessible_ws.present?
      search_args[:es_params][:freshquery] = workspace_query if workspace_query
      search_args
    end

    # Overridable hook: including classes/modules can override to customize
    # workspace ids used for search scoping. Defaults to `params[:workspace_id]`.
    def ws_ids_for_search
      params[:workspace_id]
    end

    def default_visiblity
      {:global_type => true, :user_type => true, :group_type => true}
    end
    
    def esv2_accessible_models
      @@esv2_accessible_models ||= {
        'cannedresponse' => {model: 'Admin::CannedResponses::Response', associations: [] },
        'formtemplate' => {model: 'Itil::FormTemplate', associations: [] },
        'scenarioautomation' => {model: 'ScenarioAutomation', associations: [] }
      }
    end
    
    def esv2_args (model_name,options,visible_options={}, sort_option = nil, temp_type = nil, excluded_ids = nil)
      user_groups = current_user.agent_groups.map(&:group_id)
      es_models = esv2_accessible_models
      case model_name.name
      when "Admin::CannedResponses::Response"
        context = :canned_responses_search 
        types = ['cannedresponse']
      when "Itil::FormTemplate"
        context = :ticket_template_search
        types = ['formtemplate']
      when "ScenarioAutomation"
        context = :scenario_automations_search
        types = ['scenarioautomation']
      end
      {
        account_id:   current_account.id,
        context:      context,
        exact_match:  false,
        es_models:    es_models,
        current_page: nil,
        offset:       nil,
        types:        types,
        es_params:    Hash.new.tap do |es_params|
          es_params[:search_term] = params[:search_string] || params[:q]
          es_params[:account_id] = current_account.id
          es_params[:template_type] = temp_type if temp_type
          es_params[:ca_scn_global_access] = Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] if visible_options[:global_type]
          if visible_options[:user_type]
            es_params[:ca_scn_user_id] = current_user.id 
            es_params[:ca_scn_user_access] = Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users]
          end 
          if visible_options[:group_type]
            es_params[:ca_scn_group_ids] = user_groups
            es_params[:ca_scn_group_access] = Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
          end
          es_params[:template_excluded_ids] = excluded_ids if excluded_ids
        end,
        locale: nil
      }
    end
end
