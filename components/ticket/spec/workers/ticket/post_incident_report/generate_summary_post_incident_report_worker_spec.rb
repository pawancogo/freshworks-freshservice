# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ticket::PostIncidentReport::GenerateSummaryWorker do

  include TicketHelper
  include Ticket::PostIncidentReportHelper

  let(:ticket) { create_ticket }
  let(:generate_summary_request_body) { { regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid }, target_lang: 'en' } }

  it { is_expected.to be_retryable 1 }

  it { is_expected.to be_processed_in :freddy_pir }

  describe '#perform' do

    it 'should receive call if feature and flag enabled' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:skip_freddy_addon_check?).and_return(true)
      allow(FreddyConfigs).to receive(:freddy_post_incident_report_enabled?).and_return(true)
      args = { params: generate_summary_request_body, ticket_id: ticket.display_id }
      expect_any_instance_of(Ticket::PostIncidentReport::GenerateSummaryService).to receive(:call)
      described_class.new.perform(args)
    end
  end
end
