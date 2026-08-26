# frozen_string_literal: true

module Cache::Memcache::PicklistValues
  def ticket_picklist_value_from_cache
    @ticket_picklist_value_from_cache ||= picklist_value_from_cache(:ticket)
  end

  def change_picklist_value_from_cache
    @change_picklist_value_from_cache ||= picklist_value_from_cache(:change)
  end

  def problem_picklist_value_from_cache
    @problem_picklist_value_from_cache ||= picklist_value_from_cache(:problem)
  end

  def release_picklist_value_from_cache
    @release_picklist_value_from_cache ||= picklist_value_from_cache(:release)
  end

  def clear_ticket_picklist_value_from_cache
    @ticket_picklist_value_from_cache = nil
    clear_picklist_key(:ticket)
  end

  def clear_change_picklist_value_from_cache
    @change_picklist_value_from_cache = nil
    clear_picklist_key(:change)
  end

  def clear_problem_picklist_value_from_cache
    @problem_picklist_value_from_cache = nil
    clear_picklist_key(:problem)
  end

  def clear_release_picklist_value_from_cache
    @release_picklist_value_from_cache = nil
    clear_picklist_key(:release)
  end

  def catalog_picklist_value_from_cache
    @catalog_picklist_vlaue_from_cache ||= begin
      key = MemcacheKeys.multi_key(:catalog_picklist_value, account_id, "#{form_id}:#{id}")
      MemcacheKeys.fetch(key) do
        catalog_picklist_value
      end
    end
  end

  alias_method :service_item_picklist_value_from_cache, :catalog_picklist_value_from_cache

  def clear_catalog_picklist_value_from_cache
    @catalog_picklist_vlaue_from_cache = nil
    clear_picklist_key(:catalog)
  end

  private

  def picklist_value_from_cache(mod)
    begin
      module_key = "#{mod}_picklist_value".to_sym
      key = MemcacheKeys.multi_key(module_key, account_id, id)
      MemcacheKeys.fetch(key) do
        nested_field? ? nested_choice_for_cache : picklist_values.map { |c| c.serializable_hash.symbolize_keys }
      end
    end
  end

  def nested_choice_for_cache
    picklist_values.includes(:sub_picklist_values).collect do |c| { id: c.id, display_id: c.display_id, value: c.value,
    nested_options: c.sub_picklist_values.collect do |c| {id: c.id, display_id: c.display_id, value: c.value, nested_options:
      c.item_picklist_values.collect { |c| {id: c.id, display_id: c.display_id, value: c.value} } } end }
    end
  end

  def clear_picklist_key(mod)
    item_id = (mod == :catalog) ? "#{form_id}:#{id}" : id
    key = MemcacheKeys.multi_key("#{mod}_picklist_value".to_sym, account_id, item_id)
    MemcacheKeys.delete_from_cache(key)
  end

  def catalog_picklist_value
    result = []
    if field_type == 'nested_field'
      result = nested_catalog_picklist_value
    else
      choices.each { |choice| result.push(id: choice.id, value: choice.value) }
    end
    result
  end
end
