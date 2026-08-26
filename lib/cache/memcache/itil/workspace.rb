# frozen_string_literal: true
module Cache::Memcache::Itil::Workspace
  include Cache::Memcache::Itil::Account
  include Cache::Memcache::Workspace

  PROBLEM_VARIABLES = %w(@cached_problem_fields @cached_all_problem_fields @cached_problem_dropdown_fields @cached_problem_nested_fields @cached_problem_date_fields @memoized_all_problem_fields_by_name @memoized_all_problem_fields_by_colname)
  CHANGE_VARIABLES = %w(@cached_change_fields @cached_all_change_multi_select_fields @cached_change_multi_lookup_fields @cached_change_lookup_fields @cached_memoized_change_multi_select_fields @cached_change_planning_fields @cached_change_multi_select_fields @cached_all_change_fields @cached_change_dropdown_fields @cached_change_nested_fields @cached_change_date_fields @memoized_all_change_fields_by_name @memoized_all_change_fields_by_colname)
  RELEASE_VARIABLES = %w(@cached_release_fields @cached_all_release_fields @cached_release_dropdown_fields @cached_release_nested_fields @cached_release_date_fields @memoized_all_release_fields_by_name @memoized_all_release_fields_by_colname)

  def change_fields_from_cache(with_content = false)
    memoize_variable = "@cached_change_fields"
    results = memoize_results(memoize_variable) do
      MemcacheKeys.fetch(ws_cached_key(MOD_FIELDS[:change])) do
        include_obj = Current.private_api? ? { nested_fields: [:custom_form_field] } : :nested_fields
        Itil::ChangeField.where(workspace_id: scoped_condition)
          .workspace_fields(display_id).visible
          .includes(include_obj).to_a
      end
    end
    return results if with_content
    @cached_change_fields_without_content ||= results.select { |field| !field.content_field? }
  end

  [:problem, :release].each do |mod|
    define_method("#{mod}_fields_from_cache") do
      memoize_variable = "@cached_#{mod}_fields"
      memoize_results(memoize_variable) do
        MemcacheKeys.fetch(ws_cached_key(MOD_FIELDS[mod])) do
          Itil.const_get("#{mod.capitalize}Field").where(workspace_id: scoped_condition).workspace_fields(display_id).visible.includes(:nested_fields).to_a
        end
      end
    end
  end


  def memoized_all_change_multi_select_fields # hash with key as column name as key and value as field object(all multi select fields)
    memoize_results("@cached_all_change_multi_select_fields") do
      fields = change_fields_from_cache.select { |field| field.field_type.in?(Import::CustomField::MULTISELECT_TYPES) && field.deleted == false }
      fields.index_by { |field| field.prefered_ff_col }
    end
  end

  def memoized_change_multi_lookup_fields
    memoize_results("@cached_change_multi_lookup_fields") do
      fields = change_fields_from_cache.select { |field| field.field_type == 'custom_multi_lookup' && field.deleted == false }
      fields.index_by { |field| field.name }
    end
  end

  def memoized_change_lookup_fields
    memoize_results("@cached_change_lookup_fields") do
      fields = change_fields_from_cache.select { |field| field.field_type == 'custom_lookup' && field.deleted == false }
      fields.index_by { |field| field.name }
    end
  end

  def memoized_change_multi_select_fields
    memoize_results("@cached_memoized_change_multi_select_fields") do
      fields = change_fields_from_cache.select { |field| field.field_type == 'custom_multi_select_dropdown' && field.deleted == false }
      fields.index_by(&:prefered_ff_col)
    end
  end

  def webhooks_from_cache
    memoize_results("@cached_webhooks") do
      memcache_key = ws_cached_key(:itil_webhooks)
      MemcacheKeys.fetch(memcache_key) do
        ItilWebhook::Webhook.where(workspace_id: display_id, account_id: account.id, deleted: false).
          each_with_object({}) do |webhook, hash|
          key = webhook.payload_subtype.present? ? "#{webhook.payload_type}###{webhook.payload_subtype}"
                  : webhook.payload_type
          hash[key] = [] if hash[key].blank?
          hash[key] << webhook.id
        end
      end
    end
  end

  def clear_webhooks_from_cache
    remove_instance_variable(:@cached_webhooks) if defined?(@cached_webhooks)
    memcache_key = ws_cached_key(:itil_webhooks)
    MemcacheKeys.delete_from_cache(memcache_key)
  end

  def change_planning_fields_from_cache
    memoize_results("@cached_change_planning_fields") do
      memcache_key = ws_cached_key(:change_planning_fields)
      MemcacheKeys.fetch(memcache_key) do
        change_planning_fields.to_a
      end
    end
  end
  alias_method :change_analysis_fields_from_cache, :change_planning_fields_from_cache

  def clear_change_planning_fields_from_cache
    remove_instance_variable(:@cached_change_planning_fields) if defined?(@cached_change_planning_fields)
    memcache_key = ws_cached_key(:change_planning_fields)
    MemcacheKeys.delete_from_cache(memcache_key)
  end
  alias_method :clear_change_analysis_fields_from_cache, :clear_change_planning_fields_from_cache

  def change_multi_select_fields_from_cache
    memoize_results("@cached_change_multi_select_fields") do
      key = ws_cached_key(:change_multi_select_fields)
      MemcacheKeys.fetch(key) do
        fields = Itil::ChangeField.where(workspace_id: scoped_condition, field_type: 'custom_multi_select_dropdown').workspace_fields(display_id).visible
        fields.index_by { |field| field.name }
      end
    end
  end


  [:problem, :change, :release].each do |mod|
    define_method("all_#{mod}_fields_from_cache") do
      memcache_key = ws_cached_key(ALL_MOD_FIELDS[mod])
      memoize_variable = "@cached_all_#{mod}_fields"
      memoize_results(memoize_variable) do
        MemcacheKeys.fetch(memcache_key) do
          Itil.const_get("#{mod.capitalize}Field").where(workspace_id: scoped_condition).workspace_fields(display_id).visible.each_with_object([]) do |mod_field, fields|
            fields.concat(mod_field.nested_fields)
            fields << mod_field
          end
        end
      end
    end

    define_method("memoized_global_#{mod}_fields") do
      memoize_results("@memoized_global_#{mod}_fields") do
        fields = safe_send("all_#{mod}_fields_from_cache").select { |field| !field.is_default_field? && field.try(:global_field?) }
        fields.index_by { |field| field.prefered_ff_col }
      end
    end

    define_method("memoized_all_#{mod}_fields_by_name") do
      memoize_results("@memoized_all_#{mod}_fields_by_name") do
        fields = safe_send("all_#{mod}_fields_from_cache")
        fields.index_by { |field| field.name }
      end
    end

    define_method("memoized_all_#{mod}_fields_by_colname") do
      memoize_results("@memoized_all_#{mod}_fields_by_colname") do
        fields = safe_send("all_#{mod}_fields_from_cache").select { |field| field.column_name }
        fields.index_by { |field| field.column_name }
      end
    end

    define_method("custom_#{mod}_dropdown_fields_from_cache") do
      memoize_results("@cached_#{mod}_dropdown_fields") do
        key = ws_cached_key(MOD_DROPDOWN_FIELDS[mod])
        MemcacheKeys.fetch(key) do
          Itil.const_get("#{mod.capitalize}Field").where(workspace_id: scoped_condition).workspace_fields(display_id).custom_dropdown_fields.visible.to_a
        end
      end
    end

    define_method("#{mod}_nested_fields_from_cache") do
      memoize_results("@cached_#{mod}_nested_fields") do
        key = ws_cached_key(MOD_NESTED_FIELDS[mod])
        MemcacheKeys.fetch(key) do
          Itil.const_get("#{mod.capitalize}Field").where(workspace_id: scoped_condition).workspace_fields(display_id).nested_custom_fields.visible.to_a
        end
      end
    end

    define_method("custom_#{mod}_date_fields_from_cache") do
      memoize_results("@cached_#{mod}_date_fields") do
        key = ws_cached_key(MOD_DATE_FIELDS[mod])
        MemcacheKeys.fetch(key) do
          Itil.const_get("#{mod.capitalize}Field").where(workspace_id: scoped_condition).workspace_fields(display_id).custom_date_fields.visible.to_a
        end
      end
    end

    define_method("#{mod}_status_values_from_cache") do
      memoize_results("@cached_#{mod}_status_names") do
        key = ws_cached_key("#{mod}_statuses".to_sym)
        MemcacheKeys.fetch(key) do
          status_ids = enabled_itil_status_ids(mod)
          (status_ids.present? && !global_workspace?) ? Itil::Status.where('account_id = ? and status_id IN (?)', account.id, status_ids).public_send("#{mod}_statuses").visible.to_a : Itil::Status.where(account_id: account.id).public_send("#{mod}_statuses").visible.to_a
        end
      end
    end

    define_method("clear_#{mod}_status_values_from_cache") do
      clear_cached_fields(["@cached_#{mod}_status_names"])
      MemcacheKeys.delete_from_cache(ws_cached_key("#{mod}_statuses".to_sym))
    end

    define_method("clear_#{mod}_cache_variables") do
      clear_cached_fields(Cache::Memcache::Itil::Workspace.const_get("#{mod.upcase}_VARIABLES"))
    end
  end

  def enabled_itil_status_ids(mod)
    field = Account.current.public_send("#{mod}_fields_from_cache").detect { |field| field.field_type == 'default_status' }
    mapping = Itil::FieldChoiceWsMapping.find_by(field_id: field.id, workspace_id: display_id)&.enabled_choices
    return mapping.present? ? mapping : []
  end

  def priority_matrix_values_from_cache
    @priority_matrix_values ||= MemcacheKeys.fetch(MemcacheKeys.multi_key(:priority_matrix, Account.current.id, display_id)) { PriorityMatrix.where(workspace_id: display_id).first }
  end

  def change_fields_with_planning
    all_change_fields_from_cache | change_planning_fields_from_cache
  end
end
