# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::BusinessCalendarPoliciesPopulator do
  include WorkspacesHelper

  let(:worker) { described_class.new }

  context 'when environment is production' do
    it 'skips process when environment is production' do
      @account.make_current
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

    it 'populates business calendar policy data' do
      expect { worker.perform(request_params) }.to change { BusinessCalendarPolicy.count }.by(100)
    end

    it 'populates business calendar based on batch_count' do
      expect { worker.perform(request_params.merge(batch_count: 10)) }.to change { BusinessCalendarPolicy.count }.by(10)
    end

    context 'when additional_info is provided in args' do
      it 'populates data with additional_info' do
        args = request_params.merge(additional_info: additional_info)
        worker.perform(args)
        recently_created_business_calendar_policy = Account.current.business_calendar_policies.last
        expect(recently_created_business_calendar_policy.workspace_id).to eql(args[:additional_info][:workspace_id])
        expect(recently_created_business_calendar_policy.description).to eql(args[:additional_info][:description])
      end
    end
  end

  def request_params
    {
      populator_id: 1234,
      count: 1,
      data_model_name: 'business_calendar_policies',
      func_name: 'ticket_business_calendar_policies',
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
