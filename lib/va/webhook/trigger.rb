module Va::Webhook::Trigger

  include Va::Webhook::Util
  include Va::Webhook::ThrottlerUtil
  include CredentialStoreHelper
  
  def trigger_webhook(act_on)
    act_hash[:url].delete!(' ')
    content_type  = act_hash[:content_type].to_i
    auth_header   = generate_auth_header unless from_credential?(act_hash)
    params        = generate_params act_on, content_type
    if from_credential?(act_hash)
      cred_hash = fetch_credentials({credential_id: act_hash.dig(:credential_id)})
      cred_hash&.delete(:credential_id)
      params.merge!(cred_hash) if cred_hash.present?
    end
    if act_hash[:content_layout].to_i == SIMPLE_WEBHOOK
      params[:body] = generate_body_from_hash act_on, content_type
    else
      params[:body] = substitute_placeholders_in_format(act_on, :params, content_type)
    end
    params.merge!({custom_headers_data: substitute_placeholders_in_format(act_on, :webhook_headers)}) if act_hash.key?(:webhook_headers)
    params[:wf_event_trigger_ids] = (Current.wf_event_trigger_ids.present? ? Current.wf_event_trigger_ids.to_json : nil)
    throttler_args  =   { worker: "Webhook".freeze,
                          args: { params: params, 
                                  retry_count: 0, 
                                  auth_header: auth_header || {},
                                  rule_id: @external_attr[:rule].try(:workflow_id),
                                  node_id: @external_attr[:action_node].try(:id),
                                  action_name: 'trigger_webhook',
                                  activity_data: {
                                      action_node_label: @external_attr[:action_node].try(:label),
                                      act_on_id: act_on.id,
                                      act_on_class: act_on.class.to_s
                                  }
                          },
                          key: key, 
                          expire_after: THROTTLE_EVERY, 
                          limit: THROTTLE_LIMIT
                        }
    SidekiqWorker.enqueue(Throttler, throttler_args)
  end

end
