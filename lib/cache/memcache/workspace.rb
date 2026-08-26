# frozen_string_literal: true
module Cache::Memcache::Workspace
  include Cache::Memcache::Account

  FIELD_INSTANCE_VARIABLES = ['@ticket_types_from_cache', '@ticket_fields_from_cache', '@active_ticket_fields_from_cache', '@load_ticket_fields_from_cache', '@custom_dropdown_fields_from_cache', '@ticket_flexifields_from_cache', '@ticket_multi_select_fields_from_cache', '@memoized_all_ticket_multi_select_fields',
    '@memoized_active_all_ticket_multi_select_fields', '@memoized_all_ticket_lookup_fields', '@memoized_active_ticket_lookup_fields', '@memoized_all_ticket_multi_lookup_fields', '@memoized_active_ticket_multi_lookup_fields', '@memoized_all_non_filterable_ticket_fields_by_name',
    '@memoized_active_non_filterable_ticket_fields_by_name', '@memoized_archived_ticket_fields', '@memoized_archived_ticket_fields_by_column_name', '@memoized_ticket_multi_select_fields', '@all_ticket_fields_from_cache', '@memoized_all_ticket_fields_by_name', '@all_ticket_custom_fields', '@ticket_date_column_to_config']

  def ticket_types_from_cache
    memoize_results("@ticket_types_from_cache") do
      key = ws_cached_key(:ticket_type_fields)
      MemcacheKeys.fetch(key) do
        type_field = Helpdesk::TicketField.find_by(name: 'ticket_type')
        enabled_ids = type_field.enabled_choice_ids(self)
        (enabled_ids.present? && !global_workspace?) ? type_field.picklist_values.select { |field| enabled_ids.include?(field.display_id) } : type_field.picklist_values.to_a
      end
    end
  end

  def custom_dropdown_fields_from_cache(exclude_archived: false)
    memoize_results("@custom_dropdown_fields_from_cache") do
      MemcacheKeys.fetch(ws_cached_key(:ws_ticket_custom_dropdown_fields)) do
        Helpdesk::TicketField.where(workspace_id: scoped_condition).ticket_fields_ws_position(display_id).custom_dropdown_fields.group_by(&:state)
      end
    end
    exclude_archived ? @custom_dropdown_fields_from_cache.fetch(Helpdesk::TicketField::FIELD_STATES[:active], []) : @custom_dropdown_fields_from_cache.values.flatten
  end

  def custom_multiselect_dropdown_choices_hash
    @custom_multiselect_dropdown_choices_hash ||= ticket_multi_select_fields_from_cache.each_with_object({}) do |(field_name, field), hash|
      hash[field_name] = field.ticket_picklist_value_from_cache.map { |f| f[:display_id] }
    end
  end

  def ticket_multi_select_fields_from_cache(exclude_archived: false) # hash with key as name as key and value as field object(only multi select fields)
    memoize_results("@ticket_multi_select_fields_from_cache") do
      MemcacheKeys.fetch(ws_cached_key(:ws_ticket_multi_select_fields)) do
        fields = Helpdesk::TicketField.where(workspace_id: scoped_condition, field_type: 'custom_multi_select_dropdown').ticket_fields_ws_position(display_id)
        fields.each_with_object({ Helpdesk::TicketField::FIELD_STATES[:active] => {}, Helpdesk::TicketField::FIELD_STATES[:archived] => {} }) do |field, hash|
          hash[field.state][field.name] = field
        end
      end
    end
    exclude_archived ? @ticket_multi_select_fields_from_cache[Helpdesk::TicketField::FIELD_STATES[:active]] : @ticket_multi_select_fields_from_cache.values.reduce({}, :merge)
  end

  def memoized_ticket_lookup_fields(exclude_archived: false)
    memoize_results("@memoized_#{fetch_type(exclude_archived)}_ticket_lookup_fields") do
      fields = exclude_archived ? active_ticket_fields_from_cache : ticket_fields_from_cache
      fields = fields.select { |field| field.field_type == 'custom_lookup' && field.deleted == false }
      fields.index_by { |field| field.name }
    end
  end

  def memoized_ticket_multi_lookup_fields(exclude_archived: false) # hash with key as name as key and value as field object(only multi lookup fields)
    memoize_results("@memoized_#{fetch_type(exclude_archived)}_ticket_multi_lookup_fields") do
      fields = exclude_archived ? active_ticket_fields_from_cache : ticket_fields_from_cache
      fields = fields.select { |field| field.field_type == 'custom_multi_lookup' && field.deleted == false }
      fields.index_by(&:name)
    end
  end

  def memoized_all_ticket_multi_select_fields(exclude_archived: false) # hash with key as preferred_ff_col as key and value as field object(all multi select fields)
    memoize_results("@memoized_#{fetch_type(exclude_archived)}_all_ticket_multi_select_fields") do
      fields = exclude_archived ? active_ticket_fields_from_cache : ticket_fields_from_cache
      fields = fields.select { |field| field.field_type.in?(Import::CustomField::MULTISELECT_TYPES) && field.deleted == false }
      fields.index_by { |field| field.prefered_ff_col }
    end
  end

  def memoized_ticket_multi_select_fields # hash with key as preferred_ff_col as key and value as field object(multi dropdown fields)
    memoize_results("@memoized_ticket_multi_select_fields") do
      fields = ticket_fields_from_cache.select { |field| field.field_type == 'custom_multi_select_dropdown' && field.deleted == false }
      fields.index_by(&:prefered_ff_col)
    end
  end

  def all_ticket_lookup_fields(exclude_archived: false)
    Workspace.current.memoized_ticket_multi_lookup_fields(exclude_archived: exclude_archived).merge(Workspace.current.memoized_ticket_lookup_fields(exclude_archived: exclude_archived))
  end

  def all_ws_ticket_lookup_fields(exclude_archived: false, workspace_id: nil)
    Workspace.current_workspace(workspace_id).memoized_ticket_multi_lookup_fields(exclude_archived: exclude_archived).merge(Workspace.current_workspace(workspace_id).memoized_ticket_lookup_fields(exclude_archived: exclude_archived))
  end

  def all_ws_change_lookup_fields(workspace_id: nil)
    Workspace.current_workspace(workspace_id).memoized_change_multi_lookup_fields.merge(Workspace.current_workspace(workspace_id).memoized_change_lookup_fields)
  end

  def load_ticket_fields_from_cache
    memoize_results("@load_ticket_fields_from_cache") do
      MemcacheKeys.fetch(ws_cached_key(:ws_ticket_fields)) do
        field_data = Helpdesk::TicketField.unscoped.default_scoped.where(workspace_id: scoped_condition).ticket_fields_ws_position(display_id).group_by(&:state)
        Rails.logger.tagged("ReloadedTicketFieldsFromDb") { Rails.logger.info " Reloaded ticket fields from dB and setting cache as Empty value" } if field_data.empty?
        field_data
      end
    end
  end

  def ticket_fields_from_cache
    memoize_results("@ticket_fields_from_cache") do
      load_ticket_fields_from_cache.values.flatten
    end
  end

  def active_ticket_fields_from_cache
    memoize_results("@active_ticket_fields_from_cache") do
      load_ticket_fields_from_cache[Helpdesk::TicketField::FIELD_STATES[:active]]
    end
  end

  # this has both custom Helpdesk::TicketFields and custom Helpdesk::NestedTicketField in a single array with all input fields
  def all_ticket_custom_fields(exclude_archived: false)
    exclude_archived ? all_ticket_custom_fields_grouped_by_state[Helpdesk::TicketField::FIELD_STATES[:active]] : all_ticket_custom_fields_grouped_by_state.values.flatten
  end

  def all_ticket_custom_fields_grouped_by_state
    memoize_results("@all_ticket_custom_fields") do
      MemcacheKeys.fetch(ws_cached_key(:ws_all_ticket_custom_fields)) do
        fields = Helpdesk::TicketField::FIELD_STATES.values.each_with_object({}) { |val, hsh| hsh[val] = [] }
        Helpdesk::TicketField.all.ticket_fields_only_ws_position(display_id).all_custom_fields.includes(:flexifield_def_entry, :nested_ticket_fields).order('helpdesk_ticket_field_ws_mapping.position').each do |ticket_field|
          fields[ticket_field.state].concat(ticket_field.nested_ticket_fields)
          fields[ticket_field.state] << ticket_field
        end
        fields
      end
    end
  end

  def all_ticket_fields_from_cache
    memoize_results("@all_ticket_fields_from_cache") do
      MemcacheKeys.fetch(ws_cached_key(:ws_all_ticket_fields_from_cache)) do
        Helpdesk::TicketField.all.ticket_fields_only_ws_position(display_id).includes(:nested_ticket_fields).each_with_object([]) do |ticket_field, fields|
          fields.concat(ticket_field.nested_ticket_fields) if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(ticket_field.field_type)
          fields << ticket_field
        end
      end
    end
  end

  def clear_all_ticket_fields_from_cache
    key = ws_cached_key(:ws_all_ticket_fields_from_cache)
    MemcacheKeys.delete_from_cache(key)
    clear_cached_fields(%w(@all_ticket_fields_from_cache))
  end

  def memoized_all_ticket_fields_by_name
    memoize_results("@memoized_all_ticket_fields_by_name") do
      all_ticket_fields_from_cache.index_by { |field| field.name }
    end
  end

  def clear_all_ticket_custom_fields
    MemcacheKeys.delete_from_cache(ws_cached_key(:ws_all_ticket_custom_fields))
    @all_ticket_custom_fields = nil
  end

  def clear_ticket_fields_from_cache
    Rails.logger.info("Ticket field cache data before drop for account_id: #{account_id}, workspace_id: #{display_id} field_data: #{ticket_fields_from_cache&.map(&:name)}")
    FIELD_INSTANCE_VARIABLES.each do |inst_var|
      remove_instance_variable(inst_var) if instance_variable_defined?(inst_var)
    end
  end

  def clear_ticket_multi_select_fields_from_cache
    @ticket_multi_select_fields_from_cache = nil
  end

  def shared_picklist_value_from_cache
    memoize_results("@shared_picklist_value_from_cache") do
      key = MemcacheKeys.multi_key(:shared_picklist_value, account_id, display_id)
      MemcacheKeys.fetch(key) do
        category_picklist_values.includes(:sub_picklist_values).collect do |c| { id: c.id, display_id: c.display_id, value: c.value,
                                                                                 nested_options: c.sub_picklist_values.collect do |c| {id: c.id, display_id: c.display_id, value: c.value, nested_options:
                                                                                                                                       c.item_picklist_values.collect { |c| {id: c.id, display_id: c.display_id, value: c.value} } } end }
        end
      end
    end
  end

  def clear_shared_picklist_value_from_cache
    key = MemcacheKeys.multi_key(:shared_picklist_value, account_id, display_id)
    MemcacheKeys.delete_from_cache(key)
  end

  def service_catalog_shared_field_picklist_value_from_cache(field_id)
    # Memoize per field_id since each shared field has different choices
    # Sanitize field_id for use in instance variable name (replace hyphens with underscores)
    sanitized_field_id = field_id.to_s.tr('-', '_')
    instance_var = "@service_catalog_shared_field_picklist_#{sanitized_field_id}"

    memoize_results(instance_var) do
      key = MemcacheKeys.multi_key(:service_catalog_shared_field_picklist, account_id, "#{display_id}_#{field_id}")
      MemcacheKeys.fetch(key) do
        shared_field = ServiceCatalog::ReferenceForm.find_shared_field(field_id, workspace: self)
        next [] if shared_field.blank?

        # Delegate to field's own method for building nested picklist structure
        shared_field.build_nested_picklist
      end
    end
  end

  def clear_service_catalog_shared_field_picklist_from_cache(field_id)
    sanitized_field_id = field_id.to_s.tr('-', '_')
    instance_var = "@service_catalog_shared_field_picklist_#{sanitized_field_id}"
    remove_instance_variable(instance_var) if instance_variable_defined?(instance_var)

    key = MemcacheKeys.multi_key(:service_catalog_shared_field_picklist, account_id, "#{display_id}_#{field_id}")
    MemcacheKeys.delete_from_cache(key)
  end

  def ticket_sources_from_cache
    memoize_results("@ticket_sources_from_cache") do
      key = MemcacheKeys.multi_key(:ticket_sources, account_id, display_id)
      MemcacheKeys.fetch(key) do
        Helpdesk::TicketSource.all.ticket_sources.to_a.presence || (TicketConstants::SOURCES.each_with_object([]).with_index(1) do |(src, src_list), pos|
                                                                                                src_list << { value: I18n.t(src[1], locale: I18n.default_locale), choice_id: src[2], default: true, position: pos,
                                                                                                              visible: ( src[3].blank? ? true : features_included?(src[3]) ) }
        end )
      end
    end
  end

  def clear_ticket_sources_from_cache
    key = MemcacheKeys.multi_key(:ticket_sources, account_id, display_id)
    MemcacheKeys.delete_from_cache(key)
  end

  def flexifield_def_entries_grouped_by_state(scoper: :all)
    def_entries = FlexifieldDefEntry.where(workspace_id: scoped_condition).send(scoper).includes([:ticket_field, :nested_ticket_field]).to_a
    def_entries.each_with_object(Helpdesk::TicketField::FIELD_STATES.values.each_with_object({}) { |val, hsh| hsh[val] = [] }) do |def_entry, field_hash|
      field_obj = def_entry.ticket_field || def_entry.nested_ticket_field
      next if field_obj.blank? || field_obj.deleted?
      field_hash[field_obj.state] << def_entry
    end
  end

  def flexifields_with_ticket_fields_from_cache(exclude_archived: false)
    @ticket_flexifields_from_cache ||= begin
      MemcacheKeys.fetch(ws_cached_key(:ws_ticket_flexifields)) do
        flexifield_def_entries_grouped_by_state(scoper: :all)
      end
    end
    exclude_archived ? @ticket_flexifields_from_cache[Helpdesk::TicketField::FIELD_STATES[:active]] : @ticket_flexifields_from_cache.values.flatten
  end

  def flexifields_names_from_cache(exclude_archived: false)
    memoize_results("@flexifield_names_from_cache") do
      flexifields_with_ticket_fields_from_cache(exclude_archived: exclude_archived).each_with_object({}) { |f, obj| obj[f.flexifield_alias.to_sym] = f.flexifield_name }
    end
  end

  def memoized_tags
    memoize_results('@tags_from_cache') do
      join_sql = <<~JOIN_SQL.squish
        INNER JOIN
            `helpdesk_tag_uses`
        ON
            `helpdesk_tags`.`id`            =   `helpdesk_tag_uses`.`tag_id`
        AND `helpdesk_tags`.`account_id`    =   `helpdesk_tag_uses`.`account_id`
      JOIN_SQL

      Helpdesk::Tag.joins(join_sql).where(helpdesk_tag_uses: {account_id: account_id, workspace_id: display_id}).distinct
    end
  end

  def tags_from_cache
    memoized_tags.map(&:name)
  end

  def ticket_date_fields_column_to_config_from_cache
    memoize_results("@ticket_date_column_to_config") do
      key = MemcacheKeys.multi_key(:ticket_date_column_to_config, account_id, display_id)
      MemcacheKeys.fetch(key) do
        Helpdesk::TicketField.all.ticket_fields_only_ws_position(display_id).custom_date_fields.unscope(:includes).includes(:flexifield_def_entry).each_with_object({}) { |field, res| res[field.flexifield_def_entry&.flexifield_name || field.prefered_ff_col ] = field.date_only? }
      end
    end
  end

  def memoized_non_filterable_ticket_fields_by_name(exclude_archived: false)
    memoize_results("@memoized_#{fetch_type(exclude_archived)}_non_filterable_ticket_fields_by_name") do
      fields = all_ticket_custom_fields(exclude_archived: exclude_archived).select { |field| field.field_type.in?(Import::CustomField::NON_FILTERABLE_FIELD_TYPES) && field.deleted == false }
      fields.index_by(&:name)
    end
  end

  def memoized_archived_ticket_fields
    @memoized_archived_ticket_fields ||= begin
       fields = all_ticket_custom_fields_grouped_by_state[Helpdesk::TicketField::FIELD_STATES[:archived]]
       fields.index_by(&:name)
     end
  end

  def memoized_archived_ticket_fields_by_column_name
    @memoized_archived_ticket_fields_by_column_name ||= begin
      fields = all_ticket_custom_fields_grouped_by_state[Helpdesk::TicketField::FIELD_STATES[:archived]]
      fields.index_by { |field| field.column_name || field.prefered_ff_col }
    end
  end

