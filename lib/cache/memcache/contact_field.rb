module Cache::Memcache::ContactField

  def contact_fields_from_cache
    # Use preloaded data if available (from batch preloading in API)
    # Otherwise, fetch from memcache/database and store in instance variable for request-level caching
    @contact_fields_from_cache ||= {}
    @contact_fields_from_cache[preloaded_contact_fields_key] ||= begin
      key = MemcacheKeys.multi_key(:contact_form_fields, account_id, id)
      MemcacheKeys.fetch(key) do
        ::ContactField.where(account_id: account_id, contact_form_id: id, deleted: false)
                      .includes(:user_field_group, :custom_field_choices).order(:position).to_a
      end
    end
  end

  def clear_contact_fields_cache
    @blob_fields = nil
    clear_preloaded_contact_fields
    key = MemcacheKeys.multi_key(:contact_form_fields, Account.current.id, Account.current.contact_form.id)
    MemcacheKeys.delete_from_cache key
  end

  private

  def clear_preloaded_contact_fields
    return unless instance_variable_defined?(:@contact_fields_from_cache)
    @contact_fields_from_cache.delete(preloaded_contact_fields_key)
    remove_instance_variable(:@contact_fields_from_cache) if @contact_fields_from_cache.empty?
  end

  def preloaded_contact_fields_key
    [account_id, id]
  end

  def contact_choices_from_cache
    @contact_choices_from_cache ||= begin
      key = MemcacheKeys.multi_key(:contact_choices_value, account_id, id)
      # TODO: DIRECT QUERY - Fix along with https://freshworks.freshrelease.com/ws/FS/tasks/FS-43155
      MemcacheKeys.fetch(key) { choices }
    end
  end
  alias_method :requester_picklist_value_from_cache, :contact_choices_from_cache

  def clear_contact_choices_from_cache
    @contact_choices_from_cache = nil
    key = MemcacheKeys.multi_key(:contact_choices_value, account_id, id)
    MemcacheKeys.delete_from_cache key
  end
end
