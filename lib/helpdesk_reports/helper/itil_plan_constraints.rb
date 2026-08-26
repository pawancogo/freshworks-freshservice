module HelpdeskReports::Helper::ItilPlanConstraints

  attr_accessor :plan_group
  
  PLAN_GROUP_MAPPING = ReportsAppConfig::ITIL_REPORT_CONSTRAINTS[:plan_groups].inject({}) do 
                        |h,(k,v)| v.each{ |i| h[i] = k }; h
                       end


 
  FEATURE_BASE_PLAN = {
    :itil_schedule_report => ReportsAppConfig::ITIL_REPORT_CONSTRAINTS["enable_schedule_report"]
  }

  def plan_group
    return @plan_group if defined?(@plan_group)
    account_plan = Account.current.subscription.plan_name
    @plan_group ||= PLAN_GROUP_MAPPING[account_plan] || :default
    if @plan_group == :default && itil_reports_schedule_addon? && FEATURE_BASE_PLAN[:itil_schedule_report].exclude?(plan_group)
      @plan_group = FEATURE_BASE_PLAN[:itil_schedule_report].first
    end
    @plan_group
  end
  
  ReportsAppConfig::ITIL_REPORT_CONSTRAINTS[:plan_constraints].each do |constraint, plans| 
    define_method("#{constraint}?") do
      Account.current.active? && (plans || []).include?(plan_group)
    end
  end

  def itil_reports_schedule_addon?
    return @itil_reports_schedule_addon if defined?(@itil_reports_schedule_addon)
    @itil_reports_schedule_addon ||= Account.current.features_included?(ReportsAppConfig::ITIL_REPORT_CONSTRAINTS[:itil_report_schedule_addon])
  end
  
  def max_limits_by_account?(feature, itil_custom_report_module_type, current_count = nil)
    max_limits?(feature, :account, itil_custom_report_module_type, current_count)
  end

  def max_limits?(feature, context, itil_custom_report_module_type, current_count = nil)
    exceeded = true
    itil_custom_report_module_type = "cmdb" if itil_custom_report_module_type.eql?("contract")
    limit = max_limit(feature, context, itil_custom_report_module_type)
    if current_count.blank?
      custom_count_method = "#{feature}_#{context}_#{itil_custom_report_module_type}_count".freeze
      current_count = send(custom_count_method) if current_count.blank? && defined?(custom_count_method)
    end
    exceeded = (current_count >= limit) if (limit && current_count).is_a? Integer
    exceeded
  end

  def max_limit(feature, context, itil_custom_report_module_type)
    feature_limits = ReportsAppConfig::ITIL_REPORT_CONSTRAINTS[:max_limits][feature] || {}
    limit = (feature_limits[context] || {})
    (limit[plan_group] || limit[:default])[itil_custom_report_module_type] || 0
  end

  def itil_scheduled_report_account_change_count
    @itil_scheduled_report_account_change_count ||= itil_reports_count_query("change")
  end

  def itil_scheduled_report_account_cmdb_count
    @itil_scheduled_report_account_cmdb_count ||= itil_reports_count_query("cmdb")
  end

  def itil_scheduled_report_account_ticket_count
    @itil_scheduled_report_account_ticket_count ||= itil_reports_count_query("ticket")
  end

  def itil_reports_count_query(mod_type)
    mod_type = Itil::CustomReports::Constants::ReportConstants::MODULE_KEY_VS_NAME[mod_type]
    raise StandardError.new("Module type unspecified - For Itil::CustomReports count validation") unless mod_type.present?
    res = ActiveRecord::Base.connection.execute <<-SQL
      SELECT count(scheduled_tasks.id) AS count_scheduled_tasks_id FROM scheduled_tasks 
      INNER JOIN itil_custom_reports 
        ON itil_custom_reports.id = scheduled_tasks.schedulable_id 
        AND scheduled_tasks.schedulable_type = 'Itil::CustomReport' 
      WHERE (itil_custom_reports.module_type = '#{mod_type}') 
        AND ((itil_custom_reports.account_id = '#{Account.current.id}') 
        AND (scheduled_tasks.account_id = '#{Account.current.id}'))
    SQL
    res.first.first
  end

end