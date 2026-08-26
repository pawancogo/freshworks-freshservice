module Cache::Memcache::Account

  FIELD_CACHE_MAPPING = {
    '@custom_dropdown_fields_from_cache' => 'ticket_custom_dropdown_fields',
    '@nested_fields_from_cache' => 'ticket_nested_fields',
    '@event_flexifields_from_cache' => 'ticket_event_fields',
    '@ticket_flexifields_from_cache' => 'ticket_flexifields',
    '@ticket_multi_select_fields_from_cache' => 'ticket_multi_select_fields',
    '@memoized_all_ticket_multi_select_fields' => nil,
    '@memoized_active_all_ticket_multi_select_fields' => nil,
    '@memoized_all_ticket_lookup_fields' => nil,
    '@memoized_active_ticket_lookup_fields' => nil,
    '@memoized_all_ticket_multi_lookup_fields' => nil,
    '@memoized_active_ticket_multi_lookup_fields' => nil,
    '@memoized_all_non_filterable_ticket_fields_by_name' => nil,
    '@memoized_active_non_filterable_ticket_fields_by_name' => nil,
    '@memoized_archived_ticket_fields' => nil,
    '@memoized_ticket_multi_select_fields' => nil,
    '@all_ticket_fields_from_cache' => 'all_ticket_fields_from_cache',
    '@memoized_all_ticket_fields_by_name' => nil,
    '@all_ticket_custom_fields' => nil
  }.deep_freeze

  include MemcacheKeys

  module ClassMethods
    def fetch_by_full_domain(full_domain)
      return if full_domain.blank?
      key = MemcacheKeys.key(:account_by_full_domain, full_domain)
      MemcacheKeys.fetch(key) { find_by(full_domain: full_domain) }
    end

    def fetch_by_id(id)
      return if id.blank?
      key = MemcacheKeys.key(:account_by_id, id)
      cache_data = MemcacheKeys.get_from_cache(key)
      if cache_data.nil? || cache_data.is_a?(NullObject)
        cache_data = find_by(id: id)
        Rails.logger.info("Account data is nil from DB for account #{id}, UUID - #{Thread.current[:message_uuid]}. So setting NullObject to cache") if cache_data.nil?
        cache_data, modified_expiry = MemcacheKeys.set_null(cache_data)
        MemcacheKeys.cache(key, cache_data, modified_expiry)
      end
      MemcacheKeys.unset_null(cache_data)
    end
  end

  def self.included(base)
    base.extend ClassMethods
  end

  def clear_cache
    key = MemcacheKeys.key(:account_by_full_domain, self.full_domain)
    MemcacheKeys.delete_from_cache key

    #Clearing domain cache after account creation
    MemcacheKeys.delete_from_cache self.full_domain

    #Clearing old account full domain cache in account update/delete
    if @old_object
      key = MemcacheKeys.key(:account_by_full_domain, @old_object.full_domain)
      MemcacheKeys.delete_from_cache key
    end
    clear_account_id_cache
  end

  def clear_account_id_cache
    key = MemcacheKeys.key(:account_by_id, id)
    MemcacheKeys.delete_from_cache key
  end

  def custom_translations_from_cache(lang)
    memoize_results(:"@custom_translations_#{Language.by_code(lang).id}") do
      key = MemcacheKeys.multi_key(:custom_translations, self.id, lang)

      MemcacheKeys.fetch(key) { CustomTranslate.cache_hash(lang) }
    end
  end

  def onhold_and_closed_statuses_from_cache
    @onhold_and_closed_statuses_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_onhold_closed_statuses, self.id)
      MemcacheKeys.fetch(key) { Helpdesk::TicketStatus.onhold_and_closed_statuses(self) }
    end
  end

  def donot_stop_sla_statuses_from_cache
    @donot_stop_sla_statuses_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_donot_stop_sla_statuses, self.id)
      MemcacheKeys.fetch(key) { Helpdesk::TicketStatus.donot_stop_sla_statuses(self) }
    end
  end

  def ticket_status_values_from_cache
    @ticket_status_values_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_statuses, self.id)
      MemcacheKeys.fetch(key) { Helpdesk::TicketStatus.where(account_id: id).ticket_statuses.visible.to_a }
    end
  end
  
  def ticket_source_field_from_cache
    ticket_fields_from_cache.detect {|field| field.source_field? }
  end
  
  alias_method :ticket_source_field, :ticket_source_field_from_cache
  
  def translated_ticket_sources
    ticket_sources_from_cache.each_with_object([]) do |src_hash,src_list|
      src_name = src_hash[:default] ? I18n.t(src_hash[:value] , default: src_hash[:value] ) : src_hash[:value]
      default_name = src_hash[:default] ? I18n.t(TicketConstants::SOURCE_NAMES_BY_KEY[src_hash[:choice_id]]) : src_hash[:value]
      src_list << { name: src_name, default_name: default_name, choice_id: src_hash[:choice_id], visible: src_hash[:visible],
        default: src_hash[:default], position: src_hash[:position] }
    end
  end
  
  def clear_ticket_sources_from_cache
    key = MemcacheKeys.key(:ticket_sources, self.id)
    MemcacheKeys.delete_from_cache(key)
    @ticket_sources_from_cache = nil
  end

  def ticket_status_objects_by_key
    @ticket_status_objects_by_key ||= begin
      Hash[ticket_status_values_from_cache.map{|status| [status.status_id, status] }]
    end
  end

  def account_additional_settings_from_cache
    @account_additional_settings_from_cache ||= begin
      key = MemcacheKeys.key(:account_additional_settings, self.id)
      cache_data = MemcacheKeys.get_from_cache(key)
      if cache_data.nil? || cache_data.is_a?(NullObject)
        cache_data = AccountAdditionalSettings.find_by(account_id: self.id)
        Rails.logger.info("AccountAdditionalSettings cache miss for account_id #{id} falling back to DB")
        if cache_data.nil?
          Rails.logger.info("AccountAdditionalSettings data is nil from DB for account #{self.id}, UUID - #{Thread.current[:message_uuid]}. So setting NullObject to cache")
        end
        cache_data, modified_expiry = MemcacheKeys.set_null(cache_data)
        MemcacheKeys.cache(key, cache_data, modified_expiry)
      end
      MemcacheKeys.unset_null(cache_data)
    end
  end

  def user_field_groups_from_cache
    @user_field_groups ||= begin
      key = MemcacheKeys.key(:user_field_groups, id)
      MemcacheKeys.fetch(key) do
        ::UserFieldGroup.where(account_id: id).to_a
      end
    end
  end

  def clear_user_field_groups_from_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:user_field_groups, id))
    @user_field_groups = nil
  end

  def clear_account_additional_settings_from_cache
    Rails.logger.info("AccountAdditionalSettings cache got cleared for account id #{id}")
    key = MemcacheKeys.key(:account_additional_settings, self.id)
    MemcacheKeys.delete_from_cache(key)
    @account_additional_settings_from_cache = nil
  end

  def api_limit_from_cache
    @api_limit_from_cache ||= begin
      key = MemcacheKeys.key(:api_limit, self.id)
      MemcacheKeys.fetch(key) { self.api_limit.to_i }
    end
  end

  def clear_api_limit_cache
    key = MemcacheKeys.key(:api_limit, self.id)
    MemcacheKeys.delete_from_cache key
  end

  def main_portal_from_cache
    @main_portal_cache ||= begin
      key = MemcacheKeys.key(:account_main_portal, id)
      cache_data = MemcacheKeys.get_from_cache(key)
      if cache_data.nil? || cache_data.is_a?(NullObject)
        cache_data = Portal.find_by(main_portal: true, account_id: id)
        if cache_data.nil?
          Rails.logger.info("Main Portal data is nil from DB for account #{id}, UUID - #{Thread.current[:message_uuid]} - Current shard - #{Thread.current[:shard_name_payload]}. So setting NullObject to cache")
        end
        cache_data, modified_expiry = MemcacheKeys.set_null(cache_data)
        MemcacheKeys.cache(key, cache_data, modified_expiry)
      end
      MemcacheKeys.unset_null(cache_data)
    end
  end

  def ticket_types_from_cache
    @ticket_types_from_cache ||= begin
      key = ticket_types_memcache_key
      MemcacheKeys.fetch(key) { Helpdesk::TicketField.where(account_id: id).ticket_fields.type_field.first.picklist_values.to_a }
    end
  end

  def clear_ticket_types_from_cache
    key = MemcacheKeys.key(:account_ticket_types, id)
    MemcacheKeys.delete_from_cache key
  end

  def agents_from_cache
    preload_model = WorkspaceStrategies::Helpers::Agent.fetch('preload_model')
    @agents_from_cache ||= begin
      key = MemcacheKeys.key(:agents, self.id)
      MemcacheKeys.fetch(key) do
        ::Agent.where(account_id: id)
               .joins("INNER JOIN `users` ON `agents`.`user_id` = `users`.`id` AND `agents`.`account_id` = `users`.`account_id`")
               .merge(User.users).where(users: { account_id: id, helpdesk_agent: true, deleted: false }).includes(preload_model).to_a
      end
    end
  end

  def ws_agents_map_from_cache
    @ws_agents_map_from_cache ||= begin
      key = MemcacheKeys.key(:workspace_agents_map, id)

      MemcacheKeys.fetch(key) do
        Account.current.workspaces.visible_include_global.map do |ws|
          [ws.display_id, ws.agents_from_cache.map(&:user_id)]
        end.to_h
      end
    end
  end

  def clear_ws_agents_map_from_cache
    key = MemcacheKeys.key(:workspace_agents_map, id)
    MemcacheKeys.delete_from_cache key
    @ws_agents_map_from_cache = nil
  end

  def deactivated_agents_from_cache
    @deactivated_agents_from_cache ||= begin
      key = MemcacheKeys.key(:deactivated_agents, self.id)
      MemcacheKeys.fetch(key) do
        ::Agent.where(account_id: id)
               .joins("INNER JOIN `users` ON `agents`.`user_id` = `users`.`id` AND `agents`.`account_id` = `users`.`account_id`")
               .all_deactivated_agents.includes(:user).to_a
      end
    end
  end

  def all_agents_from_cache
    @all_agents_from_cache ||= (agents_from_cache + deactivated_agents_from_cache)
  end

  def agents_details_from_cache
    @agents_details_from_cache ||= begin
      key = agents_details_memcache_key
      MemcacheKeys.fetch(key) { ::User.where(account_id: id).users.technicians.select("id,name, string_uc02, email").to_a }
    end
  end  

  def roles_from_cache
    @roles_from_cache ||= begin
      key = MemcacheKeys.key(:account_roles, id)
      MemcacheKeys.fetch(key) { ::Role.where(account_id: id).to_a }
    end
  end

  def clear_roles_from_cache
    key = MemcacheKeys.key(:account_roles, id)
    MemcacheKeys.delete_from_cache(key)
    @roles_from_cache = nil
  end

  def groups_from_cache
    @groups_from_cache ||= begin
      key = groups_memcache_key
      MemcacheKeys.fetch(key) { ::Group.where(account_id: id).groups.exclude_archived_ws.order(:name).to_a }
    end
  end

  def restricted_group_ids_from_cache
    @restricted_group_ids_from_cache ||= begin
      key = MemcacheKeys.key(:account_restricted_group_ids, id)
      MemcacheKeys.fetch(key) { ::Group.where(account_id: id, restricted: true).groups.ids }
    end
  end

  def clear_restricted_group_ids_from_cache
    key = MemcacheKeys.key(:account_restricted_group_ids, id)
    MemcacheKeys.delete_from_cache(key)
    remove_instance_variable(:@restricted_group_ids_from_cache) if defined?(@restricted_group_ids_from_cache)
  end

  def tags_from_cache
    @tags_from_cache ||= begin
      key = MemcacheKeys.key(:account_tags, self.id)
      MemcacheKeys.fetch(key) { Helpdesk::Tag.where(account_id: id).map(&:name) }
    end
  end

  def clear_tags_from_cache
    remove_instance_variable("@tags_from_cache") if instance_variable_defined?("@tags_from_cache")
    key = MemcacheKeys.key(:account_tags, id)
    MemcacheKeys.delete_from_cache(key)
  end

  # Returns a hash where key is feature name and value is true
  def feature_from_cache
    @feature_from_cache ||= begin
      key = MemcacheKeys.key(:features_list, id)
      MemcacheKeys.fetch(key) do
        Features::Feature.where(account_id: id).each_with_object({}) { |f, h| h[f.to_sym] = true }
      end
    end
  end

  def feature_list_from_cache
    @feature_list_from_cache ||= feature_from_cache.keys
  end

  def reset_feature_from_cache_variable
    @feature_from_cache = nil
    @feature_list_from_cache = nil
  end

  def features_included?(feature_name)
    feature_from_cache.key?(feature_name)
  end

  def has_features?(feature_names)
    feature_names.all? { |feature_name| feature_from_cache.key?(feature_name) }
  end

  def features_any?(feature_names)
    feature_names.any? { |feature_name| feature_from_cache.key?(feature_name) }
  end

  # Checks if the account has access to hardware/asset-related ITAM functionality.
  # When D42 is enabled, uses the :hardware_asset_management feature;
  # otherwise falls back to the legacy :cmdb feature.
  def ham_enabled?
    if itam_powered_from_device42?
      features_included?(:hardware_asset_management)
    else
      features_included?(:cmdb)
    end
  end

  # Checks if the account has access to software-related ITAM functionality.
  # When D42 is enabled, uses the :software_asset_management feature;
  # otherwise falls back to the legacy :cmdb feature.
  def sam_enabled?
    if itam_powered_from_device42?
      features_included?(:software_asset_management)
    else
      features_included?(:cmdb)
    end
  end

  # Checks if the account has any ITAM/CMDB functionality enabled.
  # Useful for guards where the code applies to both hardware and software.
  # When D42 is enabled, checks for either :hardware_asset_management or :software_asset_management;
  # otherwise falls back to the legacy :cmdb feature.
  def itam_enabled?
    if itam_powered_from_device42?
      features_included?(:hardware_asset_management) || features_included?(:software_asset_management)
    else
      features_included?(:cmdb)
    end
  end

  def custom_dropdown_fields_from_cache(exclude_archived: false)
    @custom_dropdown_fields_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_custom_dropdown_fields, self.id)
      MemcacheKeys.fetch(key) do
        Helpdesk::TicketField.where(account_id: id).ticket_fields.custom_dropdown_fields.includes(:flexifield_def_entry).group_by(&:state)
      end
    end
    exclude_archived ? @custom_dropdown_fields_from_cache.fetch(Helpdesk::TicketField::FIELD_STATES[:active], []) : @custom_dropdown_fields_from_cache.values.flatten
  end

  def custom_dropdown_choices_hash
    @custom_dropdown_choices_hash ||= custom_dropdown_fields_from_cache.each_with_object({}) do |field, hash|
      hash[field.name] = field.ticket_picklist_value_from_cache.map { |f| f[:value] }
    end
  end

  def custom_multiselect_dropdown_choices_hash
    @custom_multiselect_dropdown_choices_hash ||= ticket_multi_select_fields_from_cache.each_with_object({}) do |(field_name, field), hash|
      hash[field_name] = field.ticket_picklist_value_from_cache.map { |f| f[:display_id] }
    end
  end

  def nested_fields_from_cache(exclude_archived: false)
    @nested_fields_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_nested_fields, self.id)
      MemcacheKeys.fetch(key) do
        Helpdesk::TicketField.where(account_id: id).nested_fields.includes([:nested_ticket_fields, :flexifield_def_entry]).group_by(&:state)
      end
    end
    exclude_archived ? @nested_fields_from_cache.fetch(Helpdesk::TicketField::FIELD_STATES[:active], []) : @nested_fields_from_cache.values.flatten
  end

  # if cache needs to be read again(after clearing) in the same request cycle,
  # additional methods will need to be added to set the below instance variables to nil
  # not adding that now as it is not required
  def event_flexifields_with_ticket_fields_from_cache(exclude_archived: false)
    @event_flexifields_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_event_fields, self.id)
      MemcacheKeys.fetch(key) do
        flexifield_def_entries_grouped_by_state(scoper: :event_fields)
      end
    end
    exclude_archived ? @event_flexifields_from_cache[Helpdesk::TicketField::FIELD_STATES[:active]] : @event_flexifields_from_cache.values.flatten
  end

  def flexifields_with_ticket_fields_from_cache(exclude_archived: false)
    @ticket_flexifields_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_flexifields, self.id)
      MemcacheKeys.fetch(key) do
        flexifield_def_entries_grouped_by_state(scoper: :all)
      end
    end
    exclude_archived ? @ticket_flexifields_from_cache[Helpdesk::TicketField::FIELD_STATES[:active]] : @ticket_flexifields_from_cache.values.flatten
  end

  def flexifield_def_entries_grouped_by_state(scoper: :all)
    def_entries = ::FlexifieldDef.ticket_field_def(self).find_by(account_id: id).flexifield_def_entries.send(scoper).includes([:ticket_field, :nested_ticket_field]).to_a
    def_entries.each_with_object(Helpdesk::TicketField::FIELD_STATES.values.each_with_object({}) { |val, hsh| hsh[val] = [] }) do |def_entry, field_hash|
      field_obj = def_entry.ticket_field || def_entry.nested_ticket_field
      next if field_obj.blank? || field_obj.deleted?
      field_hash[field_obj.state] << def_entry
    end
  end

  def flexifields_names_from_cache(exclude_archived: false)
    @flexifield_names_from_cache ||= flexifields_with_ticket_fields_from_cache(exclude_archived: exclude_archived).each_with_object({}) { |f, obj| obj[f.flexifield_alias.to_sym] = f.flexifield_name }
  end

  def ticket_date_fields_column_to_config_from_cache
    @ticket_date_column_to_config ||= begin
      key = MemcacheKeys.key(:ticket_date_column_to_config, self.id)
      MemcacheKeys.fetch(key) do
        ticket_fields.where(field_type: :custom_date).unscope(:includes).includes(:flexifield_def_entry)
        .each_with_object({}){|field,res| res[field.flexifield_def_entry.flexifield_name] = field.date_only? }
      end
    end
  end

  def ticket_multi_select_fields_from_cache(exclude_archived: false) # hash with key as name as key and value as field object(only multi select fields)
    @ticket_multi_select_fields_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_multi_select_fields, id)
      MemcacheKeys.fetch(key) do
        fields = Account.current.ticket_fields.where({ deleted: false, field_type: 'custom_multi_select_dropdown' }).order(:position)
        fields.each_with_object({ Helpdesk::TicketField::FIELD_STATES[:active] => {}, Helpdesk::TicketField::FIELD_STATES[:archived] => {} }) do |field, hash|
          hash[field.state][field.name] = field
        end
      end
    end
    exclude_archived ? @ticket_multi_select_fields_from_cache[Helpdesk::TicketField::FIELD_STATES[:active]] : @ticket_multi_select_fields_from_cache.values.reduce({}, :merge)
  end

  def clear_ticket_multi_select_fields_from_cache
    key = MemcacheKeys.key(:ticket_multi_select_fields, id)
    MemcacheKeys.delete_from_cache(key)
    @ticket_multi_select_fields_from_cache = nil
  end

  def memoized_ticket_lookup_fields(exclude_archived: false)
    memoize_results("@memoized_#{fetch_type(exclude_archived)}_ticket_lookup_fields".to_sym) do
      fields = exclude_archived ? Account.current.active_ticket_fields_from_cache : Account.current.ticket_fields_from_cache
      fields = fields.select { |field| field.field_type == 'custom_lookup' && field.deleted == false }
      fields.index_by(&:name)
    end
  end

  def ola_policy_enabled?(parent_module_name)
    parent_entity_key = OlaPolicy::Constants::PARENT_ENTITY_VALUE_TO_KEY_MAP[parent_module_name]
    return false unless parent_entity_key
    return @memoized_is_ola_policy_enabled if parent_entity_key.eql?(@memoized_ola_parent_module_key)
    @memoized_ola_parent_module_key = parent_entity_key
    @memoized_is_ola_policy_enabled = Account.current.default_olas.where(parent_entity: parent_entity_key, active: true).exists?
  end

  def find_skill_by_intent_and_entities(intent, entities)
    @skill_id_by_intent_entities_cache ||= {}
    cache_key = MemcacheKeys::SKILL_ID % { account_id: id, intent: intent, entities: entities }
    return @skill_id_by_intent_entities_cache[cache_key] if @skill_id_by_intent_entities_cache.key?(cache_key)

    @skill_id_by_intent_entities_cache[cache_key] = MemcacheKeys.fetch(cache_key) do
      Account.current.skills.find_by(intent: intent, entities: entities)&.id
    end
  end

  def clear_find_skill_by_intent_and_entities(intent, entities)
    cache_key = MemcacheKeys::SKILL_ID % { account_id: id, intent: intent, entities: entities }
    MemcacheKeys.delete_from_cache(cache_key)
    @skill_id_by_intent_entities_cache = nil
  end

  def load_ci_type_fields_from_cache
    @load_ci_type_fields_from_cache ||= begin
      key = MemcacheKeys.key(:ci_type_fields, id)
      MemcacheKeys.fetch(key) do
        field_data = Account.current.ci_type_fields.where(active: true, deleted: false).order(:position)
        field_data
      end
    end
  end

  def ci_type_fields_from_cache
    @ci_type_fields_from_cache ||= load_ci_type_fields_from_cache
  end

  def clear_ci_type_fields_from_cache
    key = MemcacheKeys.key(:ci_type_fields, id)
    MemcacheKeys.delete_from_cache(key)
    @ci_type_fields_from_cache = @load_ci_type_fields_from_cache = nil
  end

  def memoized_ticket_multi_lookup_fields(exclude_archived: false) # hash with key as name as key and value as field object(only multi lookup fields)
    memoize_results("@memoized_#{fetch_type(exclude_archived)}_ticket_multi_lookup_fields".to_sym) do
      fields = exclude_archived ? Account.current.active_ticket_fields_from_cache : Account.current.ticket_fields_from_cache
      fields = fields.select { |field| field.field_type == 'custom_multi_lookup' && field.deleted == false }
      fields.index_by(&:name)
    end
  end

  def memoized_all_ticket_multi_select_fields(exclude_archived: false) # hash with key as preferred_ff_col as key and value as field object(all multi select fields)
    memoize_results("@memoized_#{fetch_type(exclude_archived)}_all_ticket_multi_select_fields".to_sym) do
      fields = exclude_archived ? Account.current.active_ticket_fields_from_cache : Account.current.ticket_fields_from_cache
      fields = fields.select { |field| field.field_type.in?(Import::CustomField::MULTISELECT_TYPES) && field.deleted == false }
      fields.each_with_object({}) { |field, hash| hash[field.prefered_ff_col] = field }
    end
  end

  def memoized_ticket_multi_select_fields # hash with key as preferred_ff_col as key and value as field object(multi dropdown fields)
    @memoized_ticket_multi_select_fields ||= begin
      fields = Account.current.ticket_fields_from_cache.select { |field| field.field_type == 'custom_multi_select_dropdown' && field.deleted == false }
      fields.index_by(&:prefered_ff_col)
    end
  end

  def all_ticket_lookup_fields(exclude_archived: false)
    Account.current.memoized_ticket_multi_lookup_fields(exclude_archived: exclude_archived).merge(Account.current.memoized_ticket_lookup_fields(exclude_archived: exclude_archived))
  end

  def memoized_non_filterable_ticket_fields_by_name(exclude_archived: false)
    memoize_results("@memoized_#{fetch_type(exclude_archived)}_non_filterable_ticket_fields_by_name".to_sym) do
      fields = Account.current.all_ticket_custom_fields(exclude_archived: exclude_archived).select { |field| field.field_type.in?(Import::CustomField::NON_FILTERABLE_FIELD_TYPES) && field.deleted == false }
      fields.index_by(&:name)
    end
  end

  def load_ticket_fields_from_cache
    @load_ticket_fields_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_fields, self.id)
      MemcacheKeys.fetch(key) do
        field_data = Helpdesk::TicketField.where(account_id: id, deleted: false).includes(:nested_ticket_fields).order(:position).group_by(&:state)
        Rails.logger.info("Reloaded field cache data for account_id: #{id}, field_data: #{field_data.values.flatten&.map(&:name)}")
        field_data
      end
    end
  end

  def ticket_fields_from_cache
    @ticket_fields_from_cache ||= load_ticket_fields_from_cache.values.flatten
  end

  def active_ticket_fields_from_cache
    @active_ticket_fields_from_cache ||= load_ticket_fields_from_cache[Helpdesk::TicketField::FIELD_STATES[:active]]
  end

  def memoized_archived_ticket_fields
    @memoized_archived_ticket_fields ||= begin
      fields = Account.current.all_ticket_custom_fields_grouped_by_state[Helpdesk::TicketField::FIELD_STATES[:archived]]
      fields.index_by(&:name)
    end
  end

  def memoized_archived_ticket_fields_by_column_name
    @memoized_archived_ticket_fields_by_column_name ||= begin
      fields = Account.current.all_ticket_custom_fields_grouped_by_state[Helpdesk::TicketField::FIELD_STATES[:archived]]
      fields.index_by { |field| field.column_name || field.prefered_ff_col }
    end
  end

  def all_ticket_fields_from_cache
    @all_ticket_fields_from_cache ||= begin
      key = MemcacheKeys.key(:all_ticket_fields_from_cache, id)
      MemcacheKeys.fetch(key) do
        ticket_fields_only.each_with_object([]) do |ticket_field, fields|
          fields.concat(ticket_field.nested_ticket_fields) if ticket_field.nested_field?
          fields << ticket_field
        end
      end
    end
  end

  def memoized_all_ticket_fields_by_name
    memoize_results("@memoized_all_ticket_fields_by_name") do
      fields = all_ticket_fields_from_cache
      fields.index_by { |field| field.name }
    end
  end

  def clear_ticket_fields_from_cache
    Rails.logger.info("field cache data before drop for account_id: #{id}, field_data: #{ticket_fields_from_cache&.map(&:name)}")
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:ticket_fields, id))
    @ticket_fields_from_cache = @active_ticket_fields_from_cache = @load_ticket_fields_from_cache = nil
    FIELD_CACHE_MAPPING.each do |inst_var, cache_key|
      remove_instance_variable(inst_var) if instance_variable_defined?(inst_var)
      next if cache_key.blank?
      key = MemcacheKeys.key(cache_key.to_sym, id)
      MemcacheKeys.delete_from_cache(key)
    end
  end

  def ticket_fields_from_cache_by_id
    @ticket_fields_from_cache_grouped_by_id ||= begin
      ticket_fields_from_cache.index_by(&:id)
    end
  end

  def ticket_picklist_data_from_cache
    @ticket_picklist_data_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_picklist_data, id)
      MemcacheKeys.fetch(key) do
        choices = Helpdesk::PicklistValue.connection.exec_query("select id, pickable_id, value, display_id, position, pickable_type, api_name from helpdesk_picklist_values where account_id = #{id} order by position asc")
        choices.each_with_object({}) do |choice, picklists_hash|
          choice_key = "#{choice['pickable_id']}_#{choice['pickable_type']}"
          picklists_hash[choice_key] ||= []
          picklists_hash[choice_key] << Helpdesk::FieldChoice.new(choice)
        end
      end
    end
  end

  def category_picklists_from_cache
    @category_picklists_from_cache ||= begin
      key = MemcacheKeys.key(:category_picklist_data, id)
      MemcacheKeys.fetch(key) do
        choices = Itil::SharedPicklistValue.connection.exec_query("select id, shareable_id, shareable_type, value, display_id, position, api_name from itil_shared_picklist_values where account_id = #{id} order by position asc")
        choices.each_with_object({}) do |choice, picklists_hash|
          choice_key = "#{choice['shareable_id']}_#{choice['shareable_type']}"
          picklists_hash[choice_key] ||= []
          picklists_hash[choice_key] << Helpdesk::FieldChoice.new(choice)
        end
      end
    end
  end

  def ticket_picklists_cached_by_pickable
    # level1, level2 pickable
    @ticket_picklists_cached_by_pickable ||= begin
      key = MemcacheKeys.key(:ticket_picklist_data_by_pickable, id)
      MemcacheKeys.fetch(key) do
        choices = Helpdesk::PicklistValue.connection.exec_query("select distinct(a.id), a.pickable_id, a.value, a.display_id, a.position, a.pickable_type, a.api_name from helpdesk_picklist_values a inner join helpdesk_picklist_values b on b.pickable_id = a.id and b.account_id = a.account_id where a.account_id = #{id} and b.pickable_type = 'Helpdesk::PicklistValue'  order by a.position asc")
        choices.each_with_object({}) do |choice, picklists_hash|
          choice_key = "#{choice['id']}_#{choice['pickable_type']}"
          picklists_hash[choice_key] = Helpdesk::FieldChoice.new(choice)
        end
      end
    end
  end

  def clear_picklists_cache
    key = MemcacheKeys.key(:ticket_picklist_data, id)
    MemcacheKeys.delete_from_cache(key)
    key = MemcacheKeys.key(:ticket_picklist_data_by_pickable, id)
    MemcacheKeys.delete_from_cache(key)
    key = MemcacheKeys.key(:category_picklist_data, id)
    MemcacheKeys.delete_from_cache(key)
    @ticket_picklist_data_from_cache = nil
    @ticket_picklists_cached_by_pickable = nil
    @category_picklists_from_cache = nil
  end

  def section_fields_with_field_values_mapping_cache(exclude_archived: false)
    @section_fields_with_field_values_mapping_cache ||= begin
      key = MemcacheKeys.key(:section_fields_with_field_value_mapping, self.id)
      MemcacheKeys.fetch(key) do
        Helpdesk::SectionField.where(account_id: id).section_fields_with_field_values_mapping.group_by { |f| f.base_field&.state }
      end
    end
    exclude_archived ? @section_fields_with_field_values_mapping_cache.fetch(Helpdesk::TicketField::FIELD_STATES[:active], []) : @section_fields_with_field_values_mapping_cache.values.flatten
  end

  def shared_picklist_value_from_cache
    @shared_picklist_value_from_cache ||= begin
      key = MemcacheKeys.key(:shared_picklist_value, id)
      MemcacheKeys.fetch(key) do
        Account.current.category_picklist_values.includes(:sub_picklist_values).collect do |c| { id: c.id, display_id: c.display_id, value: c.value,
        nested_options: c.sub_picklist_values.collect do |c| {id: c.id, display_id: c.display_id, value: c.value, nested_options:
          c.item_picklist_values.collect { |c| {id: c.id, display_id: c.display_id, value: c.value} } } end }
        end
      end
    end
  end

  def clear_shared_picklist_value_from_cache
    shared_picklist_hash = { '@shared_picklist_value_from_cache' => :shared_picklist_value, '@category_picklists_from_cache' => :category_picklist_data }
    shared_picklist_hash.each do |inst_var, cache_key|
      remove_instance_variable(inst_var) if instance_variable_defined?(inst_var)
      next if cache_key.blank?
      key = MemcacheKeys.key(cache_key, id)
      MemcacheKeys.delete_from_cache(key)
    end
  end

  def observer_rules_from_cache
    @observer_rules_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_observer_rules, self.id)
      MemcacheKeys.fetch(key) do
        ::VaRule.where(account_id: id).observer_rules.to_a
      end
    end
  end

   def whitelisted_ip_from_cache
    memoize_results(:@whitelisted_ip_from_cache) do
      key = MemcacheKeys.key(:whitelisted_ip_fields, self.id)
      MemcacheKeys.fetch(key) { ::WhitelistedIp.first }
    end
  end

  def system_user_from_cache
    @system_user_from_cache ||= begin
      key = MemcacheKeys.key(:system_user, id)
      cache_data = MemcacheKeys.get_from_cache(key)
      if cache_data.nil? || cache_data.is_a?(NullObject)
        cache_data = User.find_by(account_id: id, user_role: User::USER_TYPE_CODE[:system_user])
        if cache_data.nil?
          Rails.logger.info("System user data is nil from DB for account #{id}, UUID - #{Thread.current[:message_uuid]}. So setting NullObject to cache")
        end
        cache_data, modified_expiry = MemcacheKeys.set_null(cache_data)
        MemcacheKeys.cache(key, cache_data, modified_expiry)
      end
      MemcacheKeys.unset_null(cache_data)
    end
  end

  def clear_system_user_from_cache
    key = MemcacheKeys.key(:system_user, id)
    MemcacheKeys.delete_from_cache(key)
    @system_user_from_cache = nil
  end

  def agent_names_from_cache
    @agent_names_from_cache ||= begin
      key = MemcacheKeys.key(:agent_names, self.id)
      MemcacheKeys.fetch(key) do
        users.technicians.pluck(:name)
      end
    end
  end

  def api_webhooks_rules_from_cache
    @api_webhooks_rules_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_api_webhooks_rules, self.id)
      MemcacheKeys.fetch(key) do
        ::VaRule.where(account_id: id).api_webhook_rules.to_a
      end
    end
  end

  def helpdesk_permissible_domains_from_cache
    @helpdesk_permissible_domains_from_cache ||= begin
      key = MemcacheKeys.key(:helpdesk_permissible_domains, self.id)
      MemcacheKeys.fetch(key) { self.helpdesk_permissible_domains.pluck(:domain) }
    end
  end

  def clear_helpdesk_permissible_domains_from_cache
    @helpdesk_permissible_domains_from_cache = nil
    key = MemcacheKeys.key(:helpdesk_permissible_domains, self.id)
    MemcacheKeys.delete_from_cache(key)
  end

  def contact_password_policy_from_cache
    @contact_password_policy_from_cache ||= begin
      key = password_policy_memcache_key(PasswordPolicy::USER_TYPE[:contact])
      MemcacheKeys.fetch(key) { PasswordPolicy.where(user_type: PasswordPolicy::USER_TYPE[:contact]).first }
    end
  end

  def agent_password_policy_from_cache
    @agent_password_policy_from_cache ||= begin
      key = password_policy_memcache_key(PasswordPolicy::USER_TYPE[:agent])
      MemcacheKeys.fetch(key) { PasswordPolicy.where(user_type: PasswordPolicy::USER_TYPE[:agent]).first }
    end
  end

  def clear_contact_password_policy_from_cache
    key = password_policy_memcache_key(PasswordPolicy::USER_TYPE[:contact])
    MemcacheKeys.delete_from_cache(key)
  end

  def clear_agent_password_policy_from_cache
    key = password_policy_memcache_key(PasswordPolicy::USER_TYPE[:agent])
    MemcacheKeys.delete_from_cache(key)
  end

  def custom_mailbox_errors?
    key = MemcacheKeys.key(:custom_mailbox_error_status, self.id) 
    MemcacheKeys.fetch(key) { imap_mailboxes.errors.present? || (Account.current.custom_mailbox_enhancements? && smtp_mailboxes.errors.present?) }
  end

  def ws_specific_custom_mailbox_errors
    key = MemcacheKeys.key(:ws_custom_mailbox_error_status, id)
    MemcacheKeys.fetch(key) do
      email_config_ids = imap_mailboxes.errors.pluck(:email_config_id) | smtp_mailboxes.errors.pluck(:email_config_id)
      all_email_configs.where(id: email_config_ids).pluck(:workspace_id)
    end
  end

  # Returns a hash where key is notification type and value is boolean(enabled/disabled)
  def agent_notifications_cache
    key = MemcacheKeys.key(:agent_notification, self.id)
    MemcacheKeys.fetch(key) do
      self.email_notifications.select(:agent_notification, :notification_type)
          .where(notification_type: EmailNotification::CACHED_NOTIFICATION_TYPES)
          .each_with_object({}) { |en, hsh| hsh[en.notification_type] = en.agent_notification }
    end
  end

  def ticket_sources_from_cache
    @ticket_sources_from_cache ||= begin
      key = MemcacheKeys.key(:ticket_sources, self.id)
      MemcacheKeys.fetch(key) do
        Helpdesk::TicketSource.where(account_id: id).ticket_sources.to_a.presence || (TicketConstants::SOURCES.each_with_object([]).with_index(1) do |(src, src_list), pos|
            src_list << { value: I18n.t(src[1], locale: I18n.default_locale), choice_id: src[2], default: true,position: pos,
              visible: ( src[3].blank? ? true : features_included?(src[3]) ) }
          end )
      end
    end
  end

  # this has both custom Helpdesk::TicketFields and custom Helpdesk::NestedTicketField in a single array with all input fields
  def all_ticket_custom_fields(exclude_archived: false)
     all_ticket_custom_fields_grouped_by_state
     exclude_archived ? @all_ticket_custom_fields[Helpdesk::TicketField::FIELD_STATES[:active]] : @all_ticket_custom_fields.values.flatten
  end

  def all_ticket_custom_fields_grouped_by_state
    @all_ticket_custom_fields ||= begin
      key = MemcacheKeys.key(:all_ticket_custom_fields, id)
      MemcacheKeys.fetch(key) do
        fields = Helpdesk::TicketField::FIELD_STATES.values.each_with_object({}) { |val, hsh| hsh[val] = [] }
        Helpdesk::TicketField.where(account_id: id).where(deleted: false, parent_id: nil).all_custom_fields.includes(:flexifield_def_entry, nested_ticket_fields: :flexifield_def_entry).order(:position).each do |ticket_field|
          fields[ticket_field.state].concat(ticket_field.nested_ticket_fields)
          fields[ticket_field.state] << ticket_field
        end
        fields
       end
    end
  end

  def clear_all_ticket_custom_fields
    key = MemcacheKeys.key(:all_ticket_custom_fields, id)
    MemcacheKeys.delete_from_cache(key)
    @all_ticket_custom_fields = nil
  end

  def ubx_vendor_id_from_cache
    @ubx_vendor_id ||= begin
      key = MemcacheKeys.key(:ubx_vendor_id, id)
      MemcacheKeys.fetch(key) do
        Billing::Service::SubscriptionService.ubx_vendor_id
      end
    rescue
      nil
    end
  end

  def clear_ubx_vendor_id_from_cache
    key = MemcacheKeys.key(:ubx_vendor_id, id)
    MemcacheKeys.delete_from_cache(key)
    @ubx_vendor_id = nil
  end

  def partner_migrations_from_cache
    @partner_migrations ||= begin
      key = MemcacheKeys.key(:partner_migrations, id)
      MemcacheKeys.fetch(key) { PartnerMigration.all }
    end
  end

  def restricted_workspace_ids_from_cache
    @restricted_workspace_ids ||= begin
      key = MemcacheKeys.key(:restricted_workspace_ids, id)
      MemcacheKeys.fetch(key) { Workspace.where(restricted: true).pluck(:display_id) }
    end
  end

  def workspaces_from_cache
    @workspace_from_cache ||= begin
      key = MemcacheKeys.key(:account_workspaces, id)
      MemcacheKeys.fetch(key) { Account.current.workspaces_from_db }
    end
  end

  def all_ws_from_cache_by_display_id # includes archived workspaces
    @all_ws_from_cache_by_display_id ||= begin
      key = MemcacheKeys.key(:all_workspaces, id)
      all_workspaces = MemcacheKeys.fetch(key) { Workspace.all }
      all_workspaces.index_by(&:display_id)
    end
  end

  def workspaces_from_cache_by_display_ids
    @workspaces_from_cache_by_display_ids ||= begin
      workspaces_from_cache.index_by(&:display_id)
    end
  end

  def workspaces_from_cache_by_name
    @workspaces_from_cache_by_name ||= begin
      workspaces_from_cache.index_by(&:name)
    end
  end

  def clear_workspaces_from_cache
    key = MemcacheKeys.key(:account_workspaces, id)
    MemcacheKeys.delete_from_cache(key)
    all_ws_key = MemcacheKeys.key(:all_workspaces, id)
    MemcacheKeys.delete_from_cache(all_ws_key)
    clear_global_workspace_cache
    remove_instance_variable("@all_ws_from_cache_by_display_id") if instance_variable_defined?("@all_ws_from_cache_by_display_id")
    remove_instance_variable("@workspace_from_cache") if instance_variable_defined?("@workspace_from_cache")
    remove_instance_variable("@workspaces_from_cache_by_display_ids") if instance_variable_defined?("@workspaces_from_cache_by_display_ids")
    remove_instance_variable("@workspaces_from_cache_by_name") if instance_variable_defined?("@workspaces_from_cache_by_name")
    clear_restricted_workspace_ids_from_cache
  end

  def clear_restricted_workspace_ids_from_cache
    key = MemcacheKeys.key(:restricted_workspace_ids, id)
    MemcacheKeys.delete_from_cache(key)
    remove_instance_variable('@restricted_workspace_ids') if instance_variable_defined?('@restricted_workspace_ids')
  end

  def ws_logo_from_cache
    @ws_logo_from_cache ||= begin
      key = MemcacheKeys.key(:account_workspace_logos, id)
      MemcacheKeys.fetch(key, Workspace::ACCOUNT_WORKSPACE_LOGO_EXPIRY) do
        ws_logo_hsh = Account.current.workspaces.visible_include_global.includes(:workspace_logo).each_with_object([]) do |ws, res|
          res.push({ display_id: ws.display_id, logo_id: ws.logo_id, name: ws.name, workspace_logo: ws.logo_url, logo_present: ws.workspace_logo.present?, logo_icon: ws.logo_icon})
        end
        ws_logo_hsh.index_by { |ws| ws[:display_id] }
      end
    end
  end

  def archived_ws_ids_from_cache
    @archived_ws_ids ||= begin
                           key = MemcacheKeys.key(:archived_ws_ids, id)
                           MemcacheKeys.fetch(key) { Account.current.workspaces.archived.pluck(:display_id) }
                         end
  end

  def clear_archived_ws_ids_from_cache
    key = MemcacheKeys.key(:archived_ws_ids, id)
    MemcacheKeys.delete_from_cache(key)
    remove_instance_variable("@archived_ws_ids") if instance_variable_defined?("@archived_ws_ids")
  end

  def inactive_ws_ids_from_cache
    @inactive_ws_ids ||= begin
      key = MemcacheKeys.key(:inactive_ws_ids, id)
      MemcacheKeys.fetch(key) { Account.current.workspaces.inactive.pluck(:display_id) }
    end
  end

  def clear_inactive_ws_ids_from_cache
    key = MemcacheKeys.key(:inactive_ws_ids, id)
    MemcacheKeys.delete_from_cache(key)
    remove_instance_variable("@inactive_ws_ids") if instance_variable_defined?("@inactive_ws_ids")
  end

  def clear_ws_logo_from_cache
    remove_instance_variable(:@ws_logo_from_cache) if defined?(@ws_logo_from_cache)
    key = MemcacheKeys.key(:account_workspace_logos, id)
    MemcacheKeys.delete_from_cache(key)
  end

  def entities_from_cache
    @entities_from_cache ||= begin
      key = MemcacheKeys.key(:account_entities, id)
      MemcacheKeys.fetch(key) { entities.visible }
    end
  end

  def all_entities_from_cache
    @all_entities_from_cache ||= begin
      key = MemcacheKeys.key(:all_entities, id)
      MemcacheKeys.fetch(key) { entities }
    end
  end

  def all_entities_from_cache_by_display_ids
    @all_entities_from_cache_by_display_ids ||= all_entities_from_cache.index_by(&:display_id)
  end

  def entities_from_cache_by_display_ids
    @entities_from_cache_by_display_ids ||= entities_from_cache.index_by(&:display_id)
  end

  def global_entity_from_cache
    @global_entity ||= begin
      key = MemcacheKeys.key(:global_entity, id)
      MemcacheKeys.fetch(key) { entities.find_by(display_id: Entity::Constants::GLOBAL_ENTITY_DISPLAY_ID) }
    end
  end

  def entity_logos_from_cache
    @entity_logos_from_cache ||= begin
      key = MemcacheKeys.key(:account_entity_logos, id)
      MemcacheKeys.fetch(key, Entity::Constants::ENTITY_LOGO_EXPIRY) do
        logo_hsh = entities.visible.includes(:entity_logo).each_with_object([]) do |entity, res|
          res.push({ display_id: entity.display_id, logo_id: entity.logo_id, name: entity.name, entity_logo: entity.logo_url, logo_present: entity.entity_logo.present?, logo_icon: entity.logo_icon })
        end
        logo_hsh.index_by { |entity| entity[:display_id] }
      end
    end
  end

  def clear_entities_from_cache
    key = MemcacheKeys.key(:account_entities, id)
    MemcacheKeys.delete_from_cache(key)
    all_key = MemcacheKeys.key(:all_entities, id)
    MemcacheKeys.delete_from_cache(all_key)
    remove_instance_variable("@entities_from_cache") if instance_variable_defined?("@entities_from_cache")
    remove_instance_variable("@all_entities_from_cache") if instance_variable_defined?("@all_entities_from_cache")
    remove_instance_variable("@all_entities_from_cache_by_display_ids") if instance_variable_defined?("@all_entities_from_cache_by_display_ids")
    remove_instance_variable("@entities_from_cache_by_display_ids") if instance_variable_defined?("@entities_from_cache_by_display_ids")
  end

  def clear_entity_logo_from_cache
    remove_instance_variable(:@entity_logos_from_cache) if defined?(@entity_logos_from_cache)
    key = MemcacheKeys.key(:account_entity_logos, id)
    MemcacheKeys.delete_from_cache(key)
  end

  def formserv_module_configuration_from_cache(module_name)
    @formserv_module_configuration_cache ||= {}

    @formserv_module_configuration_cache[module_name] ||= begin
                                                            key = MemcacheKeys.multi_key(:formserv_module_configuration, id, module_name)
                                                            MemcacheKeys.fetch(key) { FormservModuleConfiguration.find_by(module_name: module_name, account_id: id) }
                                                          end
  end

  def clear_formserv_module_configuration_from_cache(module_name)
    key = MemcacheKeys.multi_key(:formserv_module_configuration, id, module_name)
    MemcacheKeys.delete_from_cache(key)
    @formserv_module_configuration_cache = nil
  end

  ::Archival::ArchivalConstants::ARCHIVED_ENTITIES.each do |entity_name|
    define_method("#{entity_name}_archival_lego_entityid_from_cache") do
      return if !Account.current.safe_send("#{entity_name}_archival?")
      return instance_variable_get("@account_#{entity_name}_archival_entity_id") if instance_variable_defined?("@account_#{entity_name}_archival_entity_id")
      key = MemcacheKeys.key("account_#{entity_name}_archival_entity_id".to_sym, id)
      formid_val = MemcacheKeys.fetch(key) { Account.current.service_forms.find_by(module_id: FormService::Constants::FORM_MODULES["#{entity_name}_archival".to_sym])&.service_form_id }
      instance_variable_set("@account_#{entity_name}_archival_entity_id", formid_val) if formid_val.present?
    end
  end

  ::Archival::ArchivalConstants::ARCHIVED_ENTITIES.each do |entity_name|
    define_method("clear_#{entity_name}_archival_lego_entityid_from_cache") do
      remove_instance_variable("@account_#{entity_name}_archival_entity_id") if instance_variable_defined?("@account_#{entity_name}_archival_entity_id")
      key = MemcacheKeys.key("account_#{entity_name}_archival_entity_id".to_sym, id)
      MemcacheKeys.delete_from_cache(key)
    end
  end

  private

    def ticket_types_memcache_key
      MemcacheKeys.key(:account_ticket_types, self.id)
    end

    def agents_details_memcache_key
      MemcacheKeys.key(:account_agents_details, self.id)
    end

    def groups_memcache_key
      MemcacheKeys.key(:account_groups, self.id)
    end

    def password_policy_memcache_key(user_type)
      MemcacheKeys.multi_key(:account_password_policy, self.id, user_type)
    end

    def fetch_type(exclude_archived)
      exclude_archived ? :active : :all
    end
end
