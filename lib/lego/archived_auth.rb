# frozen_string_literal: true
module Lego
  module ArchivedAuth
    def auth(claims)
      data = {
        organisation_id: fetch_org_id(Account.current),
        sub: LEGO_ARCHIVAL_CONFIG['client_id'],
        product_tenant_id: Account.current.id.to_s,
        product_name: LEGO_ARCHIVAL_CONFIG['product_name']
      }
      "Bearer " + JWT.encode(data, LEGO_ARCHIVAL_CONFIG['api_token'], 'HS512')
    end

    def fetch_org_id(account)
      # lego requirement: send org_id only for org v2. send 0 for fresh id disabled and v1
      return Organisation.fetch_by_account_id(account.id)&.org_uid.to_i if account.freshid_org_v2_enabled?
      Itil::BusinessObject::BoConstants::DEFAULT_FRESH_ID
    end
  end
end
