module Cache::Memcache::Itil::Account
  include Contract::Cache::ContractType
  include Cache::Memcache::Itil::KeyConstants
  include Cache::Memcache::Itil::Announcement
  include Cache::Memcache::WorkspaceForm
  include Cache::Memcache::EntityFormCache


  CHANGE_MEMOIZE_VARIABLES = %w(@cached_change_fields @memoized_change_multi_lookup_fields @memoized_all_change_multi_select_fields @memoized_change_lookup_fields @memoized_change_multi_select_fields @cached_all_change_fields @memoized_all_change_fields_by_name @memoized_all_change_fields_by_colname)

  def agents_with_priv(priv)
    agents_with_privileges = (agents_from_cache || []).collect{|a| a.user if a.user.privilege?(priv)}.compact
    agents_with_privileges
  end

  [:problem, :release].each do |model|
    define_method("#{model}_fields_from_cache") do
      log_fields_cache_usage(model) rescue nil
      memoize_results("@cached_#{model}_fields") do
        key = MemcacheKeys.key(MOD_FIELDS[model], self.id)
        MemcacheKeys.fetch(key) do
          Itil.const_get("#{model.capitalize}Field").where(account_id: id).public_send("#{model}_fields").visible.includes(:nested_fields).to_a
        end
      end
    end

    define_method("clear_#{model}_fields_from_cache") do
      key = MemcacheKeys.key(MOD_FIELDS[model], id)
      MemcacheKeys.delete_from_cache(key)
      all_fields = MemcacheKeys.key(ALL_MOD_FIELDS[model], id)
      MemcacheKeys.delete_from_cache(all_fields)
      remove_instance_variable("@cached_#{model}_fields") if instance_variable_defined?("@cached_#{model}_fields")
      remove_instance_variable("@memoized_all_#{model}_fields_by_name") if instance_variable_defined?("@memoized_all_#{model}_fields_by_name")
      remove_instance_variable("@memoized_all_#{model}_fields_by_colname") if instance_variable_defined?("@memoized_all_#{model}_fields_by_colname")
    end
  end

  def change_fields_from_cache(with_content = false)
    @cached_change_fields ||= begin
                                key = MemcacheKeys.key(MOD_FIELDS[:change], id)
                                MemcacheKeys.fetch(key) do
                                  Itil::ChangeField.where(account_id: id).change_fields.visible.includes(:nested_fields).to_a
                                end
                              end
    @cached_change_fields.select { |field| with_content ? true : !field.content_field? }
  end

  [:change, :problem, :release].each do |model|
    define_method("#{model}_observer_rules_from_cache") do
      memoize_results("@cached_#{model}_observer_rules") do
        key = MemcacheKeys.key(MOD_OBSERVER_RULES[model], self.id)
        MemcacheKeys.fetch(key) do
          Itil::VaRule.where(account_id: id).public_send("#{model}_observer_rules").to_a
        end
      end
    end

    define_method("custom_#{model}_dropdown_fields_from_cache") do
      log_fields_cache_usage(model) rescue nil
      memoize_results("@cached_#{model}_dropdown_fields") do
        key = MemcacheKeys.key(MOD_DROPDOWN_FIELDS[model], self.id)
        MemcacheKeys.fetch(key) do
          Itil.const_get("#{model.capitalize}Field").where(account_id: id).public_send("#{model}_fields").custom_dropdown_fields.visible.to_a
        end
      end
    end

    define_method("#{model}_nested_fields_from_cache") do
      log_fields_cache_usage(model) rescue nil
      memoize_results("@cached_#{model}_nested_fields") do
        key = MemcacheKeys.key(MOD_NESTED_FIELDS[model], self.id)
        MemcacheKeys.fetch(key) do
          Itil.const_get("#{model.capitalize}Field").where(account_id: id).public_send("#{model}_fields").nested_custom_fields.visible.includes(:nested_fields).to_a
        end
      end
    end

    define_method("custom_#{model}_date_fields_from_cache") do
      log_fields_cache_usage(model) rescue nil
      memoize_results("@cached_#{model}_date_fields") do
        key = MemcacheKeys.key(MOD_DATE_FIELDS[model], self.id)
        MemcacheKeys.fetch(key) do
          Itil.const_get("#{model.capitalize}Field").where(account_id: id).public_send("#{model}_fields").custom_date_fields.visible.to_a
        end
      end
    end
  end

  def change_planning_fields_from_cache
    memoize_results("@cached_change_planning_fields") do
      key = MemcacheKeys.key(:change_planning_fields, self.id)
      MemcacheKeys.fetch(key) do
        Itil::ChangeAnalysisField.where(account_id: id).change_planning_fields.to_a
      end
    end
  end
  alias_method :change_analysis_fields_from_cache, :change_planning_fields_from_cache

  def clear_change_planning_fields_from_cache
    remove_instance_variable(:@cached_change_planning_fields) if defined?(@cached_change_planning_fields)
    key = MemcacheKeys.key(:change_planning_fields, self.id)
    MemcacheKeys.delete_from_cache(key)
  end
  alias_method :clear_change_analysis_fields_from_cache, :clear_change_planning_fields_from_cache

  def change_multi_select_fields_from_cache
    @change_multi_select_fields_from_cache ||= begin
        key = MemcacheKeys.key(:change_multi_select_fields, id)
        MemcacheKeys.fetch(key) do
          fields = Account.current.change_fields.where({ deleted: false, field_type: 'custom_multi_select_dropdown' }).order(:position)
          fields.each_with_object({}) { |field, hash| hash[field.name] = field }
        end
      end
  end

  def clear_change_multi_select_fields_from_cache
    key = MemcacheKeys.key(:change_multi_select_fields, id)
    MemcacheKeys.delete_from_cache(key)
    @change_multi_select_fields_from_cache = nil
  end

  def cached_asset_states
    @ci_asset_states ||= MemcacheKeys.fetch(MemcacheKeys.key(:ci_asset_states, Account.current.id)) do
      Cmdb::CiTypeFieldValues.fetch_ci_asset_states(Account.current).to_h
    end
  end

  def clear_asset_states_from_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:ci_asset_states, Account.current.id))
    @ci_asset_states = nil
  end

  CMDB_FIELD_TYPES_FOR_CACHE = ["default_serial_number", "default_asset_state", "default_instance_id",
    "default_volume_id", "default_instance_name"].deep_freeze
  private_constant :CMDB_FIELD_TYPES_FOR_CACHE
  
  def cmdb_fields_from_cache
    key = MemcacheKeys::CMDB_DISCOVERY_FIELDS % {:account_id => self.id}
    MemcacheKeys.fetch(key) do
      # Fetching fields of hardware and aws asset types only to support AWS discovery and serial number validation
      ci_type_ref_ids = [Cmdb::CmdbConstants::CI_TYPES[:hardware], Cmdb::CmdbConstants::CI_TYPES[:ec2], Cmdb::CmdbConstants::CI_TYPES[:ebs], Cmdb::CmdbConstants::CI_TYPES[:rds]]
      ci_type_ids = Cmdb::CiType.ci_types_by_ref_id_cache.select { |ref_id, _citype| ci_type_ref_ids.include?(ref_id) }.values.map(&:id)
      Cmdb::CiTypeField.where(account_id: id, ci_type_id: ci_type_ids, field_type: CMDB_FIELD_TYPES_FOR_CACHE).index_by { |field| field.field_type.to_sym }
    end
  end

  def priority_matrix_values_from_cache
    @priority_matrix_values ||= MemcacheKeys.fetch(MemcacheKeys.key(:priority_matrix, self.id)) { PriorityMatrix.first }
  end
  
  def installed_apps_from_cache
    memoize_results(:@cached_installed_apps) do
      key = MemcacheKeys.key(:installed_apps, self.id)
      MemcacheKeys.fetch(key) do
        Integrations::InstalledApplication.where(account_id: id).includes(:application).each_with_object({}) do |v, h|
          h[v.application.name.to_sym] = v
        end
      end
    end
  end

  def installed_app_data(app_name)
    @installed_apps ||= installed_apps_from_cache
    @installed_apps[app_name.to_sym]
  end

  def subscription_from_cache
    @subscription_from_cache ||= Subscription.fetch_by_account_id(self.id)
  end

  def clear_subscription_from_cache
    key = MemcacheKeys.key(:account_subscription, id)
    MemcacheKeys.delete_from_cache(key)
    @subscription_from_cache = nil
  end

  def addons_from_cache # use it only for UBX onboarded Accounts
    @addons_from_cache ||= begin
     key = MemcacheKeys.key(:subscription_addons, id)
     MemcacheKeys.fetch(key) do
       {}.tap do |result|
         addons = subscription.addons.where('subscription_addon_mappings.account_id': id)
         addon_mappings = subscription.subscription_addon_mappings.where(account_id: id)
         addon_mappings.each do |addon_mapping|
           if (addon = addons.detect { |a| a.id == addon_mapping.subscription_addon_id })
             result[addon.billing_addon_id] = {quantity: addon_mapping.quantity, addon_object: addon}
           end
         end
       end
     end
   end
  end

  def clear_addons_from_cache
     key = MemcacheKeys.key(:subscription_addons, id)
     MemcacheKeys.delete_from_cache(key)
     @addons_from_cache = nil
  end

  def onboarding_groups_from_cache
    key = MemcacheKeys.key(:emp_onboarding_group, id)
    MemcacheKeys.fetch(key) { employee_onboarding_form.form_data[:groups] }
  end
  
  def clear_onboarding_groups_from_cache
    key = MemcacheKeys.key(:emp_onboarding_group, id)
    MemcacheKeys.delete_from_cache key
  end

  def onboarding_actors_from_cache
    @onboarding_actors_from_cache ||= begin
      key = MemcacheKeys.key(:onboarding_actors, id)
      MemcacheKeys.fetch(key) do
        employee_onboarding_form.active_users
      end
    end
  end

  def clear_offboarding_actors_from_cache(form)
    key = MemcacheKeys.multi_key(:offboarding_actors, form.id, id)
    MemcacheKeys.delete_from_cache(key)
    memoize_variable = "@#{FormService::Constants::OFFBOARDING_FORM_TO_ID_MAP.key(form.module_id)}_actors_from_cache"
    remove_instance_variable(memoize_variable) if instance_variable_defined?(memoize_variable)
  end

  def offboarding_groups_from_cache
    key = MemcacheKeys.key(:emp_offboarding_group, id)
    MemcacheKeys.fetch(key) { employee_offboarding_form.form_data[:groups] }
  end

  def clear_offboarding_groups_from_cache
    key = MemcacheKeys.key(:emp_offboarding_group, id)
    MemcacheKeys.delete_from_cache key
  end

  def offboarding_actors_from_cache(form)
    memoize_results("@#{FormService::Constants::OFFBOARDING_FORM_TO_ID_MAP.key(form.module_id)}_actors_from_cache") do
      key = MemcacheKeys.multi_key(:offboarding_actors, form.id, id)
      MemcacheKeys.fetch(key) do
        form.active_users
      end
    end
  end

  def clear_onboarding_actors_from_cache
    key = MemcacheKeys.key(:onboarding_actors, id)
    MemcacheKeys.delete_from_cache(key)
    @onboarding_actors_from_cache = nil
  end

  def memoize_results(key)
    return instance_variable_get(key) if instance_variable_defined?(key)
    instance_variable_set key, yield
  end

  # Employee Onboarding kits cache
  def kits_index_from_cache
    @kits_index_from_cache ||= begin
      key = MemcacheKeys.key(:onboarding_kits, id)
      MemcacheKeys.fetch(key) do
        result = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }

        onboarding_kits.each do |kit|
          result[kit.actor_id][:default] = [] if result[kit.actor_id][:default].is_a?(Hash)
          condition_fields = kit.conditions['data']
          condition_fields.each do |cond|
            field = cond['field']
            operator = FormService::EmpOnboardingConstants.const_get(cond['operator'].upcase)
            cond['value'].each { |val| result[kit.actor_id][field][operator][val].empty? ? result[kit.actor_id][field][operator][val] = Array(kit.id) : result[kit.actor_id][field][operator][val] << kit.id }
          end
          result[kit.actor_id][:default] << kit.id if condition_fields.blank?
        end
        remove_default_proc(result) # reset the dynamic hashing. Else read would still add new keys
        result
      end
    end
  end

  def clear_kits_index_from_cache
    key = MemcacheKeys.key(:onboarding_kits, id)
    MemcacheKeys.delete_from_cache(key)
    @kits_index_from_cache = nil
  end

  def memoized_all_change_multi_select_fields # hash with key as column name as key and value as field object(all multi select fields)
    @memoized_all_change_multi_select_fields ||= begin
      fields = Account.current.change_fields_from_cache.select { |field| field.field_type.in?(Import::CustomField::MULTISELECT_TYPES) && field.deleted == false }
      fields.each_with_object({}) { |field, hash| hash[field.prefered_ff_col] = field }
    end
  end

  def memoized_change_multi_lookup_fields
    @memoized_change_multi_lookup_fields ||= begin
      fields = Account.current.change_fields_from_cache.select { |field| field.field_type == 'custom_multi_lookup' && field.deleted == false }
      fields.each_with_object({}) { |field, hash| hash[field.name] = field }
    end
  end

  def memoized_change_lookup_fields
    @memoized_change_lookup_fields ||= begin
      fields = Account.current.change_fields_from_cache.select { |field| field.field_type == 'custom_lookup' && field.deleted == false }
      fields.each_with_object({}) { |field, hash| hash[field.name] = field }
    end
  end

  def memoized_all_change_multi_select_fields
    @memoized_all_change_multi_select_fields ||= begin
      fields = Account.current.change_fields_from_cache.select { |field| field.field_type.in?(Import::CustomField::MULTISELECT_TYPES) && field.deleted == false }
      fields.each_with_object({}) { |field, hash| hash[field.prefered_ff_col] = field }
    end
  end

  def memoized_change_multi_select_fields # hash with key as preferred_ff_col as key and value as field object(multi dropdown fields)
    @memoized_change_multi_select_fields ||= begin
      fields = Account.current.change_fields_from_cache.select { |field| field.field_type == 'custom_multi_select_dropdown' && field.deleted == false }
      fields.index_by(&:prefered_ff_col)
    end
  end

  # :nocov:
  # remove this unused function. This was originally added in https://github.com/freshdesk/itildesk/pull/15832/ and looks unused now
  def memoized_lookup_fields # hash with key as preferred_ff_col as key
    @memoized_lookup_fields ||= begin
      fields = Account.current.change_fields_from_cache.select { |field| field.field_type == 'custom_lookup' && field.deleted == false }
      fields.index_by(&:prefered_ff_col)
    end
  end
  # :nocov:

  def all_change_lookup_fields
    Account.current.memoized_change_multi_lookup_fields.merge(Account.current.memoized_change_lookup_fields)
  end

  [:problem, :change, :release].each do |model|
    define_method("all_#{model}_fields_from_cache") do
      log_fields_cache_usage(model) rescue nil
      memcache_key = MemcacheKeys.key(ALL_MOD_FIELDS[model], id)
      memoize_variable = "@cached_all_#{model}_fields"
      memoize_results(memoize_variable) do
        MemcacheKeys.fetch(memcache_key) do
          Itil.const_get("#{model.capitalize}Field").where(account_id: id).public_send("#{model}_fields").visible.includes(:nested_fields).each_with_object([]) do |mod_field, fields|
            fields.concat(mod_field.nested_fields)
            fields << mod_field
          end
        end
      end
    end

    define_method("memoized_all_#{model}_fields_by_name") do
      log_fields_cache_usage(model) rescue nil
      memoize_results("@memoized_all_#{model}_fields_by_name") do
        fields = safe_send("all_#{model}_fields_from_cache")
        fields.index_by { |field| field.name }
      end
    end

    define_method("memoized_all_#{model}_fields_by_colname") do
      log_fields_cache_usage(model) rescue nil
      memoize_results("@memoized_all_#{model}_fields_by_colname") do
        fields = safe_send("all_#{model}_fields_from_cache").select { |field| field.column_name }
        fields.index_by { |field| field.column_name }
      end
    end
  end

  def clear_change_fields_from_cache
    key = MemcacheKeys.key(:change_fields, id)
    MemcacheKeys.delete_from_cache(key)
    all_fields = MemcacheKeys.key(ALL_MOD_FIELDS[:change], id)
    MemcacheKeys.delete_from_cache(all_fields)
    CHANGE_MEMOIZE_VARIABLES.each do |memoize_variable|
      remove_instance_variable(memoize_variable) if instance_variable_defined?(memoize_variable)
    end
  end

  def global_workspace_from_cache
    @global_workspace ||= begin
      key = MemcacheKeys.key(:global_workspace, Account.current.id)
      MemcacheKeys.fetch(key) { Workspace.find_by(account_id: id, template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE) }
    end
  end

  def clear_global_workspace_cache
    key = MemcacheKeys.key(:global_workspace, Account.current.id)
    MemcacheKeys.delete_from_cache(key)
    remove_instance_variable(:@global_workspace) if instance_variable_defined?(:@global_workspace)
  end

  def task_fields_from_cache(parent_model)
    key = MemcacheKeys.key(TASKABLE_FIELD_MAP[parent_model.to_sym], Account.current.id)
    MemcacheKeys.fetch(key) do
      Account.current.safe_send("#{parent_model}_task_form").active_fields
    end
  end

  def clear_task_fields_from_cache(parent_model)
    key = MemcacheKeys.key(TASKABLE_FIELD_MAP[parent_model.to_sym], Account.current.id)
    MemcacheKeys.delete_from_cache(key)
    remove_instance_variable("@translated_#{parent_model}_task_statuses") if instance_variable_defined?("@translated_#{parent_model}_task_statuses")
    key = MemcacheKeys.key("#{parent_model}_task_form_all_fields".to_sym, Account.current.id)
    MemcacheKeys.delete_from_cache(key)
  end

  def cmdb_application_custom_fields_from_cache
    key = MemcacheKeys.key(:cmdb_application_custom_fields, Account.current.id)
    MemcacheKeys.fetch(key) do
      Account.current.cmdb_application_form.custom_fields
    end
  end

  def clear_cmdb_application_custom_fields_from_cache
    key = MemcacheKeys.key(:cmdb_application_custom_fields, Account.current.id)
    MemcacheKeys.delete_from_cache(key)
  end

  def vendor_custom_fields_from_cache
    key = MemcacheKeys.key(:vendor_custom_fields, Account.current.id)
    MemcacheKeys.fetch(key) do
      Account.current.vendor_form.custom_fields
    end
  end

  def clear_vendor_custom_fields_from_cache
    key = MemcacheKeys.key(:vendor_custom_fields, Account.current.id)
    MemcacheKeys.delete_from_cache(key)
  end

  def task_statuses_from_cache(parent_model)
    task_fields_from_cache(parent_model).detect { |fld| fld.name == 'status' && !fld.custom }.choices
  end

  def translated_task_statuses(parent_model)
    memoize_results("@translated_#{parent_model}_task_statuses") do
      Account.current.task_statuses_from_cache(parent_model).index_by { |st| st.id.to_i }
    end
  end

  def trial_addons_from_cache
    @trial_addons_from_cache ||= begin
                                   key = MemcacheKeys.key(:trial_addons, id)
                                   MemcacheKeys.fetch(key) do
                                     subscription_trial_addons_entity_ids = subscription_trials.active_trial_addons.pluck(:entity_id)
                                     subscription.addons.where(id: subscription_trial_addons_entity_ids)
                                   end
                                 end
  end

  def clear_trial_addons_from_cache
    key = MemcacheKeys.key(:trial_addons, id)
    MemcacheKeys.delete_from_cache(key)
    @trial_addons_from_cache = nil
  end

  [:change, :problem].each do |mod|

    define_method "#{mod}_status_id_by_sla_timer_from_cache" do
      log_fields_cache_usage(mod) rescue nil
      key = MemcacheKeys.key(:"#{mod}_status_id_by_sla_timer", id)
      memoize_results("@_#{mod}_status_id_by_sla_timer_from_cache") do
        MemcacheKeys.fetch(key) { safe_send("#{mod}_statuses").visible.status_id_by_sla_timer }
      end
    end

    define_method "clear_#{mod}_status_id_by_sla_timer_cache" do
      key = MemcacheKeys.key(:"#{mod}_status_id_by_sla_timer", id)
      MemcacheKeys.delete_from_cache(key)
      ins_variable = "@_#{mod}_status_id_by_sla_timer_from_cache"
      remove_instance_variable(ins_variable) if instance_variable_defined?(ins_variable)
    end
  end

  private

  def remove_default_proc(result)
    result.each do |_key, value|
      if value.is_a?(Hash)
        value.default = nil
        remove_default_proc(value)
      end
    end
    result.default = nil
  end

  def log_fields_cache_usage(module_name)
    return if Rails.env.production? || module_name != :problem

    caller_location = caller_locations(2, 1).first
    # rubocop:disable Cop/CopDisableFinder, Rails/FilePath
    file_path = caller_location.path.sub("#{Rails.root}/", '')
    # rubocop:enable Cop/CopDisableFinder, Rails/FilePath
    file_name, method_name_from_location = String(caller_location.label).split('#')
    log_content = "model_class=#{module_name}_fields_cache,ar_type=read,file_path=#{file_path},line_no=#{caller_location.lineno},file_name=#{file_name},method_name=#{method_name_from_location}"
    Rails.logger.info(log_content)
  end
end
