# frozen_string_literal: true

require "#{ROOT}/lib/shared/services/entity_service"

RSpec.describe Shared::Services::EntityService, type: :unit do
  # Create a mock class inside the describe context
  class MockProblemPublicInterface
    def initialize; end
    def load_entity(entity_id:, entity_type:); end
  end

  let(:params) do
    {
      module_type: 'problem',
      module_id: '123'
    }
  end

  let(:public_interface_class) { MockProblemPublicInterface }
  let(:public_interface_instance) { instance_double(MockProblemPublicInterface) }
  let(:entity) { instance_double('Itil::Problem', id: 1, display_id: 123) }

  before do
    stub_const('Problem::Services::PublicInterface', public_interface_class)
    allow(public_interface_class).to receive(:new).and_return(public_interface_instance)
    allow(public_interface_instance).to receive(:load_entity).and_return(entity)
  end

  subject(:service) { described_class.new(params) }

  describe 'inheritance' do
    it 'inherits from ApplicationService' do
      expect(described_class.superclass).to eq(ApplicationService)
    end
  end

  describe 'constants' do
    describe 'MODULE_NAME_TO_CLASS_MAP' do
      it 'maps problem to Problem::Services::PublicInterface' do
        expect(described_class::MODULE_NAME_TO_CLASS_MAP[:problem]).to eq('::Problem::Services::PublicInterface')
      end

      it 'maps ticket_task to Task::Services::PublicInterface' do
        expect(described_class::MODULE_NAME_TO_CLASS_MAP[:ticket_task]).to eq('::Task::Services::PublicInterface')
      end

      it 'maps problem_task to Task::Services::PublicInterface' do
        expect(described_class::MODULE_NAME_TO_CLASS_MAP[:problem_task]).to eq('::Task::Services::PublicInterface')
      end

      it 'maps change_task to Task::Services::PublicInterface' do
        expect(described_class::MODULE_NAME_TO_CLASS_MAP[:change_task]).to eq('::Task::Services::PublicInterface')
      end

      it 'has correct number of mappings' do
        expect(described_class::MODULE_NAME_TO_CLASS_MAP.keys).to contain_exactly(:change_task, :problem, :problem_task, :ticket_task)
      end
    end
  end

  describe 'initialization' do
    it 'sets entity_type from params module_type' do
      expect(service.entity_type).to eq('problem')
    end

    it 'converts module_id to integer and sets entity_id' do
      expect(service.entity_id).to eq(123)
    end

    it 'provides attr_reader for entity_type and entity_id' do
      expect(service).to respond_to(:entity_type)
      expect(service).to respond_to(:entity_id)
    end

    context 'with symbol module_type' do
      let(:params) { { module_type: :problem, module_id: '456' } }

      it 'handles symbol module_type' do
        expect(service.entity_type).to eq(:problem)
        expect(service.entity_id).to eq(456)
      end
    end

    context 'with integer module_id' do
      let(:params) { { module_type: 'problem', module_id: 789 } }

      it 'handles integer module_id' do
        expect(service.entity_id).to eq(789)
      end
    end

    context 'with string numeric module_id' do
      let(:params) { { module_type: 'problem', module_id: '999' } }

      it 'converts string to integer' do
        expect(service.entity_id).to eq(999)
      end
    end

    context 'with nil module_id' do
      let(:params) { { module_type: 'problem', module_id: nil } }

      it 'converts nil to 0' do
        expect(service.entity_id).to eq(0)
      end
    end

    context 'with non-numeric module_id' do
      let(:params) { { module_type: 'problem', module_id: 'abc' } }

      it 'converts non-numeric string to 0' do
        expect(service.entity_id).to eq(0)
      end
    end
  end

  describe '#entity' do
    it 'creates new instance of public interface' do
      service.entity

      expect(public_interface_class).to have_received(:new)
    end

    it 'calls load_entity with entity_id and entity_type' do
      service.entity

      expect(public_interface_instance).to have_received(:load_entity).with(entity_id: 123, entity_type: 'problem')
    end

    it 'returns the entity from public interface' do
      result = service.entity

      expect(result).to eq(entity)
    end

    context 'with different module types' do
      context 'when module_type is problem' do
        let(:params) { { module_type: 'problem', module_id: '123' } }

        it 'uses Problem::Services::PublicInterface' do
          service.entity

          expect(public_interface_class).to have_received(:new)
          expect(public_interface_instance).to have_received(:load_entity).with(entity_id: 123, entity_type: 'problem')
        end
      end

      shared_examples 'uses Task::Services::PublicInterface' do |module_type, module_id|
        let(:params) { { module_type: module_type, module_id: module_id } }
        let(:task_interface_class) { class_double('Task::Services::PublicInterface') }
        let(:task_interface_instance) { instance_double('Task::Services::PublicInterface') }

        before do
          stub_const('Task::Services::PublicInterface', task_interface_class)
          allow(task_interface_class).to receive(:new).and_return(task_interface_instance)
          allow(task_interface_instance).to receive(:load_entity).and_return(entity)
        end

        it 'uses Task::Services::PublicInterface' do
          service.entity

          expect(task_interface_class).to have_received(:new)
          expect(task_interface_instance).to have_received(:load_entity).with(entity_id: module_id.to_i, entity_type: module_type)
        end
      end

      context 'when module_type is ticket_task' do
        include_examples 'uses Task::Services::PublicInterface', 'ticket_task', '456'
      end

      context 'when module_type is problem_task' do
        include_examples 'uses Task::Services::PublicInterface', 'problem_task', '789'
      end

      context 'when module_type is change_task' do
        include_examples 'uses Task::Services::PublicInterface', 'change_task', '101'
      end

      context 'when module_type is symbol' do
        let(:params) { { module_type: :problem, module_id: '123' } }

        it 'converts symbol to symbol for lookup' do
          service.entity

          expect(public_interface_class).to have_received(:new)
          expect(public_interface_instance).to have_received(:load_entity).with(entity_id: 123, entity_type: :problem)
        end
      end
    end

    context 'with different module_id values' do
      context 'with zero module_id' do
        let(:params) { { module_type: 'problem', module_id: 0 } }

        it 'passes 0 as entity_id' do
          service.entity

          expect(public_interface_instance).to have_received(:load_entity).with(entity_id: 0, entity_type: 'problem')
        end
      end

      context 'with large module_id' do
        let(:params) { { module_type: 'problem', module_id: '999999999' } }

        it 'handles large numbers correctly' do
          service.entity

          expect(public_interface_instance).to have_received(:load_entity).with(entity_id: 999999999, entity_type: 'problem')
        end
      end
    end
  end

  describe 'private methods' do
    describe '#public_interface' do
      it 'uses const_get to load the interface class' do
        expect(Object).to receive(:const_get).with('::Problem::Services::PublicInterface').and_return(public_interface_class)

        service.send(:public_interface)
      end

      it 'returns the public interface class' do
        result = service.send(:public_interface)

        expect(result).to eq(public_interface_class)
      end

      context 'with symbol module_type' do
        let(:params) { { module_type: :problem, module_id: '123' } }

        it 'converts module_type to symbol for lookup' do
          expect(Object).to receive(:const_get).with('::Problem::Services::PublicInterface').and_return(public_interface_class)

          service.send(:public_interface)
        end
      end
    end
  end

  describe 'error handling' do
    context 'when module_type is not mapped' do
      let(:params) { { module_type: 'unknown_module', module_id: '123' } }

      it 'raises error when const_get fails' do
        expect do
          service.entity
        end.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when module_type is nil' do
      let(:params) { { module_type: nil, module_id: '123' } }

      it 'raises error when trying to convert nil to symbol' do
        expect do
          service.entity
        end.to raise_error(NoMethodError, /undefined method.*to_sym.*for nil/)
      end
    end

    context 'when const_get raises NameError' do
      before do
        allow(Object).to receive(:const_get).and_raise(NameError, 'uninitialized constant')
      end

      it 'propagates NameError' do
        expect do
          service.entity
        end.to raise_error(NameError, 'uninitialized constant')
      end
    end

    context 'when public interface initialization fails' do
      before do
        allow(public_interface_class).to receive(:new).and_raise(StandardError, 'Interface initialization failed')
      end

      it 'propagates interface initialization errors' do
        expect do
          service.entity
        end.to raise_error(StandardError, 'Interface initialization failed')
      end
    end

    context 'when load_entity fails' do
      before do
        stub_const('ActiveRecord::RecordNotFound', Class.new(StandardError))
        allow(public_interface_instance).to receive(:load_entity).and_raise(ActiveRecord::RecordNotFound, 'Entity not found')
      end

      it 'propagates load_entity errors' do
        expect do
          service.entity
        end.to raise_error(ActiveRecord::RecordNotFound, 'Entity not found')
      end
    end

    context 'when params are missing' do
      it 'raises error when module_type is missing' do
        service = described_class.new(module_id: '123')
        expect do
          service.entity
        end.to raise_error(NoMethodError, /undefined method.*to_sym.*for nil/)
      end

      it 'returns 0 when module_id is missing' do
        service = described_class.new(module_type: 'problem')
        expect(service.entity_id).to eq(0)
      end

      it 'raises error when params is nil' do
        expect do
          described_class.new(nil)
        end.to raise_error(NoMethodError, /undefined method.*\[\].*for nil/)
      end
    end
  end

  describe 'integration scenarios' do
    context 'full workflow test' do
      let(:realistic_entity) do
        instance_double('Itil::Problem',
          id: 1,
          display_id: 123,
          subject: 'Test Problem',
          status: 'Open'
        )
      end

      before do
        allow(public_interface_instance).to receive(:load_entity).and_return(realistic_entity)
      end

      it 'completes full entity loading workflow' do
        result = service.entity

        expect(public_interface_class).to have_received(:new)
        expect(public_interface_instance).to have_received(:load_entity).with(entity_id: 123, entity_type: 'problem')
        expect(result).to eq(realistic_entity)
        expect(result.display_id).to eq(123)
        expect(result.subject).to eq('Test Problem')
      end
    end

    context 'when entity is not found' do
      before do
        allow(public_interface_instance).to receive(:load_entity).and_return(nil)
      end

      it 'returns nil when entity is not found' do
        result = service.entity

        expect(result).to be_nil
      end
    end
  end

  describe 'multiple calls behavior' do
    it 'creates new interface instance for each call' do
      service.entity
      service.entity

      expect(public_interface_class).to have_received(:new).twice
    end

    it 'calls load_entity for each call' do
      service.entity
      service.entity

      expect(public_interface_instance).to have_received(:load_entity).twice
    end
  end

  describe 'extensibility' do
    context 'when adding new module types' do
      before do
        # Temporarily modify the constant
        stub_const('Shared::Services::EntityService::MODULE_NAME_TO_CLASS_MAP', {
          problem: '::Problem::Services::PublicInterface',
          ticket: '::Ticket::Services::PublicInterface'
        })
      end

      let(:params) { { module_type: 'ticket', module_id: '456' } }
      let(:ticket_interface_class) { class_double('Ticket::Services::PublicInterface') }
      let(:ticket_interface_instance) { instance_double('Ticket::Services::PublicInterface') }
      let(:ticket_entity) { double('Ticket', id: 2, display_id: 456) }

      before do
        stub_const('Ticket::Services::PublicInterface', ticket_interface_class)
        allow(ticket_interface_class).to receive(:new).and_return(ticket_interface_instance)
        allow(ticket_interface_instance).to receive(:load_entity).and_return(ticket_entity)
      end

      it 'supports new module types when added to mapping' do
        result = service.entity

        expect(ticket_interface_class).to have_received(:new)
        expect(ticket_interface_instance).to have_received(:load_entity).with(entity_id: 456, entity_type: 'ticket')
        expect(result).to eq(ticket_entity)
      end
    end
  end
end
