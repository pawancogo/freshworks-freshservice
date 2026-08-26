module Va::Webhook::Util

  include Va::Webhook::Constants
  include Va::Util
  include Workflow::FunctionalDataUtil
  include HttpProxyMethods
  
  private

    def generate_auth_header
      auth_header_hash = {}
      return auth_header_hash unless act_hash[:need_authentication]
      if act_hash[:username].present? || act_hash[:api_key].present?
        username = act_hash[:username] || act_hash[:api_key]
        password = decrypt(act_hash[:password].to_s)
        auth_header_hash = { auth_header: "Basic #{Base64.encode64("#{username}:#{password}").delete("\r\n")}"}
      end
      auth_header_hash
      #Use Base64.strict_encode64 in ruby 1.9.3
    end

    def generate_params act_on, content_type
      {
        :domain       => substitute_placeholders_in_format(act_on, :url, URL_ENCODED),
        :encode_url   => false,
        :ssl_enabled  => :false,
        :method       => REQUEST_TYPE[act_hash[:request_type].to_i],
        :content_type => CONTENT_TYPE[content_type],
        :timeout      => 15
      }
    end

    def generate_body_from_hash act_on, content_type
      unless act_hash[:params].nil? 
        act_hash[:params] = substitute_placeholders_in_format(act_on, :params)
        construct_webhook_body content_type, act_hash[:params], :freshdesk_webhook
      end
    end

    def substitute_placeholders_in_format act_on, content_key, content_type = nil
      event_hash  = get_matched_event_hash(triggered_event)
      content     = act_hash[content_key]
      service_desk_name = WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('service_desk_name', entity: act_on)
      contexts    = { map_class(act_on.class.name) => act_on, 'helpdesk_name' => service_desk_name, 'service_desk_name' => service_desk_name, 'current_date_and_time' => Time.zone.now.strftime(Account.current.date_type(:short_day_with_time_and_zone)),
        'triggered_event' => rails3_json_escape(event_hash.to_json), 'current_date_and_time_iso' => current_date_and_time_in_iso }
      contexts.update({'approval' => act_on.get_final_approval}) if act_on.respond_to?(:approvals) && (content.is_a?(Hash) ? content.values.join =~ /approval/i : content =~ /approval/i)
      contexts.update({'event_performer_id' => @doer.id, 'event_performer_name' => @doer.name, 'event_performer_email' => @doer.email}) if @doer.present?
      contexts.update({'helpdesk_url' => act_on.account.full_domain, 'service_desk_url' => act_on.account.full_domain})
      filters     = { :filters => [Va::Webhook::HelperMethods], registers: {content_type: content_type}}
      resolved_placeholders(contexts, act_on)
      case content
      when String
        Liquid::TemplateInFormat.parse(content.to_s, content_type).render(contexts, filters)
      when Hash
        Liquid::TemplateInFormat.parse_hash(content, content_type).render_hash(contexts, filters)
      end
    end

    def rails3_json_escape(data)
      result = data.to_s.gsub(/[&"><]/) { |special| JSON_ESCAPE[special] }
      data.html_safe? ? result.html_safe : result
    end

    def get_matched_event_hash event
      return {} if event.blank?
      event_name = event.keys.first
      event_change = event[event_name]
      return { event_name => event_change } unless event_change.is_a? Array
      { event_name => { :from => event_change[0], :to => event_change[1] } }
    end

    def construct_webhook_body content_type, params_hash, root_node
      case content_type
      when XML
        return params_hash.to_xml :root => root_node 
      when JAVASCRIPT_OBJECT_NOTATION
        return { root_node => params_hash }.to_json
      when URL_ENCODED
        return { root_node => params_hash}.to_query
      end
    end

end
