module Va::ItilDispatcherUtil

  def pass_thro_biz_rules
  	return if Account.current.workflow_enabled? || Account.current.dispatcher_observer_disabled?
    SidekiqWorker.enqueue(Admin::Dispatcher::ChangeWorker, { module_id: self.id, doer_id: User.current.try(:id) })
  end

end
