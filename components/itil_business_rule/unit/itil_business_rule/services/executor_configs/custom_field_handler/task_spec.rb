# frozen_string_literal: true

unless defined?(ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Base)
  module ItilBusinessRule
    module Services
      module ExecutorConfigs
        module CustomFieldHandler
          Base = Class.new do
            attr_reader :module_id, :module_type

            def initialize(params:, condition_evaluator: nil)
              @module_id = params[:module_id]
              @module_type = params[:module_type]
            end
          end
        end
      end
    end
  end
end

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/executor_configs/custom_field_handler/task"

RSpec.describe ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Task, type: :unit do
  let(:module_id) { 123 }
  let(:module_type) { 'ticket_task' }
  let(:params) { { module_id: module_id, module_type: module_type } }
  let(:task_entity) { double('Task', id: module_id, display_id: module_id) }
  let(:task_interface) { instance_double('Task::Services::PublicInterface') }
  let(:privilege_validator_class) { class_double('Task::Services::PrivilegeValidator') }

  before do
    stub_const('Task::Services::PublicInterface', class_double('Task::Services::PublicInterface').as_stubbed_const)
    stub_const('Task::Services::PrivilegeValidator', privilege_validator_class.as_stubbed_const)

    allow(Task::Services::PublicInterface).to receive(:new).and_return(task_interface)
    allow(privilege_validator_class).to receive(:edit_privilege?).and_return(true)
  end

  subject(:handler) { described_class.new(params: params) }

  describe 'inheritance' do
    it 'inherits from Base' do
      expect(described_class.superclass).to eq(ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Base)
    end
  end

  describe '#filter_br_actions?' do
    context 'when edit_privilege? returns true' do
      before do
        allow(handler).to receive(:edit_privilege?).and_return(true)
      end

      it 'returns false' do
        expect(handler.filter_br_actions?).to be false
      end
    end

    context 'when edit_privilege? returns false' do
      before do
        allow(handler).to receive(:edit_privilege?).and_return(false)
      end

      it 'returns true' do
        expect(handler.filter_br_actions?).to be true
      end
    end
  end

  describe '#load_task' do
    before do
      allow(task_interface).to receive(:load_entity).with(
        entity_id: module_id,
        entity_type: module_type
      ).and_return(task_entity)
    end

    it 'creates new Task::Services::PublicInterface instance' do
      expect(Task::Services::PublicInterface).to receive(:new).and_return(task_interface)
      handler.send(:load_task)
    end

    it 'calls load_entity with module_id and module_type' do
      expect(task_interface).to receive(:load_entity).with(
        entity_id: module_id,
        entity_type: module_type
      )
      handler.send(:load_task)
    end

    it 'returns the loaded entity' do
      result = handler.send(:load_task)
      expect(result).to eq(task_entity)
    end

    context 'with different module types' do
      context 'when module_type is problem_task' do
        let(:module_type) { 'problem_task' }

        before do
          allow(task_interface).to receive(:load_entity).with(
            entity_id: module_id,
            entity_type: 'problem_task'
          ).and_return(task_entity)
        end

        it 'calls load_entity with problem_task module_type' do
          expect(task_interface).to receive(:load_entity).with(
            entity_id: module_id,
            entity_type: 'problem_task'
          )
          handler.send(:load_task)
        end
      end

      context 'when module_type is change_task' do
        let(:module_type) { 'change_task' }

        before do
          allow(task_interface).to receive(:load_entity).with(
            entity_id: module_id,
            entity_type: 'change_task'
          ).and_return(task_entity)
        end

        it 'calls load_entity with change_task module_type' do
          expect(task_interface).to receive(:load_entity).with(
            entity_id: module_id,
            entity_type: 'change_task'
          )
          handler.send(:load_task)
        end
      end
    end
  end

  describe '#task_entity' do
    before do
      allow(task_interface).to receive(:load_entity).with(
        entity_id: module_id,
        entity_type: module_type
      ).and_return(task_entity)
    end

    it 'memoizes the loaded entity' do
      first_call = handler.send(:task_entity)
      second_call = handler.send(:task_entity)

      expect(first_call).to eq(second_call)
      expect(task_interface).to have_received(:load_entity).once
    end

    it 'returns the task entity' do
      result = handler.send(:task_entity)
      expect(result).to eq(task_entity)
    end
  end

  describe '#edit_privilege?' do
    context 'when task_entity is present' do
      before do
        allow(handler).to receive(:task_entity).and_return(task_entity)
        allow(privilege_validator_class).to receive(:edit_privilege?).with(
          module_type: module_type,
          entity: task_entity
        ).and_return(true)
      end

      it 'calls PrivilegeValidator.edit_privilege? with correct parameters' do
        expect(privilege_validator_class).to receive(:edit_privilege?).with(
          module_type: module_type,
          entity: task_entity
        )
        handler.send(:edit_privilege?)
      end

      it 'returns the result from PrivilegeValidator' do
        result = handler.send(:edit_privilege?)
        expect(result).to be true
      end
    end

    context 'when task_entity is nil' do
      before do
        allow(handler).to receive(:task_entity).and_return(nil)
      end

      it 'returns false' do
        result = handler.send(:edit_privilege?)
        expect(result).to be false
      end

      it 'does not call PrivilegeValidator' do
        expect(privilege_validator_class).not_to receive(:edit_privilege?)
        handler.send(:edit_privilege?)
      end
    end

    context 'with different module types' do
      context 'when module_type is problem_task' do
        let(:module_type) { 'problem_task' }

        before do
          allow(handler).to receive(:task_entity).and_return(task_entity)
          allow(privilege_validator_class).to receive(:edit_privilege?).with(
            module_type: 'problem_task',
            entity: task_entity
          ).and_return(false)
        end

        it 'calls PrivilegeValidator with problem_task module_type' do
          expect(privilege_validator_class).to receive(:edit_privilege?).with(
            module_type: 'problem_task',
            entity: task_entity
          )
          handler.send(:edit_privilege?)
        end
      end

      context 'when module_type is change_task' do
        let(:module_type) { 'change_task' }

        before do
          allow(handler).to receive(:task_entity).and_return(task_entity)
          allow(privilege_validator_class).to receive(:edit_privilege?).with(
            module_type: 'change_task',
            entity: task_entity
          ).and_return(false)
        end

        it 'calls PrivilegeValidator with change_task module_type' do
          expect(privilege_validator_class).to receive(:edit_privilege?).with(
            module_type: 'change_task',
            entity: task_entity
          )
          handler.send(:edit_privilege?)
        end
      end
    end
  end
end
