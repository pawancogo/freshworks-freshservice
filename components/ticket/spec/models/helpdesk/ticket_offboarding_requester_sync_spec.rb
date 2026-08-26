# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../../../offboarding/spec/offboarding_helper.rb'

RSpec.describe Helpdesk::Ticket, type: :model do
  include OffboardingHelper

  before_all do
    @account.make_current
    @account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if @account.employee_offboarding_form.blank?
  end

  describe 'Sync request initiator when ticket requester changes' do
    before(:each) do
      @agent.make_current
      @requester = add_new_user(@account, email: 'offboarding_requester_sync@gmail.com')
      @user = @requester
      create_offboarding_request({ 'field_data' => [], 'asset_data' => [], 'software_data' => [] }.to_json, create_ticket: true)
    end

    it 'syncs employee offboarding initiator when ticket requester changes' do
      offb_req = @account.offboarding_requests.last
      ticket = offb_req.ticket
      allow(Account).to receive(:current).and_return(@account)
      new_requester = add_new_user(@account, email: 'offboarding_new_requester@gmail.com')

      ticket.update(requester_id: new_requester.id)

      expect(offb_req.reload.requester_id).to eq(new_requester.id)
    end
  end
end
