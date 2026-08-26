# frozen_string_literal: true

require_relative '../../spec_helper'

describe ::Ticket::TicketFieldBlueprint do
  include TicketHelper

  before { @account.reload }

  describe 'view :private_api_v2' do
    let(:ticket_fields) { Account.current.ticket_fields }
    subject(:json_response) { described_class.render_as_json(ticket_fields, view: :private_api_v2) }

    # Shared example for label expectations
    shared_examples 'validate_label' do |field_type, expected_label|
      it "for field_type: #{field_type}, must return label: #{expected_label}" do
        allow_any_instance_of(Workspace).to receive(:favourite_workspace?).and_return(false)
        field = fetch_obj(json_response, field_type)

        expect(field['label']).to eq(expected_label)
      end
    end

    context 'when Account.current mode is `itsm`' do
      include_examples 'validate_label', 'default_workspace', 'Workspace'
      include_examples 'validate_label', 'default_requester', 'Requester'
    end

    context 'when account is in MSP mode', account_mode: :msp do
      before do
        allow(Current).to receive(:api_translate?).and_return(true)
      end

      include_examples 'validate_label', 'default_workspace', 'Client'
      include_examples 'validate_label', 'default_requester', 'Contact'
    end
  end

  private

  def fetch_obj(json, field_type)
    json.find { |i| i['field_type'] == field_type }
  end
end
