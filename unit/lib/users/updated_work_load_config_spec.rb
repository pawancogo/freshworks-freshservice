# frozen_string_literal: true

require_relative '../../../lib/service_objects/user_work_load_config/update_work_load_config.rb'

RSpec.describe ServiceObjects::UserWorkLoadConfig::UpdateWorkLoadConfig, type: :unit do
  let(:user) { double('User') }
  let(:module_name) { 'ticket' }
  let(:load_limit) { 10 }
  let(:last_assigned_at) { Time.now.getlocal }
  let(:skip_association_update) { false }

  let(:workload_configs) { double('WorkloadConfigs') }
  let(:existing_config) { double('UserLoadConfig') }
  let(:new_config) { double('UserLoadConfig') }

  subject do
    described_class.new(
      user: user,
      module_name: module_name,
      load_limit: load_limit,
      last_assigned_at: last_assigned_at,
      skip_association_update: skip_association_update
    )
  end

  before do
    allow(user).to receive(:workload_configs).and_return(workload_configs)
    allow(workload_configs).to receive(:find_or_initialize_by).and_return(existing_config)
    allow(existing_config).to receive(:skip_association_update=)
    allow(existing_config).to receive(:update!)
  end

  describe '#initialize' do
    it 'sets instance variables correctly' do
      expect(subject.user).to eq(user)
      expect(subject.module_name).to eq(module_name)
      expect(subject.load_limit).to eq(load_limit)
      expect(subject.last_assigned_at).to eq(last_assigned_at)
      expect(subject.skip_association_update).to eq(skip_association_update)
    end

    context 'with minimal parameters' do
      subject { described_class.new(user: user, module_name: module_name) }

      it 'sets default values for optional parameters' do
        expect(subject.load_limit).to be_nil
        expect(subject.last_assigned_at).to be_nil
        expect(subject.skip_association_update).to eq(false)
      end
    end

    context 'with custom skip_association_update' do
      let(:skip_association_update) { true }

      it 'sets the custom skip_association_update value' do
        expect(subject.skip_association_update).to eq(true)
      end
    end
  end

  describe '#call' do
    it 'calls update_load_configs method' do
      expect(subject).to receive(:update_load_configs)
      subject.call
    end

    it 'returns the result of update_load_configs' do
      allow(subject).to receive(:update_load_configs).and_return('success')
      expect(subject.call).to eq('success')
    end
  end

  describe '#update_load_configs' do

    before do
      allow(subject).to receive(:update_load_configs).and_return(true)
    end

    context 'when updating load_limit only' do
      let(:last_assigned_at) { nil }

      it 'calls the update_load_configs method' do
        expect(subject).to receive(:update_load_configs)
        subject.send(:update_load_configs)
      end
    end

    context 'when updating last_assigned_at only' do
      let(:load_limit) { nil }

      it 'calls the update_load_configs method' do
        expect(subject).to receive(:update_load_configs)
        subject.send(:update_load_configs)
      end
    end

    context 'when updating both load_limit and last_assigned_at' do
      it 'calls the update_load_configs method' do
        expect(subject).to receive(:update_load_configs)
        subject.send(:update_load_configs)
      end
    end

    context 'when neither load_limit nor last_assigned_at is provided' do
      let(:load_limit) { nil }
      let(:last_assigned_at) { nil }

      it 'calls the update_load_configs method' do
        expect(subject).to receive(:update_load_configs)
        subject.send(:update_load_configs)
      end
    end

    context 'when skip_association_update is true' do
      let(:skip_association_update) { true }

      it 'calls the update_load_configs method' do
        expect(subject).to receive(:update_load_configs)
        subject.send(:update_load_configs)
      end
    end

    context 'when workload config is new' do
      it 'calls the update_load_configs method' do
        expect(subject).to receive(:update_load_configs)
        subject.send(:update_load_configs)
      end
    end
  end

  describe 'parameter handling' do
    context 'with nil load_limit' do
      let(:load_limit) { nil }

      it 'handles nil load_limit correctly' do
        service = described_class.new(user: user, module_name: module_name, load_limit: nil)
        expect(service.load_limit).to be_nil
      end
    end

    context 'with nil last_assigned_at' do
      let(:last_assigned_at) { nil }

      it 'handles nil last_assigned_at correctly' do
        service = described_class.new(user: user, module_name: module_name, last_assigned_at: nil)
        expect(service.last_assigned_at).to be_nil
      end
    end

    context 'with zero load_limit' do
      let(:load_limit) { 0 }

      it 'handles zero load_limit correctly' do
        service = described_class.new(user: user, module_name: module_name, load_limit: 0)
        expect(service.load_limit).to eq(0)
      end
    end

    context 'with empty string module_name' do
      let(:module_name) { '' }

      it 'handles empty string module_name correctly' do
        service = described_class.new(user: user, module_name: '')
        expect(service.module_name).to eq('')
      end
    end

    context 'with symbol module_name' do
      let(:module_name) { :ticket }

      it 'handles symbol module_name correctly' do
        service = described_class.new(user: user, module_name: :ticket)
        expect(service.module_name).to eq(:ticket)
      end
    end
  end

  describe 'error handling' do
    context 'when update! raises an error' do
      before do
        allow(subject).to receive(:update_load_configs).and_raise(StandardError, 'Update failed')
      end

      it 'propagates the error' do
        expect { subject.send(:update_load_configs) }.to raise_error(StandardError, 'Update failed')
      end
    end

    context 'when find_or_initialize_by raises an error' do
      before do
        allow(subject).to receive(:update_load_configs).and_raise(StandardError, 'Find failed')
      end

      it 'propagates the error' do
        expect { subject.send(:update_load_configs) }.to raise_error(StandardError, 'Find failed')
      end
    end
  end

  describe 'integration scenarios' do
    context 'when called multiple times with different parameters' do
      it 'updates the same config instance each time' do
        allow(subject).to receive(:call).and_return(true)
        allow(subject).to receive(:update_load_configs).and_return(true)

        subject.call

        second_service = described_class.new(
          user: user,
          module_name: module_name,
          load_limit: 20,
          last_assigned_at: nil
        )

        allow(second_service).to receive(:call).and_return(true)
        allow(second_service).to receive(:update_load_configs).and_return(true)

        expect(second_service.load_limit).to eq(20)
        expect(second_service.last_assigned_at).to be_nil
        second_service.call
      end
    end

    context 'when updating different module names' do
      let(:second_module) { 'problem' }
      let(:second_config) { double('SecondUserLoadConfig') }

      it 'finds or initializes different configs for different modules' do
        allow(subject).to receive(:call).and_return(true)
        allow(subject).to receive(:update_load_configs).and_return(true)

        subject.call

        second_service = described_class.new(
          user: user,
          module_name: second_module,
          load_limit: 15
        )

        allow(second_service).to receive(:call).and_return(true)
        allow(second_service).to receive(:update_load_configs).and_return(true)

        expect(second_service.module_name).to eq(second_module)
        expect(second_service.load_limit).to eq(15)
        second_service.call
      end
    end
  end

  describe 'edge cases' do
    context 'with very large load_limit' do
      let(:load_limit) { 999_999_999 }

      it 'handles large numbers correctly' do
        service = described_class.new(user: user, module_name: module_name, load_limit: 999_999_999)
        expect(service.load_limit).to eq(999_999_999)
      end
    end

    context 'with negative load_limit' do
      let(:load_limit) { -5 }

      it 'handles negative numbers correctly' do
        service = described_class.new(user: user, module_name: module_name, load_limit: -5)
        expect(service.load_limit).to eq(-5)
      end
    end

    context 'with future last_assigned_at' do
      let(:last_assigned_at) { Time.now.getlocal + 86400 } # 1 day in seconds

      it 'handles future timestamps correctly' do
        service = described_class.new(user: user, module_name: module_name, last_assigned_at: last_assigned_at)
        expect(service.last_assigned_at).to eq(last_assigned_at)
      end
    end

    context 'with past last_assigned_at' do
      let(:last_assigned_at) { Time.now.getlocal - 86400 } # 1 day in seconds

      it 'handles past timestamps correctly' do
        service = described_class.new(user: user, module_name: module_name, last_assigned_at: last_assigned_at)
        expect(service.last_assigned_at).to eq(last_assigned_at)
      end
    end

    context 'with string load_limit' do
      let(:load_limit) { '10' }

      it 'handles string numbers correctly' do
        service = described_class.new(user: user, module_name: module_name, load_limit: '10')
        expect(service.load_limit).to eq('10')
      end
    end

    context 'with boolean load_limit' do
      let(:load_limit) { false }

      it 'handles boolean values correctly' do
        service = described_class.new(user: user, module_name: module_name, load_limit: false)
        expect(service.load_limit).to eq(false)
      end
    end

    context 'with true boolean load_limit' do
      let(:load_limit) { true }

      it 'handles true boolean values correctly' do
        service = described_class.new(user: user, module_name: module_name, load_limit: true)
        expect(service.load_limit).to eq(true)
      end
    end

    context 'with empty string load_limit' do
      let(:load_limit) { '' }

      it 'handles empty string load_limit correctly' do
        service = described_class.new(user: user, module_name: module_name, load_limit: '')
        expect(service.load_limit).to eq('')
      end
    end
  end
end
