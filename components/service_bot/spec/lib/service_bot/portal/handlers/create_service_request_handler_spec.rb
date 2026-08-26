# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Handlers::CreateServiceRequestHandler, type: :unit do
  let(:params) { { 'key' => 'value' }.with_indifferent_access }
  let(:template_params) do
    {
      message: 'Service request created successfully!',
      ticket: double('Ticket', id: 1, display_id: 123, subject: 'Test SR') # Use a plain double
    }.with_indifferent_access
  end

  subject(:handler) { described_class.new(params, template_params) }

  let(:mock_ticket_blueprint) { class_double(Ticket::TicketBlueprint) }

  before do
    allow(Ticket::TicketBlueprint).to receive(:render_as_hash).and_return({
      id: 1,
      display_id: 123,
      title: 'Test SR Title',
      status: 'Open',
      created_on: '2025-01-01',
      assigned_to: 'Agent Name',
      type: 'Service Request'
    }.with_indifferent_access)
  end

  describe '#content' do
    it 'returns a hash with summary_text, type, and items' do
      content_output = handler.send(:content)

      expect(content_output).to be_a(Hash)
      expect(content_output[:summary_text]).to eq(template_params[:message])
      expect(content_output[:type]).to eq('ticket')

      expect(content_output[:items]).to be_an(Array)
      expect(content_output[:items].size).to eq(1)
      expect(content_output[:items].first).to eq({
        id: 1,
        display_id: 123,
        title: 'Test SR Title',
        status: 'Open',
        created_on: '2025-01-01',
        assigned_to: 'Agent Name',
        type: 'Service Request'
      }.with_indifferent_access)
    end
  end
end
