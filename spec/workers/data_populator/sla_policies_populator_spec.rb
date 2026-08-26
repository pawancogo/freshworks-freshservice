# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::SlaPoliciesPopulator do
  include WorkspacesHelper

  let(:worker) { described_class.new }

  context 'when environment is production' do
    it 'skips process when environment is production' do
      allow(Rails.env).to receive(:production?).and_return true
      Sidekiq::Testing.inline! do
        args = request_params
        SidekiqWorker.enqueue(Kernel.const_get("DataPopulator::#{args[:data_model_name].camelcase}Populator"), args)
        expect_any_instance_of(FactoryBot).not_to receive(:create_list)
      end
    end
  end

  context 'when environment is not production' do
    before do
      allow(Rails.env).to receive(:production?).and_return false
    end

    it 'populates sla policy data' do
      expect { worker.perform(request_params) }.to change { Helpdesk::SlaPolicy.count }.by(100)
    end

    it 'populates sla details for all priorities for each sla policy created' do
      expect { worker.perform(request_params) }.to change { Helpdesk::SlaDetail.count }.by(400)
    end

    context 'when additional_info is provided in args' do
      it 'populates data with additional_info' do
        args = request_params.merge(additional_info: additional_info)
        worker.perform(args)
        recently_created_sla_policy = Account.current.sla_policies.last
        expect(recently_created_sla_policy.workspace_id).to eql(args[:additional_info][:workspace_id].to_i)
        expect(recently_created_sla_policy.description).to eql(args[:additional_info][:description])
      end
    end

    context 'when association is not overridden in derived class' do
      it 'posts a populator failed event to central' do
        expect(worker).to receive(:push_populator_failed_event)
        worker.perform(request_params.merge(additional_info: { associations: [{ name: 'random', count: 1 }] }))
      end
    end
  end

  context 'when workspace_id is not set' do
    it 'fails to populate data and sends an failed data population central event' do
      allow(Rails.env).to receive(:production?).and_return false
      allow(Workspace).to receive(:current).and_return(nil)
      expect(worker).to receive(:push_populator_failed_event)
      expect { worker.perform(request_params) }.to change { Helpdesk::SlaDetail.count }.by(0)
    end
  end

  def request_params
    {
      populator_id: 1234,
      count: 100,
      data_model_name: 'sla_policies',
      func_name: 'ticket_sla_policies',
      accounts: @account.id,
      batch_count: 100,
      additional_info: {}
    }
  end

  def additional_info
    {
      description: 'test desc',
      workspace_id: Workspace.current.id.to_s
    }
  end
end
