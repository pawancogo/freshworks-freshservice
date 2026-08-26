# frozen_string_literal: true

require 'spec_helper'
require_relative './approval_actions_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::Approval::UnavailableApproval do
  include ApprovalActionsHelper

  before { @agent.make_current }
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  before do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
  end

  context 'when approval is not available' do
    it 'returns errors card' do
      expect_any_instance_of(ServiceBot::Actions::TeamsHooks).to receive(:call).once
      expect(ServiceBot::ExperienceHandler::Msteams::Approval::UnavailableApproval.new(params: open_approval_form_payload(approval_action: 'approval_approve')).call).to eq(expected_payload(params: { response_type: :error_card_response }, width: 'small'))
    end
  end
end
