# frozen_string_literal: true

require 'rails_helper'

RSpec.describe InstanceManagement::FilterInstanceConfiguration, type: :lib do
  let(:account) { double('Account') }
  let(:workspace) { double('Workspace') }
  let(:params) { {} }
  let(:filter_instance) { described_class.new(account, workspace, params) }

  before do
    allow(filter_instance).to receive(:current_account).and_return(account)
    allow(filter_instance).to receive(:current_workspace).and_return(workspace)
  end

  describe '#filter_loop_configurations' do
    let(:workflows) { double('Workflows') }
    let(:loop_workflow_ids) { [1, 2, 3] }

    before do
      allow(account).to receive(:workflows).and_return(workflows)
      allow(workflows).to receive(:where).with(workflow_type: Workflow::TYPES[:loop_block]).and_return(workflows)
      allow(workflows).to receive(:ids).and_return(loop_workflow_ids)
    end

    context 'when filter_configurations is blank' do
      it 'returns the blank filter_configurations' do
        result = filter_instance.send(:filter_loop_configurations, nil)
        expect(result).to be_nil
      end
    end

    context 'when filter_configurations is empty' do
      it 'returns the empty filter_configurations' do
        result = filter_instance.send(:filter_loop_configurations, [])
        expect(result).to eq([])
      end
    end

    context 'when first configuration is not a subflow type' do
      let(:filter_configurations) { double('FilterConfigurations') }
      let(:first_config) { double('Config', module_type: 'OtherConfiguration') }

      before do
        allow(filter_configurations).to receive(:present?).and_return(true)
        allow(filter_configurations).to receive(:first).and_return(first_config)
        allow(first_config).to receive(:module_type).and_return('OtherConfiguration')
      end

      it 'returns filter_configurations without filtering' do
        result = filter_instance.send(:filter_loop_configurations, filter_configurations)
        expect(result).to eq(filter_configurations)
      end
    end

    context 'when first configuration is a subflow type' do
      let(:filter_configurations) { double('FilterConfigurations') }
      let(:first_config) { double('Config', module_type: 'TicketSubflowConfiguration') }

      before do
        allow(filter_configurations).to receive(:present?).and_return(true)
        allow(filter_configurations).to receive(:first).and_return(first_config)
        allow(first_config).to receive(:module_type).and_return('TicketSubflowConfiguration')
        allow(filter_configurations).to receive(:where).and_return(filter_configurations)
      end

      it 'filters out configurations with loop block workflows' do
        expect(filter_configurations).to receive(:where).with(
          "instance_configurations.entity_id not IN (?)",
          loop_workflow_ids
        )

        result = filter_instance.send(:filter_loop_configurations, filter_configurations)
        expect(result).to eq(filter_configurations)
      end
    end

    context 'when first configuration is ChangeSubflowConfiguration' do
      let(:filter_configurations) { double('FilterConfigurations') }
      let(:first_config) { double('Config', module_type: 'ChangeSubflowConfiguration') }

      before do
        allow(filter_configurations).to receive(:present?).and_return(true)
        allow(filter_configurations).to receive(:first).and_return(first_config)
        allow(first_config).to receive(:module_type).and_return('ChangeSubflowConfiguration')
        allow(filter_configurations).to receive(:where).and_return(filter_configurations)
      end

      it 'filters out configurations with loop block workflows' do
        expect(filter_configurations).to receive(:where).with(
          "instance_configurations.entity_id not IN (?)",
          loop_workflow_ids
        )

        result = filter_instance.send(:filter_loop_configurations, filter_configurations)
        expect(result).to eq(filter_configurations)
      end
    end

    context 'when first configuration is ProblemSubflowConfiguration' do
      let(:filter_configurations) { double('FilterConfigurations') }
      let(:first_config) { double('Config', module_type: 'ProblemSubflowConfiguration') }

      before do
        allow(filter_configurations).to receive(:present?).and_return(true)
        allow(filter_configurations).to receive(:first).and_return(first_config)
        allow(first_config).to receive(:module_type).and_return('ProblemSubflowConfiguration')
        allow(filter_configurations).to receive(:where).and_return(filter_configurations)
      end

      it 'filters out configurations with loop block workflows' do
        expect(filter_configurations).to receive(:where).with(
          "instance_configurations.entity_id not IN (?)",
          loop_workflow_ids
        )

        result = filter_instance.send(:filter_loop_configurations, filter_configurations)
        expect(result).to eq(filter_configurations)
      end
    end

    context 'when first configuration is ReleaseSubflowConfiguration' do
      let(:filter_configurations) { double('FilterConfigurations') }
      let(:first_config) { double('Config', module_type: 'ReleaseSubflowConfiguration') }

      before do
        allow(filter_configurations).to receive(:present?).and_return(true)
        allow(filter_configurations).to receive(:first).and_return(first_config)
        allow(first_config).to receive(:module_type).and_return('ReleaseSubflowConfiguration')
        allow(filter_configurations).to receive(:where).and_return(filter_configurations)
      end

      it 'filters out configurations with loop block workflows' do
        expect(filter_configurations).to receive(:where).with(
          "instance_configurations.entity_id not IN (?)",
          loop_workflow_ids
        )

        result = filter_instance.send(:filter_loop_configurations, filter_configurations)
        expect(result).to eq(filter_configurations)
      end
    end

    context 'when first configuration is IttaskSubflowConfiguration' do
      let(:filter_configurations) { double('FilterConfigurations') }
      let(:first_config) { double('Config', module_type: 'IttaskSubflowConfiguration') }

      before do
        allow(filter_configurations).to receive(:present?).and_return(true)
        allow(filter_configurations).to receive(:first).and_return(first_config)
        allow(first_config).to receive(:module_type).and_return('IttaskSubflowConfiguration')
        allow(filter_configurations).to receive(:where).and_return(filter_configurations)
      end

      it 'filters out configurations with loop block workflows' do
        expect(filter_configurations).to receive(:where).with(
          "instance_configurations.entity_id not IN (?)",
          loop_workflow_ids
        )
        result = filter_instance.send(:filter_loop_configurations, filter_configurations)
        expect(result).to eq(filter_configurations)
      end
    end

    context 'when there are no loop block workflows (empty array case)' do
      let(:filter_configurations) { double('FilterConfigurations') }
      let(:first_config) { double('Config', module_type: 'TicketSubflowConfiguration') }
      let(:empty_loop_workflow_ids) { [] }

      before do
        allow(filter_configurations).to receive(:present?).and_return(true)
        allow(filter_configurations).to receive(:first).and_return(first_config)
        allow(first_config).to receive(:module_type).and_return('TicketSubflowConfiguration')
        allow(workflows).to receive(:ids).and_return(empty_loop_workflow_ids)
      end

      it 'returns all configurations without filtering (MySQL compatibility fix)' do
        # Should NOT call where method when loop_block_ids is empty
        expect(filter_configurations).not_to receive(:where)
        result = filter_instance.send(:filter_loop_configurations, filter_configurations)
        expect(result).to eq(filter_configurations)
      end

      it 'handles the case where account has no loop block workflows' do
        # This test ensures that when there are no loop block workflows,
        # we don't accidentally filter out all configurations due to MySQL's
        # NOT IN (empty_array) behavior which returns no rows
        result = filter_instance.send(:filter_loop_configurations, filter_configurations)
        expect(result).to eq(filter_configurations)
      end
    end

    context 'when there are loop block workflows (non-empty array case)' do
      let(:filter_configurations) { double('FilterConfigurations') }
      let(:first_config) { double('Config', module_type: 'TicketSubflowConfiguration') }
      let(:non_empty_loop_workflow_ids) { [1, 2, 3] }

      before do
        allow(filter_configurations).to receive(:present?).and_return(true)
        allow(filter_configurations).to receive(:first).and_return(first_config)
        allow(first_config).to receive(:module_type).and_return('TicketSubflowConfiguration')
        allow(workflows).to receive(:ids).and_return(non_empty_loop_workflow_ids)
        allow(filter_configurations).to receive(:where).and_return(filter_configurations)
      end

      it 'applies the NOT IN filter when loop block workflows exist' do
        expect(filter_configurations).to receive(:where).with(
          "instance_configurations.entity_id not IN (?)",
          non_empty_loop_workflow_ids
        )
        result = filter_instance.send(:filter_loop_configurations, filter_configurations)
        expect(result).to eq(filter_configurations)
      end
    end
  end
end
