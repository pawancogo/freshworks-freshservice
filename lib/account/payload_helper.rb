module Account::PayloadHelper

  def send_account_destroy_payload(account)
    payload = account.send(:collect_properties_v2)
    payload.merge!({
      account_id: account.id.to_s,
      full_domain: account.full_domain,
      central_operation: :destroy,
      payload_type: 'account_destroy'.freeze,
      event_uuid: account.event_uuid || account.generate_event_id,
      account_type: account.mode,
      cloud_type: account.cloud_type
    })
    GlobalSidekiqWorker.enqueue(FreshPipe,{
      params: payload,
      version: 2
    })
  end

end