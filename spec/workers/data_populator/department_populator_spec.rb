# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DataPopulator::DepartmentPopulator do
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

    context 'when function is department' do
      it 'populates department data' do
        expect { worker.perform(request_params) }.to change { Itil::Department.count }.by(100)
      end
    end
  end

  def request_params
    {
      populator_id: 1234,
      count: 100,
      batch_count: 100,
      data_model_name: 'department',
      func_name: 'itil_department',
      accounts: @account.id.to_s,
      additional_info: {}
    }
  end
end
