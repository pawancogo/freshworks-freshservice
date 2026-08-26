# frozen_string_literal: true

unless defined?(ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Base)
  module ItilBusinessRule
    module Services
      module ExecutorConfigs
        module CustomFieldHandler
          class Base
            attr_reader :module_id

            def initialize(params:, condition_evaluator: nil)
              @module_id = params[:module_id]
            end
          end
        end
      end
    end
  end
end

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/executor_configs/custom_field_handler/problem"

RSpec.describe ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Problem, type: :unit do
  let(:module_id) { 123 }
  let(:params) { { module_id: module_id } }
  let(:problem_entity) { double('Problem', id: module_id, display_id: module_id) }
  let(:problem_interface) { double('Problem::Services::PublicInterface') }

  before do
    stub_const('Problem::Services::PublicInterface', class_double('Problem::Services::PublicInterface').as_stubbed_const)
    stub_const('Users::Acl::PublicInterface', class_double('Users::Acl::PublicInterface').as_stubbed_const)

    allow(Problem::Services::PublicInterface).to receive(:new).and_return(problem_interface)
    allow(Users::Acl::PublicInterface).to receive(:privilege?).and_return(true)
  end

  subject(:handler) { described_class.new(params: params) }

  describe 'inheritance' do
    it 'inherits from Base' do
      expect(described_class.superclass).to eq(ItilBusinessRule::Services::ExecutorConfigs::CustomFieldHandler::Base)
    end
  end

  describe '#filter_br_actions?' do
    context 'when user has edit_problems privilege' do
      before do
        allow(problem_interface).to receive(:load_entity).with(entity_id: module_id).and_return(problem_entity)
        allow(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :edit_problems, entity: problem_entity).and_return(true)
      end

      it 'returns false when user has privilege' do
        expect(handler.filter_br_actions?).to be false
      end

      it 'calls ACL interface with correct parameters' do
        expect(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :edit_problems, entity: problem_entity)
        handler.filter_br_actions?
      end
    end

    context 'when user does not have edit_problems privilege' do
      before do
        allow(problem_interface).to receive(:load_entity).with(entity_id: module_id).and_return(problem_entity)
        allow(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :edit_problems, entity: problem_entity).and_return(false)
      end

      it 'returns true when user lacks privilege' do
        expect(handler.filter_br_actions?).to be true
      end
    end

    context 'when module_id is nil' do
      let(:params_without_module_id) { { module_id: nil } }
      subject(:handler_without_module_id) { described_class.new(params: params_without_module_id) }

      before do
        allow(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :edit_problems, entity: nil).and_return(false)
      end

      it 'returns true when module_id is nil' do
        expect(handler_without_module_id.filter_br_actions?).to be true
      end

      it 'does not call load_entity when module_id is nil' do
        expect(problem_interface).not_to receive(:load_entity)
        handler_without_module_id.filter_br_actions?
      end
    end

    context 'when entity cannot be loaded' do
      before do
        allow(problem_interface).to receive(:load_entity).with(entity_id: module_id).and_return(nil)
        allow(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :edit_problems, entity: nil).and_return(false)
      end

      it 'returns true when entity is nil' do
        expect(handler.filter_br_actions?).to be true
      end

      it 'handles nil entity gracefully' do
        expect { handler.filter_br_actions? }.not_to raise_error
      end
    end
  end

  describe '#load_module (private)' do
    context 'when module_id is present' do
      before do
        allow(problem_interface).to receive(:load_entity).with(entity_id: module_id).and_return(problem_entity)
      end

      it 'creates new Problem::Services::PublicInterface instance' do
        expect(Problem::Services::PublicInterface).to receive(:new).and_return(problem_interface)
        handler.send(:load_module)
      end

      it 'calls load_entity with display_id' do
        expect(problem_interface).to receive(:load_entity).with(entity_id: module_id).and_return(problem_entity)
        handler.send(:load_module)
      end

      it 'returns the loaded entity' do
        result = handler.send(:load_module)
        expect(result).to eq(problem_entity)
      end
    end

    context 'when module_id is nil' do
      let(:params_without_module_id) { { module_id: nil } }
      subject(:handler_without_module_id) { described_class.new(params: params_without_module_id) }

      it 'returns nil when module_id is nil' do
        result = handler_without_module_id.send(:load_module)
        expect(result).to be_nil
      end

      it 'does not call Problem::Services::PublicInterface when module_id is nil' do
        expect(Problem::Services::PublicInterface).not_to receive(:new)
        handler_without_module_id.send(:load_module)
      end
    end
  end

  describe 'integration with privilege checking' do
    it 'integrates load_module with filter_br_actions?' do
      allow(problem_interface).to receive(:load_entity).with(entity_id: module_id).and_return(problem_entity)
      allow(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :edit_problems, entity: problem_entity).and_return(true)

      # The load_module method should be called internally by filter_br_actions?
      expect(problem_interface).to receive(:load_entity).with(entity_id: module_id)
      handler.filter_br_actions?
    end

    it 'uses loaded entity for privilege checking' do
      allow(problem_interface).to receive(:load_entity).with(entity_id: module_id).and_return(problem_entity)

      expect(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :edit_problems, entity: problem_entity)
      handler.filter_br_actions?
    end
  end

  describe 'error handling' do
    context 'when Problem::Services::PublicInterface raises error' do
      before do
        allow(Problem::Services::PublicInterface).to receive(:new).and_raise(StandardError, 'Service error')
      end

      it 'propagates the error' do
        expect { handler.send(:load_module) }.to raise_error(StandardError, 'Service error')
      end
    end

    context 'when load_entity raises error' do
      before do
        allow(problem_interface).to receive(:load_entity).and_raise(StandardError, 'Load error')
      end

      it 'propagates the error' do
        expect { handler.send(:load_module) }.to raise_error(StandardError, 'Load error')
      end
    end

    context 'when privilege check raises error' do
      before do
        allow(problem_interface).to receive(:load_entity).with(entity_id: module_id).and_return(problem_entity)
        allow(Users::Acl::PublicInterface).to receive(:privilege?).and_raise(StandardError, 'Privilege error')
      end

      it 'propagates the error' do
        expect { handler.filter_br_actions? }.to raise_error(StandardError, 'Privilege error')
      end
    end
  end

  describe 'method visibility' do
    it 'has load_module as private method' do
      expect(described_class.private_method_defined?(:load_module)).to be true
    end

    it 'has filter_br_actions? as public method' do
      expect(described_class.method_defined?(:filter_br_actions?)).to be true
    end
  end

  describe 'different entity scenarios' do
    context 'when entity has different attributes' do
      let(:complex_entity) do
        double('Problem',
          id: module_id,
          display_id: module_id,
          title: 'Test Problem',
          status: 'open',
          priority: 'high'
        )
      end

      before do
        allow(problem_interface).to receive(:load_entity).with(entity_id: module_id).and_return(complex_entity)
        allow(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :edit_problems, entity: complex_entity).and_return(true)
      end

      it 'works with complex entity objects' do
        expect(handler.filter_br_actions?).to be false
      end
    end

    context 'when entity is a hash instead of object' do
      let(:hash_entity) { { 'id' => module_id, 'entity_id' => module_id } }

      before do
        allow(problem_interface).to receive(:load_entity).with(entity_id: module_id).and_return(hash_entity)
        allow(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :edit_problems, entity: hash_entity).and_return(false)
      end

      it 'works with hash entities' do
        expect(handler.filter_br_actions?).to be true
      end
    end
  end
end
