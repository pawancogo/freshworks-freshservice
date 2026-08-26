# frozen_string_literal: true
require 'spec_helper'

describe Itil::WorkflowWebrequestCentralMethods do
  setup :activate_authlogic
  include Itil::WorkflowWebrequestCentralMethods

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'webrequest' do
    it 'bulid webrequest header update' do
      node_changes = [{request_type: 1, url: 'sample1', title: 'test', authentication: {auth_type: 1, auth_key: 'sample21', auth_value: "DlyjgLwBbSw2Q5EYYINJt41a/osVIklIJFo0GO2FBgKDnF9vBKAKTjcmQttO\nJsjWESL1JQoUES3OTYZEhdu5pJBmEiaQlJ9FYKqaHTo31x64jbxDo+Yh0S4j\n14/rJ7Owum8iyTjKu5WCU5TY9T5RiGfAHJCJjzxtPlPFU3B+z11kWJE7oIoS\n1D2mmjXBTluF5Kn69zc7DrEM4TOCWTT/BS7ps1j6/NWZwZt9xkECqs/UAN+R\nNeURIB3572hWCBELWLxPDdhlFv+PyDCyxyGgqJQRplDXPdioFKo7vlKCD9nZ\nacF2dt1Tr2eWHLR2RgLk9psDPqg7R+nUeMAgZJuCZw==\n"}, headers: {key: 'value'}, osr_config: {name: 'test_osr'}, label_id: '1'}, {request_type: 1, url: 'sample1', title: 'test', authentication: {auth_type: 1, auth_key: 'sample21', auth_value: "FJwIdYGuvfulXOm1jX8AMJrOmwzj3jcRV3O3n6nOknnK+jt4DwgFXzdE94wg\nFWmaHTqTwG0Tjb3MMSqN0kBTxmMIK4c31Pp2r1id1TkDPUccRzZpoF6k6inN\npBGeZUAmEKUnED7AzTuU1jqA0U07CWYzJIGSe//H/2RiFT0pQ/UfDGCDWe/W\nksekViBXes4RY3KbX9xcfzFoyn9/pMhqvtyhbN4M4rRJBbmxc8byub3/dpN4\nyMr5BjHHMsskwFrAuKi7wGJIYK0+TEnZXJL4vUA9rg1+9sOzC8IqFLuy0Ele\ncEXlLPu+PpLDp7Xe8FFgXIGGxBRjzA3tp/75R00gEQ==\n"}, headers: {}, osr_config: {name:'test_osr'}, label_id: '1'}]
      result = build_webrequest_changes(node_changes)
      change = {request_type: [1, 1], url: %w(sample1 sample1), auth_type: [1, 1], auth_key: false, auth_value: true, credential_id: [nil, nil], headers: true, osr_config: %w(test_osr test_osr)}
      expect(result).to eq(change)
    end
    it 'bulid webrequest credential update' do
      node_changes = [{credential_id: 1, credential_display_name: 'Credential1'}, {credential_id: 2, credential_display_name: 'Credential2'}]
      result = build_webrequest_changes(node_changes)
      change = { credential_id: %w(Credential1 Credential2) }
      expect(result.dig(:credential_id)).to eq(change.dig(:credential_id))
    end
  end
end
