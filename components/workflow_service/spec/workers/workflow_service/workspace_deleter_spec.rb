# frozen_string_literal: true

require_relative '../../spec_helper'

module WorkflowService
  RSpec.describe WorkspaceDeleter do
    let(:proxy_obj) { Faraday::Response.new(status: 201, body: {}) }

    it 'successfully calls to delete workspace service perform api' do
      allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj)
      JwtHelper.build_service_jwe(private_key: PRIVATE_KEY, sub: 'fs-workflow')
      response = WorkspaceDeleter.new.perform({})
      expect(response.status).to be 201
    end

    describe '.enqueue' do
      it 'enqueues the WorkspaceDeleter worker with given arguments' do
        args = { key1: 'value1', key2: 'value2' }
        expect(SidekiqWorker).to receive(:enqueue).with(WorkflowService::WorkspaceDeleter, args)
        described_class.enqueue(args)
      end
    end
  end
end
