# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::BusinessCalendarPopulator do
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

    it 'populates business calendar data' do
      expect { worker.perform(request_params) }.to change { BusinessCalendar.count }.by(100)
    end
  end

  context 'when additional_info is provided in args' do
    it 'populates data with additional_info' do
      allow(Rails.env).to receive(:production?).and_return false
      args = request_params.merge(additional_info: additional_info)
      worker.perform(args)
      recently_created_business_calendar = Account.current.business_calendar.last
      expect(recently_created_business_calendar.workspace_id).to eql(args[:additional_info][:workspace_id])
      expect(recently_created_business_calendar.description).to eql(args[:additional_info][:description])
    end
  end

  def request_params
    {
      populator_id: 1234,
      count: 1,
      data_model_name: 'business_calendar',
      func_name: 'business_calendars',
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
