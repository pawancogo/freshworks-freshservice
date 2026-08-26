# frozen_string_literal: true

require 'spec_helper'

describe DataPopulator::VendorPopulator do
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

    it 'populates itil vendor data' do
      expect { worker.perform(request_params) }.to change { Itil::Vendor.count }.by(100)
    end
  end

  context 'when additional_info is provided in args' do
    it 'populates data with additional_info' do
      allow(Rails.env).to receive(:production?).and_return false
      args = request_params.merge(additional_info: additional_info)
      worker.perform(args)
      recently_created_vendor = Account.current.itil_vendors.last
      expect(recently_created_vendor.description).to eql(args[:additional_info][:description])
      expect(recently_created_vendor.user_id).to eql(args[:additional_info][:user_id])
    end
  end

  def request_params
    {
      populator_id: 1234,
      count: 100,
      data_model_name: 'vendor',
      func_name: 'itil_vendor',
      accounts: @account.id,
      batch_count: 100,
      additional_info: {}
    }
  end

  def additional_info
    {
      description: 'test desc',
      user_id: Account.current.users.sample.id
    }
  end
end
