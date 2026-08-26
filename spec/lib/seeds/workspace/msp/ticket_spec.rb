# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Workspace::Msp::Ticket, type: :unit, account_mode: :msp do
  include Catalog::ItemHelper

  let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
  let(:unique_monitor_name) { "Dell Monitor #{Time.now.to_i}" }
  let(:unique_mouse_name) { "Logitech Wireless Mouse #{Time.now.to_i}" }
  let(:dell_monitor) { create_service_item(category.id, name: unique_monitor_name, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
  let(:logitech_mouse) { create_service_item(category.id, name: unique_mouse_name, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
  let(:seeder) { described_class.new }

  describe '#seed' do
    context 'when tickets already exist' do
      before do
        allow_any_instance_of(Account).to receive_message_chain(:tickets, :exists?).and_return(true)
      end

      it 'does not seed tickets' do
        expect_any_instance_of(described_class).not_to receive(:map_inc_ticket_data)
        described_class.new.seed
      end
    end

    context 'when service catalog is not enabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(false)
        allow(seeder).to receive(:map_inc_ticket_data).and_return([])
      end

      it 'does not create service request tickets' do
        expect(seeder).not_to receive(:create_service_request)
        seeder.seed
      end
    end

    context 'when service catalog is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:service_catalog).and_return(true)
        allow(seeder).to receive(:map_inc_ticket_data).and_return([])
        allow(seeder).to receive(:create_service_request)
        # Ensure catalog items exist
        dell_monitor
        logitech_mouse
      end

      it 'creates service request tickets for each product' do
        seeder.seed
        expect(seeder).to have_received(:create_service_request).with('Dell Monitor', 1, ::Client::MSP_CLIENT_DISPLAY_ID)
        expect(seeder).to have_received(:create_service_request).with('Logitech Wireless Mouse', 2, ::Client::MSP_CLIENT_DISPLAY_ID)
      end
    end
  end

  describe '#find_catalog_item_id' do
    before do
      dell_monitor
    end

    it 'finds catalog item by name using real items' do
      result = seeder.send(:find_catalog_item_id, unique_monitor_name)
      expect(result).to eq(dell_monitor.id)
    end

    it 'returns nil when item is not found' do
      result = seeder.send(:find_catalog_item_id, 'Non-existent Item')
      expect(result).to be_nil
    end
  end

  describe 'service request helper coverage' do
    before do
      allow(seeder).to receive(:create_service_request_ticket).and_return(
          double('Ticket', id: 1, subject: 'Test Service Request')
        )
      allow(seeder).to receive(:create_requested_item)
      dell_monitor
    end

    describe 'when catalog item exists' do
      it 'creates service request successfully' do
        result = seeder.create_service_request(unique_monitor_name, 1)
        expect(result).not_to be_nil
        expect(seeder).to have_received(:create_service_request_ticket)
        expect(seeder).to have_received(:create_requested_item)
      end
    end

    describe 'when catalog item does not exist' do
      before do
        allow(seeder).to receive(:create_service_request_ticket)
      end

      it 'returns early from create_service_request' do
        expect(seeder).not_to receive(:create_requested_item)
        result = seeder.create_service_request('Non-existent Item', 1)
        expect(result).to be_nil
        expect(seeder).not_to have_received(:create_service_request_ticket)
      end
    end

    describe 'when ticket creation fails' do
      before do
        allow(seeder).to receive(:create_service_request_ticket).and_return(nil)
      end

      it 'returns early from create_service_request' do
        expect(seeder).not_to receive(:create_requested_item)

        result = seeder.create_service_request(unique_monitor_name, 1)
        expect(result).to be_nil
      end
    end

    describe 'when find_catalog_item_id is not implemented' do
      let(:base_class) do
        Class.new do
          include Seeds::Helper::ServiceRequest
        end
      end

      it 'raises NotImplementedError' do
        instance = base_class.new
        expect { instance.send(:find_catalog_item_id, 'test') }.to raise_error(
          NotImplementedError,
          "#{base_class} must implement find_catalog_item_id method"
        )
      end
    end

    describe 'current_user method' do
      before do
        allow(User).to receive(:current).and_return(double('User', name: 'test'))
      end

      it 'returns User.current' do
        expect(seeder.send(:current_user)).to eq(User.current)
      end
    end
  end
end
