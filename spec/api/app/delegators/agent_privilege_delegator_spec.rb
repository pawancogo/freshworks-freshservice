# frozen_string_literal: true
require 'spec_helper'

RSpec.describe AgentPrivilegeDelegator, type: :validation do
  let(:current_user) { double('User') }
  let(:params) { {} }
  let(:delegator) { described_class.new(params, current_user) }

  describe '#initialize' do
    it 'sets current_user instance variable' do
      expect(delegator.current_user).to eq(current_user)
    end

    it 'sets work_schedule_id from params' do
      params_with_schedule = { work_schedule_id: 123 }
      delegator = described_class.new(params_with_schedule, current_user)
      expect(delegator.instance_variable_get(:@work_schedule_id)).to eq(123)
    end

    it 'sets workload_configs from params' do
      params_with_configs = { workload_configs: [{ 'module_name': 'ticket', 'load_limit': 10 }] }
      delegator = described_class.new(params_with_configs, current_user)
      expect(delegator.instance_variable_get(:@workload_configs)).to eq([{ 'module_name': 'ticket', 'load_limit': 10 }])
    end
  end

  describe 'validations' do
    context 'when work_schedule_id is present' do
      let(:params) { { work_schedule_id: 123 } }

      it 'runs validate_work_schedule_privilege validation' do
        expect(delegator).to receive(:validate_work_schedule_privilege)
        delegator.valid?
      end
    end

    context 'when work_schedule_id is not present' do
      let(:params) { { work_schedule_id: nil } }

      it 'does not run validate_work_schedule_privilege validation' do
        expect(delegator).not_to receive(:validate_work_schedule_privilege)
        delegator.valid?
      end
    end

    context 'when workload_configs is present' do
      let(:params) { { workload_configs: [{ 'module_name': 'ticket', 'load_limit': 10 }] } }

      it 'runs validate_workload_configs_privilege validation' do
        expect(delegator).to receive(:validate_workload_configs_privilege)
        delegator.valid?
      end
    end

    context 'when workload_configs is not present' do
      let(:params) { { workload_configs: nil } }

      it 'does not run validate_workload_configs_privilege validation' do
        expect(delegator).not_to receive(:validate_workload_configs_privilege)
        delegator.valid?
      end
    end
  end

  describe '#validate_work_schedule_privilege' do
    context 'when user has manage_work_schedule_privilege' do
      before do
        allow(current_user).to receive(:manage_work_schedule_privilege?).and_return(true)
      end

      it 'does not add access_denied error' do
        delegator.send(:validate_work_schedule_privilege)
        expect(delegator.errors[:access_denied]).to be_empty
      end
    end

    context 'when user does not have manage_work_schedule_privilege' do
      before do
        allow(current_user).to receive(:manage_work_schedule_privilege?).and_return(false)
      end

      it 'adds access_denied error' do
        delegator.send(:validate_work_schedule_privilege)
        expect(delegator.errors.messages[:access_denied].first).to include('You are not authorized to perform this action.')
      end
    end
  end

  describe '#validate_workload_configs_privilege' do
    context 'when user has manage_workload_configs_privilege' do
      before do
        allow(current_user).to receive(:manage_workload_configs_privilege?).and_return(true)
      end

      it 'does not add access_denied error' do
        delegator.send(:validate_workload_configs_privilege)
        expect(delegator.errors[:access_denied]).to be_empty
      end
    end

    context 'when user does not have manage_workload_configs_privilege' do
      before do
        allow(current_user).to receive(:manage_workload_configs_privilege?).and_return(false)
      end

      it 'adds access_denied error' do
        delegator.send(:validate_workload_configs_privilege)
        expect(delegator.errors.messages[:access_denied].first).to include('You are not authorized to perform this action.')
      end
    end
  end
end
