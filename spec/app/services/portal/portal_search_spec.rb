# frozen_string_literal: true
require 'spec_helper'
describe Portal::Search, type: :service  do

  before_all do
    @account.make_current
  end

  describe '#call' do
    context 'when multiple portals feature is enabled' do
      it 'should call the new MSP Portals' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        search_service = Portal::Search.new({ query: 'test' })
        allow(search_service).to receive(:new_msp_portals).and_call_original
        search_service.call
        expect(search_service).to have_received(:new_msp_portals)
      end
    end
    context 'when it is legacy MSP' do
      it 'should call the legacy MSP Portals' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
        search_service = Portal::Search.new({ query: 'test' })
        allow(search_service).to receive(:legacy_msp_portals).and_call_original
        search_service.call
        expect(search_service).to have_received(:legacy_msp_portals)
      end
    end
    context 'when it is ESM Mode' do
      it 'should call the ESM Portals' do
        allow_any_instance_of(Account).to receive(:features_included?).with(anything).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:multiple_portals).and_return(false)
        allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
        search_service = Portal::Search.new({ query: 'test' })
        allow(search_service).to receive(:esm_portals).and_call_original
        search_service.call
        expect(search_service).to have_received(:esm_portals)
      end
    end
  end
end
