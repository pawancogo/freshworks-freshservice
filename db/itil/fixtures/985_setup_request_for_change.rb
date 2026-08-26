account = Account.current

def self.add_rfc_default_requester_group(account)
  req_group_id = Itil::RequesterGroup.where(name: 'Change Requesters').pluck(:id).first
  account_additional_settings = account.account_additional_settings
  account_additional_settings.additional_settings[:change_request_group_ids] = [req_group_id]
  account_additional_settings.save!
end

begin
  add_rfc_default_requester_group(account) if account.features_included?(:itil_modules)
rescue => e
  NewRelic::Agent.notice_error(e, { account_id: account.id, message: "Error occurred while setting up Request for Change, error_message: #{e.message}"})
end
