module Cache::Memcache::Itil::DepartmentForm
	include MemcacheKeys

  def form_from_cache
    key = DEPARTMENT_FORM % {:account_id => self.id}
    begin
      MemcacheKeys.fetch(key) { ::DepartmentForm.order(:id).find_by(account_id: id).include_fields }
    rescue => e
    	NewRelic::Agent.notice_error(e.inspect)
    end
  end

  def clear_department_form_from_cache
    key = DEPARTMENT_FORM % {:account_id => self.id}
    MemcacheKeys.delete_from_cache key
    self.instance_variable_set(:@department_form,nil)
  end
end