# frozen_string_literal: false
module Integrations
  module IntegrationHelper
  
  def construct_rules(data, default_value)
    unless data.empty?
      output = ""
      output << %(<div class='make_drop rules_wrapper' id='construct_rules' rel='construct_rules' data-default-value='#{default_value.html_safe}'>)

      data.each do |value|
        
        if ( value[:type] == 'dropdown' )
          channel = value[:options]
          output << select_tag(value[:name], options_for_select(channel.collect{ |c| [c["name"],c["id"]]}), { :class => "drop_first " , :rel => "dropdown", "data-refer-key" => value[:refer_key]})
        elsif (value[:type] == 'multi_select')

          output << select_tag(value[:name], options_for_select(value[:options]), { :class => "drop_second" , :rel => "multi_select", "data-refer-key" => value[:refer_key]})
        elsif (value[:type] == 'input_text')

          output << %(<input type="text" name="#{value[:name]}" class="input_text" rel="input_text" data-refer-key="#{value[:refer_key]}">)
        end

      end

      output << %(</div>)
      output.html_safe
    end
  end

  def append_integration_actions action_hash, condition = false
    integration_actions = fetch_integration_actions(condition)
    if integration_actions.present?
      action_hash.push(integration_actions)
      action_hash.push({ :name => -1, :value => "-----------------------" })
    end
    action_hash.flatten!
  end

  def fetch_integration_actions(cond = false)
    integration_actions = []
    util_obj = Integrations::ActionsUtil.new
    current_account.installed_apps_hash.each do |app_name,installed_app|
      next if Integrations::Constants::INTEGRATION_LIST.exclude?(app_name.to_s)
      begin
        if util_obj.respond_to?(app_name)
          condition = { :dispatcher => (cond || va_rules_controller?), :observer => (cond || observer_rules_controller?), :automation => (cond || automations_controller?)}
          option = util_obj.send(app_name, installed_app, condition)
          integration_actions.push(option)
        end
      rescue => err
        Rails.logger.debug "Error while getting Integration actions : #{err}"
        NewRelic::Agent.notice_error(err)
      end
    end
    integration_actions
  end

  def load_integrations_data ticket_id
    output = ""
    link_h = {:pagerduty => "https://%{account}.pagerduty.com/incidents/%{remote_integratable_id}"}
    app_list = ["pagerduty"]
    app_list.each do |app|
      installed_app = current_account.installed_app_data(app)
      user_credentials = installed_app.user_credentials.first if installed_app
      resource = installed_app.integrated_resources.where(local_integratable_id: ticket_id, local_integratable_type: 'Helpdesk::Ticket').first if installed_app
      if resource
        output << %(<div class="widget clearfix pagerduty" id="integration_info"><div class="pull-left"><img src="#{asset_host_url}/assets/cdn-ignored/sprites/ticket-icon/pagerduty-new.png"></img><a href="#"><img src="#{spacer_image_url}"></img></a></div><div class="pull-left ml10"><div> Incident is synced with PagerDuty </div><div class='link-div'>)
        url = link_h[app.to_sym] % {:account => user_credentials.auth_info[:account],:remote_integratable_id => resource.remote_integratable_id}
        output << "<a href='%{link}' target='_blank'>View details</a>" % {:link => url} 
        output << %(</div></div></div>)
      end
    end
    output.html_safe
  end

  def pause_integration_notifications?(account)
    return EmailNotification.disabled?(account)
  end

  def archived_ticket?(ticket_id)
    run_on_replica { Account.current.archived_tickets.exists?(ticket_id: ticket_id) }
  end
  end
end
