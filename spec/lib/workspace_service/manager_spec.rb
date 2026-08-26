# frozen_string_literal: true
require 'rspec'
require 'rails_helper'
require 'spec_helper'

RSpec.describe WorkspaceService::Manager do
  before do
    Account.first.make_current
  end

  describe '#get_service' do
    context 'when mode is itsm' do
      before do
        allow_any_instance_of(Account).to(receive(:msp?).and_return(false))
      end

      it 'returns an instance of WorkspacesService' do
        service = described_class.get_service
        expect(service).to be_an_instance_of(WorkspaceService::WorkspacesService)
      end
    end

    context 'when mode is msp' do
      before do
        allow_any_instance_of(Account).to(receive(:msp?).and_return(true))
      end

      it 'returns an instance of ClientsService' do
        service = described_class.get_service
        expect(service).to be_an_instance_of(WorkspaceService::ClientsService)
      end
    end
  end
end
