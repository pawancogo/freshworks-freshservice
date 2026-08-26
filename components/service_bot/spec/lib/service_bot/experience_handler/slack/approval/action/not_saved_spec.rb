# frozen_string_literal: true
require 'spec_helper'
require_relative '../approval_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Approval::Action::NotSaved do
  include GroupHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include ApprovalPayloadHelper
  include Itil::ChangeHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end
  context 'when approval is not saved' do
    it 'returns retry message when approval save action fails' do
      current_approval = create_approval_for_helpdesk_ticket
      allow_any_instance_of(ServiceBot::Services::SaveApprovalAction).to receive(:update_approval).and_return(false)
      expect(ServiceBot::ExperienceHandler::Slack::Approval::ApprovalAction.new(params: approval_action_payload(action_id: 'FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM', approval_id: current_approval.id)).call).to eq(expected_payload(params: { response_type: :save_action_failure_response }))
    end
  end
end
