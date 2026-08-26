module Search::AutocompleteFallbackMethods
  private
    def respond_with_kbase(users)
      if(!params[:sla])
        users = ensure_kbase users
      end
      respond_to do |format|
        format.json { render :json => users.to_json }
      end
    end

    def ensure_kbase(requesters)
      requesters[:results].push({ 
                      :id => current_account.kbase_email, 
                      :value => "",
                      :details => current_account.kbase_email
                    }) if params[:q].present? && (current_account.kbase_email.start_with?(params[:q]))
      return requesters
    end

    def agent_sql
      items = current_account.users.technicians.select("users.id as `id` , users.name as `name`, user_emails.email as `email_found`").joins("INNER JOIN user_emails ON user_emails.user_id = users.id AND user_emails.account_id = users.account_id").where("(users.name like ? or user_emails.email like ?) and users.deleted = 0", "%#{params[:q]}%", "%#{params[:q]}%").limit(1000)
      result = {:results => items.map {|i| {:id => i.email_found, :value => i.name, :user_id => i.id }}}
      return result
    end

    def agent_priv_sql
      # filter the agents having view privileges alone
      filter_agents_with_privilege('view_projects')
    end

  def filter_agents_with_privilege(privilege)
    result = current_account.agents_with_priv(privilege.to_sym).each_with_object({}) do |user, res|
      (res[:results] ||= []) << {id: user.email, value: user.name, user_id: user.id} if user.name.downcase.include?(params[:q].downcase) || user.email.include?(params[:q].downcase)
    end
    result
  end

    def results
      @results ||= begin 
        return [] if params[:q].blank?
        join_criteria = params[:dept_id].present? ? " INNER JOIN itil_department_users on itil_department_users.account_id = users.account_id and itil_department_users.user_id = users.id " : ""
        filter_accessible_workspaces = Account.current.msp_account_with_client_acl?
        workspace_criteria = (params[:belongs_to_workspace_id].present? || filter_accessible_workspaces) ? " INNER JOIN workspace_users on workspace_users.account_id = users.account_id and workspace_users.user_id = users.id " : ""
        join_criteria += workspace_criteria
        workspace_ids = filter_accessible_workspaces ? resolved_belongs_to_workspace_id : params[:belongs_to_workspace_id]
        workspace_active = WorkspaceStrategies::Helpers::Autocomplete.fetch('user_join_condition', workspace_ids.blank?)
        join_criteria += workspace_active if workspace_active.present?
        users_var = (params[:all_users].present? && params[:all_users].to_bool) ? "all_users" : "users"
        include_params = search_includes
        include_params += [:member_workspaces] if @include_workspaces || @search_context == :full_text_search
        current_account.safe_send(users_var).includes(include_params).joins(join_criteria).where(requester_conditions).distinct.limit(100)
      end
    end

    def dept_sql
      key = params[:q] || params[:v]
      filter_accessible_workspaces = Account.current.msp_account_with_client_acl?
      workspace_display_ids = filter_accessible_workspaces ? resolved_workspace_id : params[:workspace_id].to_s.split(',').map(&:to_i)
      depts = current_account.departments
      if workspace_display_ids.present?
        if params[:operator] == 'includes_any' || params[:operator] == 'is'
          depts = depts.where(workspace_id: workspace_display_ids)
        elsif params[:operator] == 'does_not_include' || params[:operator] == 'is_not'
          depts = depts.where.not(workspace_id: workspace_display_ids)
        else
          depts = depts.where(workspace_id: workspace_display_ids)
        end
      end
      if params[:qf].present? && params[:qf] == "id"
        results = depts.includes(:workspace).where("id = ?", "#{key}%").select(:id, :name, :workspace_id).limit(1)
      else
        if Account.current.msp_ws_multi_select?
          results = depts.includes(:workspace).where('itil_departments.name LIKE ? OR workspaces.name LIKE ?', "#{key}%", "#{key}%")
        else
          results = depts.includes(:workspace).where('itil_departments.name LIKE ?', "#{key}%")
        end
        results = results.joins(:workspace).merge(Workspace.active_workspaces)
        results.select(:id, :name, :workspace_id).limit(ApiSearchConstants::MAX_ITEMS_PER_PAGE)
      end
      { results: Itil::DepartmentBlueprint.render_as_hash(results, view: :autocomplete, include_workspace: strictly_local?) }
    end

    def req_sql
      return unless params[:qf].present? && params[:qf] == 'id'.freeze
      result = { results: [] }
      resp = current_account.all_users.find_by(id: params[:q])
      result[:results] << { id: resp.id, value: resp.deactivated_name, details: "#{resp.name} <#{resp.email}>", email: resp.email } if resp
      return result
    end

    def requester_conditions
      if @search_context == :full_text_search && Account.current.msp_ws_multi_select?
        conditions = ["(coalesce(concat(users.name,' ',#{User.last_name}), users.name) like ? or email like ? or phone like ? or mobile like ? or workspaces.name like ?) %s" % (params[:dept_id].present? ? "and itil_department_users.department_id = ?" : ""), "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%"]
      else
        conditions = ["(coalesce(concat(users.name,' ',#{User.last_name}), users.name) like ? or email like ? or phone like ? or mobile like ?) %s" % (params[:dept_id].present? ? "and itil_department_users.department_id = ?" : ""), "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%"]
      end
      conditions << params[:dept_id] if params[:dept_id].present?
      conditions[0].prepend("email is not null and ") if params[:module].eql?("exclude_phone_requesters") #In case of creating a CAB, phone requesters are not included in search results
      if Account.current.msp_account_with_client_acl?
        workspace_ids = resolved_belongs_to_workspace_id
      else
        workspace_ids = params[:belongs_to_workspace_id].present? ? params[:belongs_to_workspace_id].to_s.split(',').map(&:to_i) : []
      end
      if workspace_ids.present?
        workspace_placeholders = Array.new(workspace_ids.length, '?').join(', ')
        conditions[0] = "(#{conditions[0]}) and (workspace_users.workspace_id IN (#{workspace_placeholders})#{' or helpdesk_agent is true' if @include_agents})"
        conditions.concat(workspace_ids)
      end
      conditions
    end

    def group_req_results
      @results ||= begin 
        search_results = if params[:include_workspaces].present?
          current_account.contacts.matching_users_across_all_workspaces(params[:q])
        else
          workspace_id = params[:workspace_id].presence || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          contacts = Contacts::FetchService.new(workspace_id: workspace_id).call
          contacts.matching_users_from(params[:q])
        end

        if params[:req_group_id].present?
          group_requesters = current_account.requester_groups.where(id: params[:req_group_id]).first.requester_ids
          (group_requesters.empty?) ? search_results : search_results.where("users.id not in (?)", group_requesters)
        else
          search_results
        end
      end
    end

    def pm_requesters_sql
      @results ||= begin
        return [] if params[:q].blank?
        requester_pm_user_ids = BaseRedis.smembers(Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: current_account.id })
        current_account.contacts.includes(search_includes).where(requester_conditions).where(id: requester_pm_user_ids).limit(100)
      end
    end

    def tag_results
      @results ||= begin
        # to-do:ESM need to validate privilege here - Mohana.
        workspace_id = params[:workspace_id] || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        workspace = Account.current.workspaces.find_by(display_id: workspace_id) # to-do:ESM add workspace cache.
        tags_list = (params[:taggable_type].eql?('Helpdesk::Ticket') && workspace.global_workspace?) ?  current_account.tags.joins(:tag_uses) : workspace.tags
        tags_list = tags_list.by_type(params[:taggable_type]) if params[:taggable_type]
        tags_list.group(:id).order(tag_uses_count: :desc).limit(25)
      end
    end

    def search_includes
      @search_includes ||= is_native_mobile? ? [:user_emails, :avatar] : [:user_emails]
    end

    def user_excluded_results
      @results ||= begin 
        return [] if params[:q].blank?
        if @search_context == :full_text_search && Account.current.msp_ws_multi_select?
          user_excluded_conditions = ["(coalesce(concat(users.name,' ',#{User.last_name}),users.name) like ? or users.email like ? or users.phone like ? or users.mobile like ? or workspaces.name like ?) and (users.id != ?)", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%", "#{params[:user_id]}"]
          if Account.current.msp_account_with_client_acl?
            user_excluded_conditions[0] = "(#{user_excluded_conditions[0]}) and workspaces.display_id IN (?)"
            user_excluded_conditions << resolved_belongs_to_workspace_id
          end
          current_account.users.joins(:member_workspaces).where(user_excluded_conditions).includes(search_includes).limit(100)
        else
          user_excluded_conditions = ["(coalesce(concat(users.name,' ',#{User.last_name}),users.name) like ? or users.email like ? or users.phone like ? or users.mobile like ?) and (users.id != ?)", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%", "#{params[:user_id]}"]
          current_account.users.where(user_excluded_conditions).includes(search_includes).limit(100)
        end
      end
    end

    def itil_agents_sql
      items = current_account.technicians.select(["id, name, email, phone, mobile, #{User.last_name},delta,deleted"]).where(itil_agents_conditions).limit(1000)
      {:results => items.map {|i| {:details => i.name_details, :id => i.id, :value => i.name, :email => i.email}}}
    end

    def itil_agents_sql_v2
      items = current_account.technicians.includes(:agent).select(["id, name, email, phone, mobile, #{User.last_name}, delta, deleted"]).where(itil_agents_conditions).limit(1000)
      { results: items.map { |i| { details: i.name_details, id: i.id, value: i.name, email: i.email, agent_id: i.agent&.id } }}
    end

    def itil_agents_sql_v2_with_workspace
      current_account.technicians.includes(:agent).select(["id, name, email, phone, mobile, #{User.last_name}, delta, deleted, helpdesk_agent, account_id"]).where(itil_agents_conditions).limit(1000)
    end

    def itil_agents_conditions
      conditions = ["(coalesce(concat(name,' ',#{User.last_name}), name) like ? or email like ? or phone like ?)", "%#{params[:q]}%", "%#{params[:q]}%", "%#{params[:q]}%"]
      return conditions if params[:user_id].blank?
      conditions[0].concat("and (id not in (?))")
      conditions.concat([params[:user_id].split(',')])
    end

    def get_name_details(user)
      return "#{user.name} <#{user.email}>" unless user.email.blank?
      return "#{user.name} (#{user.phone})" unless user.phone.blank?
      return "#{user.name} (#{user.mobile})" unless user.mobile.blank?
      user.name
    end

    def application_sql
      key = params[:q] || params[:v]
      workspace_id = params[:workspace_id]
      query = current_account.cmdb_applications.includes([:sources])
      query = query.where('workspace_id = ?', workspace_id) if workspace_id.present? && Workspace.local_workspace?(workspace_id)

      if params[:qf].present? && params[:qf] == 'id'
        apps = query.where('id = ?', "#{key}%").limit(1)
      else
        apps = query.where('name like ?', "#{key}%").limit(30)
      end
      { results: apps.map do |res|
        {
          id: res.id,
          value: res.config_name.present? ? "#{res.name} - #{res.config_name}" : res.name,
          config_name: res.config_name,
          source_names: res.source_names,
          can_show_usage_column: res.user_usage_columns_fixed?
        }
      end
      }
    end

    def contract_sql
      key = params[:q] || params[:v]
      workspace_id = params[:workspace_id]
      contract_type = params[:contract_type]&.to_i
      contract_scoper = current_account.cmdb_contracts
      contract_scoper = apply_contract_conditions(contract_scoper, contract_type, workspace_id)
      if params[:qf].present? && params[:qf] == 'id'
        contracts = contract_scoper.where('id = ?', "#{key}%").limit(1)
      else
        contracts = contract_scoper.where('name like ?', "#{key}%").limit(30)
      end
      { results: contracts.map { |res| { id: res.id, value: res.name } } }
    end

    def apply_contract_conditions(contract_scoper, contract_type, workspace_id)
      contract_scoper = contract_scoper.where('type = ?', contract_type.to_i) if contract_type.present? && contract_type > 0
      contract_scoper = contract_scoper.where('workspace_id = ?', workspace_id) if workspace_id.present? && Workspace.local_workspace?(workspace_id)
      contract_scoper
    end
    def workspaces_sql(permissible_workspaces)
      result = WorkspaceService::Manager.get_service.scoper.where("name like ?", "%#{params[:q].strip}%")
      result = result.where(display_id: permissible_workspaces) if permissible_workspaces.present?
      if params[:state].blank?
        result = result.where.not(state: ::Workspace::ARCHIVED_STATE)
      else
        result = result.where(state: params[:state])
      end
      result = result.limit(ApiSearchConstants::MAX_ITEMS_PER_PAGE)
      {
        results: result.map do |workspace|
          ws = workspace.workspace_basic_info.first
          next if ws[:id].to_i == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          ws[:portal] = PortalBlueprint.render_as_hash(workspace.portal, view: :workspace_search) if params&.dig(:include)&.split(',')&.include?('portal') && workspace.portal
          ws[:email_settings] = WorkspaceBlueprint.render_as_hash(workspace, view: :email_settings) if params&.dig(:include)&.split(',')&.include?('email_settings')
          ws
        end
      }
    end

    def loc_sql
      workspace_display_ids = Account.current.msp_account_with_client_acl? ? resolved_workspace_id : params[:workspace_id].to_s.split(',').map(&:to_i)
      locations = current_account.cmdb_locations
      if workspace_display_ids.present?
        if params[:operator] == 'includes_any' || params[:operator] == 'is'
          locations = locations.where(workspace_id: workspace_display_ids)
        elsif params[:operator] == 'does_not_include' || params[:operator] == 'is_not'
          locations = locations.where.not(workspace_id: workspace_display_ids)
        else
          locations = locations.where(workspace_id: workspace_display_ids)
        end
      end
      if Account.current.msp_ws_multi_select?
        results = locations.joins(:workspace).merge(Workspace.active_workspaces).where('cmdb_locations.name like ? OR workspaces.name LIKE ?', "%#{params[:q].strip}%", "%#{params[:q].strip}%")
      else
        results = locations.joins(:workspace).merge(Workspace.active_workspaces).where('cmdb_locations.name like ?', "%#{params[:q].strip}%")
      end
      results = results.includes(:workspace).limit(ApiSearchConstants::MAX_ITEMS_PER_PAGE)
      { results: Cmdb::LocationBlueprint.render_as_hash(results, view: :autocomplete, include_workspace: strictly_local?) }
    end

    def entities_sql
      scope = Account.current.entities_from_cache
      scope = scope.where('name LIKE ?', "%#{::ApplicationRecord.sanitize_sql_like(params[:q].to_s.strip)}%")
      scope = scope.where(status: params[:state]) if params[:state].present?
      items = scope.limit(ApiSearchConstants::MAX_ITEMS_PER_PAGE)
      { results: Entity::EntityBlueprint.render_as_hash(items, view: :autocomplete) }
    end
end
