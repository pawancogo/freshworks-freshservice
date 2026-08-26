module BusinessRulesObserver
  VA_RULE_MAPPER = {
    "Helpdesk::Ticket" => %w[fd_status_sync slack_update],
    "Helpdesk::Note" => "fd_comment_sync",
    "Itil::Problem" => "itil_problem_status_sync",
    "Itil::Change" => "itil_change_status_sync",
    "Itil::Release" => "itil_release_status_sync",
    "Itil::Note" => "itil_comment_sync"
  }
  CHECK_FOR_UPDATE = {
    Helpdesk::Ticket => [:status],
    Itil::Problem => [:status],
    Itil::Change => [:status],
    Itil::Release => [:status]
  }
  private_constant :CHECK_FOR_UPDATE, :VA_RULE_MAPPER

  def biz_rules_check(events)
    evaluate_on = self
    newrelic_begin_rescue do
      evaluate_on.account.account_va_rules.observer_biz_rules.where(name: VA_RULE_MAPPER[evaluate_on.class.name]).each do |vr|
        ret_evaluate_on = vr.pass_through(evaluate_on, events)
        evaluate_on = ret_evaluate_on unless ret_evaluate_on.blank?
      end
    end
  end

  private

  def fire_event(event_name, changes = {})
    events = []
    if event_name == :update
      CHECK_FOR_UPDATE[self.class].each{|chk_prop|
        prop_changed = changes[chk_prop].present?
        events.push("#{event_name}_#{chk_prop}".to_sym) if prop_changed
      }
    else
      events.push(event_name)
    end
    return if events.blank?
    SidekiqWorker.enqueue(BusinessRuleUpdate, {mod: self.class.name, id: id, events: events})
  end
end

#INSERT INTO `delayed_jobs` (`attempts`, `last_error`, `failed_at`, `priority`, `handler`, `updated_at`, `run_at`, `locked_by`, `created_at`, `locked_at`) VALUES(0, NULL, NULL, 0, '--- !ruby/struct:Delayed::PerformableMethod \nobject: AR:Helpdesk::Ticket:63\nmethod: :biz_rules_check\nargs: \n- - :update_status\n\"@account\": AR:Account:1\n', '2012-08-02 06:44:43', '2012-08-02 06:44:43', NULL, '2012-08-02 06:44:43', NULL)
