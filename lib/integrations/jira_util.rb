class Integrations::JiraUtil
  include Integrations::Constants
  include Redis::IntegrationsRedis
  include Integrations::Jira::Helper

  def install_jira_biz_rules(installed_app)
    VaRule.unscoped.joins("INNER JOIN app_business_rules ON app_business_rules.va_rule_id=va_rules.id")
      .where(["va_rules.rule_type = ?  and va_rules.account_id = ? and app_business_rules.application_id=?",
        Va::Config::APP_BUSINESS_RULE, SYSTEM_ACCOUNT_ID,installed_app.application_id]).each { |jira_app_biz_rule|
      Rails.logger.debug "Before jira_app_biz_rule #{jira_app_biz_rule.inspect}"
      installed_biz_rule = VaRule.unscoped.joins("INNER JOIN app_business_rules ON app_business_rules.va_rule_id=va_rules.id").where(["va_rules.name = ? and va_rules.rule_type = ? and va_rules.account_id = ? and app_business_rules.application_id=?",jira_app_biz_rule.name, Va::Config::INSTALLED_APP_BUSINESS_RULE, installed_app.account.id,installed_app.application_id]).to_a
      if installed_biz_rule.blank?
        jira_app_biz_rule = jira_app_biz_rule.dup
        jira_app_biz_rule.rule_type = Va::Config::INSTALLED_APP_BUSINESS_RULE
        jira_app_biz_rule.account_id = installed_app.account_id
        jira_app_biz_rule.build_app_business_rule(:application => installed_app.application, :installed_application => installed_app)
      else
        jira_app_biz_rule = installed_biz_rule.first
      end
      Rails.logger.debug "After jira_app_biz_rule #{jira_app_biz_rule.inspect}"
      notify_value = installed_app.send("configs_#{jira_app_biz_rule.name}")
      if (notify_value.blank? || notify_value == "none")
        jira_app_biz_rule.destroy unless jira_app_biz_rule.new_record?
      else
        jira_app_biz_rule.action_data[0][:notify_value] = notify_value
        jira_app_biz_rule.save! 
      end
    }
  end

  def uninstall_jira_biz_rules(installed_app)
    Integrations::AppBusinessRule.joins('INNER JOIN va_rules ON app_business_rules.va_rule_id=va_rules.id')
      .where(["va_rules.rule_type=? and va_rules.account_id=?",
        Va::Config::INSTALLED_APP_BUSINESS_RULE,installed_app.account.id]).each{ |installed_jira_biz_rule| 
        installed_jira_biz_rule.va_rule.destroy
    }
  end

  def status_changed(data, config)
    Rails.logger.debug("Notification for status_changed #{data.inspect}  #{config.inspect}")
    perform_jira_action(data, config[:notify_value])
  end

  def comment_added(data, config)
    Rails.logger.debug("Notification for comment_added #{data.inspect}  #{config.inspect}")
    perform_jira_action(data, config[:notify_value])
  end

  private 
    def perform_jira_action(data, notify_value)
      Rails.logger.debug "perform_jira_action #{notify_value}"
      begin
        account = data.account
        installed_jira_app = account.installed_applications.with_name(APP_NAMES[:jira]).first
        data_id = (data.instance_of?(Helpdesk::Note) or data.instance_of?(Itil::Note)) ? data.notable_id : data.id
        local_integratable_type = (data.instance_of?(Helpdesk::Note) or data.instance_of?(Itil::Note)) ? data.notable.class.name : data.class.name
        resource_needs_to_be_notified = Integrations::IntegratedResource.find_by(account_id: data.account.id, local_integratable_id: data_id, local_integratable_type: local_integratable_type, installed_application_id: installed_jira_app)
        unless resource_needs_to_be_notified.blank?
          resource_needs_to_be_notified = [resource_needs_to_be_notified] unless resource_needs_to_be_notified.instance_of?(Array)
          obj_mapper = Integrations::ObjectMapper.new(installed_jira_app)
          jira_obj = obj_mapper.instance_variable_get(:@jira_issue)
          resource_needs_to_be_notified.each {|notify_resource|
            issue_id = notify_resource.remote_integratable_id
            status_mapping = nil
            status_mapping = installed_jira_app.configs[:inputs][:status]["#{data.class.name.demodulize.downcase}_mapping".to_sym] if notify_value == "update_jira_status"
            mapped_data = obj_mapper.map_it(account.id, notify_value, data, :ours_to_theirs, [:map], status_mapping)
            Rails.logger.debug "mapped_data #{mapped_data}"
            invoke_action = notify_value.match("comment_in_jira") ? "add_comment" : "update_status"
            if invoke_action == "add_comment" && (data.class == Helpdesk::Note or data.class == Itil::Note) && !exclude_attachment?(installed_jira_app)
              @inline_attachment_ids = obj_mapper.instance_variable_get(:@inline_attachment_ids)
              jira_obj.instance_variable_set('@inline_attachment_ids', @inline_attachment_ids) if @inline_attachment_ids.present?
              attachment_added = jira_obj.construct_attachment_params(issue_id, data)
              mapped_data += get_attachments_string(data.attachments) unless !attachment_added && data.attachments.empty? && !@inline_attachment_ids.present?
            end
            jira_key = Redis::RedisKeys::INTEGRATIONS_JIRA_NOTIFICATION % {:account_id=>account.id, :local_integratable_id=>notify_resource.local_integratable_id, :remote_integratable_id=>notify_resource.remote_integratable_id }
            set_integ_redis_key(jira_key, "true", 240) # The key will expire within 4 mins.
            response = jira_obj.send(invoke_action, issue_id, mapped_data)
            if response && response[:exception]
              remove_integ_redis_key(jira_key) # The key will expire within 4 mins.
            end
          }
        end  
      rescue Exception => e
        NewRelic::Agent.notice_error(e)
      end
    end
end

# {:value=>"comment_added", :notify_value=>"add_comment_in_jira", :name=>"Integrations::JiraUtil"}
# {:value=>"status_changed", :notify_value=>"add_status_as_comment_in_jira", :name=>"Integrations::JiraUtil"}
# {:value=>"status_changed", :notify_value=>"update_jira_status", :name=>"Integrations::JiraUtil"}
# INSERT INTO `delayed_jobs` (`handler`, `attempts`, `run_at`, `locked_at`, `last_error`, `created_at`, `updated_at`, `priority`, `failed_at`, `locked_by`) VALUES('--- !ruby/struct:Delayed::PerformableMethod \nobject: AR:Helpdesk::Ticket:63\nmethod: :biz_rules_check\nargs: \n- - :update_status\n\"@account\": AR:Account:1\n', 0, '2012-08-08 05:26:17', NULL, NULL, '2012-08-08 05:26:17', '2012-08-08 05:26:17', 0, NULL, NULL);
