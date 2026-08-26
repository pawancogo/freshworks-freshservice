# frozen_string_literal: true

require_relative '../../spec_helper'

module WorkflowService
  RSpec.describe DeleteWorkspaceService do
    describe '#perform' do
      PRODUCT_NAME = 'freshservice'.freeze

      it 'calls Proxy.new with the correct arguments' do
        proxy = double('Proxy', call: nil)

        expect(Proxy).to receive(:new).with(
          url: anything,
          request_method: :delete,
          body: {
            account_id: @account.id
          }
        ).and_return(proxy)
        expect(proxy).to receive(:call)
        described_class.new.perform({account_id: 1})
      end
    end
  end
end
