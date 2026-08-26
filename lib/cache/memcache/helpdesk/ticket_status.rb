module Cache::Memcache::Helpdesk::TicketStatus

  def clear_statuses_cache
    key = statuses_memcache_key(Account.current.id)
    MemcacheKeys.delete_from_cache(key)
    key = onhold_and_closed_memcache_key(Account.current.id)
    MemcacheKeys.delete_from_cache(key)
    key = donot_stop_status_memcache_key(Account.current.id)
    MemcacheKeys.delete_from_cache(key)
  end

  def clear_workspace_statuses_cache
    Account.current.workspaces_from_cache.each do |workspace|
      workspace.clear_ticket_status_values_from_cache
    end
  end

  def status_names_from_cache(account)
    disp_col_name = self.display_name
    statuses = account.ticket_status_values_from_cache
    statuses.map{|status| [status.status_id, translate_status_name(status, disp_col_name)]}
  end

  def statuses_from_cache(account)
    disp_col_name = self.display_name
    statuses = account.ticket_status_values_from_cache
    statuses.map{|status| [translate_status_name(status, disp_col_name), status.status_id]}  
  end

  def status_objects_from_cache(account)
    account.ticket_status_values_from_cache
  end

  def status_names_by_id_value(translate = true, private_api = false)
    statuses = Account.current.ticket_status_values_from_cache
    statuses.each_with_object([]) do |obj, arr|
      status = {
        id: obj.status_id,
        value: (translate ? CGI.unescapeHTML(translate_status_name(obj, 'name')) : obj.name),
        requester_display_value: (translate ? translate_status_name(obj, 'customer_display_name') : obj.customer_display_name),
        internal_id: obj.id
      }
      status[:stop_sla_timer] = obj.stop_sla_timer if private_api
      arr.push(status)
    end
  end

  def status_names_by_id_value_with_scope
    statuses = Account.current.ticket_status_values_from_cache
    statuses.each_with_object([]) do |obj, arr|
      arr.push({ id: obj.status_id, value: User.current.agent? ? translate_status_name(obj, 'name') : translate_status_name(obj, 'customer_display_name') })
    end
  end

  def default_statuses_custom_name
    default_statuses = Helpdesk::TicketStatus::DEFAULT_STATUSES
    Account.current.ticket_status_values_from_cache.each_with_object({}) do |status, arr|
      arr[default_statuses[status[:status_id]].to_sym] = translate_status_name(status, 'name') if default_statuses.key? status[:status_id]
    end
  end

  private
    def onhold_and_closed_memcache_key(account_id)
      MemcacheKeys.key(:ticket_onhold_closed_statuses, account_id)
    end

    def donot_stop_status_memcache_key(account_id)
      MemcacheKeys.key(:ticket_donot_stop_sla_statuses, account_id)
    end

    def statuses_memcache_key(account_id)
      MemcacheKeys.key(:ticket_statuses, account_id)
    end

end