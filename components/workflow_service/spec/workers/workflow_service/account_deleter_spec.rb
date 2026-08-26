# frozen_string_literal: true

require_relative '../../spec_helper'

module WorkflowService
  RSpec.describe AccountDeleter do
    let(:proxy_obj) { Faraday::Response.new(status: 201, body: {}) }

    it 'successfully calls to delete account service perform api' do
      allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj)
      JwtHelper.build_service_jwe(private_key: PRIVATE_KEY, sub: 'fs-workflow')
      response = AccountDeleter.new.perform({})
      expect(response.status).to be 201
    end

    describe '.enqueue' do
      it 'enqueues the AccountDeleter worker with given arguments' do
        args = {  id: 1 }
        expect(SidekiqWorker).to receive(:enqueue).with(WorkflowService::AccountDeleter, args)
        described_class.enqueue
      end
    end
  end
end