=begin
 This block will be enabled once the choice toggle feature is enabled.
  def ticket_status_values_from_cache
    @ticket_status_values_from_cache ||= begin
      key = MemcacheKeys.multi_key(:ticket_statuses, account_id, display_id)
      MemcacheKeys.fetch(key) do
        statuses = Helpdesk::TicketStatus.where(account_id: account_id).ticket_statuses
        (enabled_status_ids.present? && !global_workspace?) ? statuses.where('status_id IN (?)', enabled_status_ids).visible.to_a : statuses.visible.to_a
      end
    end
=end

  def ticket_status_values_from_cache
    memoize_results("@ticket_status_values_from_cache") do
      key = MemcacheKeys.multi_key(:ticket_statuses, account_id, display_id)
      MemcacheKeys.fetch(key) { Helpdesk::TicketStatus.all.ticket_statuses.visible.to_a }
    end
  end

  def clear_ticket_status_values_from_cache
    key = MemcacheKeys.multi_key(:ticket_statuses, account_id, display_id)
    MemcacheKeys.delete_from_cache(key)
    clear_cached_fields(["@ticket_status_values_from_cache"])
  end

  # Only active agents can be part of workspace, agents_from_cache return only active agents and can also be consider for all agents under workspace too.
  def agents_from_cache
    @workspace_agents_from_cache ||= begin
      key = MemcacheKeys.multi_key(:workspace_agents, account_id, display_id)
      MemcacheKeys.fetch(key) do
        fetch_workspace_agent(false).includes(:user).to_a
      end
    end
    if WorkspaceStrategies::Helpers::AccountSignup.fetch('msp_account?') && display_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      @global_workspace_agents_from_cache ||= begin
        key = MemcacheKeys.multi_key(:global_workspace_agents, account_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        MemcacheKeys.fetch(key) do
          fetch_global_workspace_agent(false).includes(:user).to_a
        end
      end
    end
    # merge the two arrays
    (@workspace_agents_from_cache + (@global_workspace_agents_from_cache || [])).uniq
  end

  def deactivated_agents_from_cache
    memoize_results("@deactivated_agents_from_cache#{account_ws_id}") do
      key = MemcacheKeys.multi_key(:deactivated_agents, account_id, display_id)
      MemcacheKeys.fetch(key) do
        fetch_workspace_agent(false).all_deactivated_agents.includes(:user).to_a
      end
    end
  end

  def all_agents_from_cache
    memoize_results("@all_agents_from_cache#{account_ws_id}") do
      (agents_from_cache + deactivated_agents_from_cache)
    end
  end

  def groups_from_cache
    @workspace_groups_from_cache ||= begin
      key = MemcacheKeys.multi_key(:workspace_groups, account_id, display_id)
      MemcacheKeys.fetch(key) { ::Group.where(account_id: account_id, workspace_id: display_id).groups.order(:name).to_a }
    end
  end

  def clear_workspace_agents_from_cache
    key = MemcacheKeys.multi_key(:workspace_agents, account_id, display_id)
    global_key = MemcacheKeys.multi_key(:global_workspace_agents, account_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    MemcacheKeys.delete_from_cache(key)
    remove_instance_variable(:@workspace_agents_from_cache) if defined?(@workspace_agents_from_cache)
    if WorkspaceStrategies::Helpers::AccountSignup.fetch('msp_account?')
      MemcacheKeys.delete_from_cache(global_key)
      remove_instance_variable(:@global_workspace_agents_from_cache) if defined?(@global_workspace_agents_from_cache)
    end
    Account.current.clear_ws_agents_map_from_cache
  end

  def clear_workspace_groups_from_cache
    key = MemcacheKeys.multi_key(:workspace_groups, account_id, display_id)
    MemcacheKeys.delete_from_cache(key)
    remove_instance_variable(:@workspace_groups_from_cache) if defined?(@workspace_groups_from_cache)
  end

  def clear_tags_from_cache
    remove_instance_variable("@tags_from_cache") if instance_variable_defined?("@tags_from_cache")
  end

  def nested_fields_from_cache(exclude_archived: false)
    memoize_results("@nested_fields_from_cache") do
      ticket_fields_from_cache.select { |a| a.field_type == 'nested_field' }.group_by(&:state)
    end
    exclude_archived ? instance_variable_get("@nested_fields_from_cache")[Helpdesk::TicketField::FIELD_STATES[:active]] : instance_variable_get("@nested_fields_from_cache").values.flatten
  end

  def workspace_logo_url_from_cache
    get_workspace_logo_url(:workspace_logo, :original, "@workspace_logo_url_from_cache")
  end
  alias_method :logo_url, :workspace_logo_url_from_cache

  def workspace_logo_url_low_res_from_cache
    return workspace_logo_url_from_cache if workspace_logo.blank?
    # Check if low-res version exists, otherwise fallback to original
    low_res_path = workspace_logo.content.path(:logo)
    return workspace_logo_url_from_cache unless CloudAdapter::Storage.exists?(low_res_path, workspace_logo.content.bucket_name)
    get_workspace_logo_url(:workspace_logo_low_res, :logo, "@workspace_logo_url_low_res_from_cache")
  end

  alias_method :logo_url_low_res, :workspace_logo_url_low_res_from_cache

  def clear_logo_url_cache
    remove_instance_variable(:@workspace_logo_url_from_cache) if defined?(@workspace_logo_url_from_cache)
    remove_instance_variable(:@workspace_logo_url_low_res_from_cache) if defined?(@workspace_logo_url_low_res_from_cache)
    key = MemcacheKeys.multi_key(:workspace_logo, display_id, account_id)
    MemcacheKeys.delete_from_cache(key)
    key = MemcacheKeys.multi_key(:workspace_logo_low_res, display_id, account_id)
    MemcacheKeys.delete_from_cache(key)
  end

  def event_flexifields_with_ticket_fields_from_cache(exclude_archived: false)
    @event_flexifields_from_cache ||= begin
      key = ws_cached_key(:ticket_event_fields)
      MemcacheKeys.fetch(key) do
        flexifield_def_entries_grouped_by_state(scoper: :event_fields)
      end
    end
    exclude_archived ? @event_flexifields_from_cache[Helpdesk::TicketField::FIELD_STATES[:active]] : @event_flexifields_from_cache.values.flatten
  end

  def clear_cached_fields(keys)
    keys.each do |key|
      remove_instance_variable("#{key}") if instance_variable_defined?("#{key}")
    end
  end

  def agents_to_notify_cache(notification_type:)
    MemcacheKeys.fetch(agents_to_notify_memcache_key(notification_type)) do
      EmailNotificationAgent.joins("INNER JOIN email_notifications ON email_notifications.id = email_notification_agents.email_notification_id AND email_notifications.account_id = email_notification_agents.account_id")
          .select(:id, :user_id).where(email_notifications: {account_id: account_id, notification_type: [notification_type] & EmailNotification::CACHED_NOTIFICATION_TYPES, workspace_id: display_id}).pluck(:user_id)
    end
  end

  def clear_agents_to_notify_cache(notification_type:)
    MemcacheKeys.delete_from_cache(agents_to_notify_memcache_key(notification_type))
  end

  def helpdesk_permissible_domains_from_cache
    @helpdesk_permissible_domains_from_cache ||=
      begin
        key = ws_cached_key(:helpdesk_permissible_domains)
        MemcacheKeys.fetch(key) { helpdesk_permissible_domains.pluck(:domain) }
      end
  end

  def clear_helpdesk_permissible_domains_from_cache
    @helpdesk_permissible_domains_from_cache = nil
    key = ws_cached_key(:helpdesk_permissible_domains)
    MemcacheKeys.delete_from_cache(key)
  end

  private

  def account_ws_id
    "#{account_id}_#{display_id}"
  end

  def memoize_results(key)
    return instance_variable_get(key) if instance_variable_defined?(key) && instance_variable_get(key).present?
    instance_variable_set key, yield
  end

  def ws_cached_key(key)
    MemcacheKeys.multi_key(key, account_id, display_id)
  end

  def self.clear_field_caches(account_id:, entity:, workspace_id: )
    workspace_ids = workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? Account.current.workspaces_from_cache_by_display_ids.keys : [workspace_id]
    workspace_ids.each do |workspace_id|
      keys = ActiveRecord::Base.const_get("#{entity}::WORKSPACE_FIELD_CACHE_KEYS").each_with_object([]) do |cache_key, arr|
        arr << MemcacheKeys.multi_key(cache_key, account_id, workspace_id)
      end
      MemcacheKeys.delete_multiple_from_cache(keys)
      Account.current.workspaces_from_cache_by_display_ids[workspace_id]&.clear_cached_fields(ActiveRecord::Base.const_get("#{entity}::WORKSPACE_FIELD_INSTANCE_VARIABLES"))
    end
  end

=begin
 This block will be enabled once the choice toggle feature is enabled.
  def enabled_status_ids
    field = Account.current.ticket_fields.status_field.first
    return field.enabled_choice_ids(self)
  end
=end

  def fetch_workspace_agent(deleted = false)
    ::Agent.where(account_id: account_id)
        .joins("INNER JOIN `users` ON `agents`.`account_id` = `users`.`account_id` AND `agents`.`user_id` = `users`.`id`")
        .joins("INNER JOIN `workspace_privileges` ON `workspace_privileges`.`account_id` = `users`.`account_id` AND `workspace_privileges`.`user_id` = `agents`.`user_id`")
        .where(users: {helpdesk_agent: true, deleted: deleted }).where(workspace_privileges: {workspace_id: display_id})
  end

  def fetch_global_workspace_agent(deleted = false)
    if Account.current.msp_client_acl?
      ::Agent.where(account_id: account_id)
          .joins("INNER JOIN `users` ON `agents`.`account_id` = `users`.`account_id` AND `agents`.`user_id` = `users`.`id`")
          .joins("INNER JOIN `user_roles` ON `user_roles`.`account_id` = `users`.`account_id` AND `user_roles`.`user_id` = `agents`.`user_id`")
          .where(users: {helpdesk_agent: true, deleted: deleted }).where(user_roles: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
    else
      ::Agent.where(account_id: account_id)
             .joins("INNER JOIN `users` ON `agents`.`account_id` = `users`.`account_id` AND `agents`.`user_id` = `users`.`id`")
             .joins("INNER JOIN `workspace_privileges` ON `workspace_privileges`.`account_id` = `users`.`account_id` AND `workspace_privileges`.`user_id` = `agents`.`user_id`")
             .where(users: {helpdesk_agent: true, deleted: deleted }).where(workspace_privileges: {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
    end
  end

  def fetch_type(exclude_archived)
    exclude_archived ? :active : :all
  end

  def agents_to_notify_memcache_key(notification_type)
    MemcacheKeys.multi_key(:agents_to_notify, "#{account_id}/#{display_id}", notification_type)
  end

  def get_workspace_logo_url(logo_type, content_type, cache_key)
    return instance_variable_get(cache_key) if instance_variable_defined?(cache_key)
    workspace_logo_url = begin
      key = MemcacheKeys.multi_key(logo_type, display_id, account_id)
      MemcacheKeys.fetch(key, Workspace::WORKSPACE_LOGO_EXPIRY) do
        if workspace_logo.blank?
          { ws_logo_meta: { logo_icon: logo_icon, logo_id: logo_id } }
        else
          { ws_logo_meta: { content_path: workspace_logo.content.path(content_type), bucket_name: workspace_logo.content.bucket_name, logo_icon: logo_icon, logo_id: logo_id  } }
        end
      end
    end
    logo_url = workspace_logo_url.present? ? CloudAdapter::Storage.url_for(workspace_logo_url.dig(:ws_logo_meta, :content_path), workspace_logo_url.dig(:ws_logo_meta, :bucket_name), expires_in: Workspace::WORKSPACE_LOGO_EXPIRY, secure: true) : nil
    instance_variable_set(cache_key, logo_url)
    return logo_url
  end
end
