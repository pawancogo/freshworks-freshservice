# frozen_string_literal: true

require "#{ROOT}/lib/shared/services/privilege_validator"

RSpec.describe Shared::Services::PrivilegeValidator, type: :unit do
  let(:module_type) { 'problem' }
  let(:entity) { instance_double('Itil::Problem', id: 1, display_id: 123) }
  let(:acl_interface) { class_double('Users::Acl::PublicInterface') }
  let(:task_privilege_validator) { class_double('Task::Services::PrivilegeValidator') }

  before do
    stub_const('Users::Acl::PublicInterface', acl_interface)
    stub_const('Task::Services::PrivilegeValidator', task_privilege_validator)
    stub_const('Shared::Services::Constants', Module.new)
    stub_const('Shared::Services::Constants::TASK_MODULES', Set.new(%i[ticket_task change_task problem_task]))
  end

  subject(:validator) { described_class.new(module_type: module_type, entity: entity) }

  describe 'constants' do
    describe 'PRIVILEGE_MAP' do
      it 'maps problem to view_problems privilege' do
        expect(described_class::PRIVILEGE_MAP[:problem]).to eq(:view_problems)
      end

      it 'is frozen' do
        expect(described_class::PRIVILEGE_MAP).to be_frozen
      end
    end
  end

  describe 'initialization' do
    it 'sets module_type from parameter' do
      expect(validator.module_type).to eq(:problem)
    end

    it 'converts module_type string to symbol during initialization' do
      validator = described_class.new(module_type: 'problem', entity: entity)
      expect(validator.module_type).to be_a(Symbol)
      expect(validator.module_type).to eq(:problem)
    end

    it 'handles symbol module_type' do
      validator = described_class.new(module_type: :problem, entity: entity)
      expect(validator.module_type).to eq(:problem)
    end

    it 'sets entity from parameter' do
      expect(validator.entity).to eq(entity)
    end

    it 'sets entity to nil when not provided' do
      validator = described_class.new(module_type: module_type)
      expect(validator.entity).to be_nil
    end

    it 'provides attr_reader for module_type and entity' do
      expect(validator).to respond_to(:module_type)
      expect(validator).to respond_to(:entity)
    end
  end

  describe '#privilege_present?' do
    context 'for problem module' do
      let(:module_type) { 'problem' }

      before do
        allow(acl_interface).to receive(:privilege?).and_return(true)
      end

      it 'calls Users::Acl::PublicInterface.privilege? with view_problems' do
        expect(acl_interface).to receive(:privilege?).with(
          privilege: :view_problems,
          entity: entity
        ).and_return(true)

        result = validator.privilege_present?
        expect(result).to be true
      end

      it 'returns true when privilege is granted' do
        allow(acl_interface).to receive(:privilege?).and_return(true)
        expect(validator.privilege_present?).to be true
      end

      it 'returns false when privilege is not granted' do
        allow(acl_interface).to receive(:privilege?).and_return(false)
        expect(validator.privilege_present?).to be false
      end

      context 'with nil entity' do
        let(:entity) { nil }

        it 'passes nil entity to privilege check' do
          expect(acl_interface).to receive(:privilege?).with(
            privilege: :view_problems,
            entity: nil
          ).and_return(true)

          validator.privilege_present?
        end
      end
    end

    %w[ticket_task problem_task change_task].each do |task_module_type|
      context "for #{task_module_type} module" do
        let(:module_type) { task_module_type }

        before do
          allow(task_privilege_validator).to receive(:view_privilege?).and_return(true)
        end

        it 'calls Task::Services::PrivilegeValidator.view_privilege?' do
          expect(task_privilege_validator).to receive(:view_privilege?).with(
            module_type: task_module_type.to_sym,
            entity: entity
          ).and_return(true)

          result = validator.privilege_present?
          expect(result).to be true
        end

        it 'returns true when privilege is granted' do
          allow(task_privilege_validator).to receive(:view_privilege?).and_return(true)
          expect(validator.privilege_present?).to be true
        end

        it 'returns false when privilege is not granted' do
          allow(task_privilege_validator).to receive(:view_privilege?).and_return(false)
          expect(validator.privilege_present?).to be false
        end

        context 'with nil entity' do
          let(:entity) { nil }

          it 'passes nil entity to task privilege validator' do
            expect(task_privilege_validator).to receive(:view_privilege?).with(
              module_type: task_module_type.to_sym,
              entity: nil
            ).and_return(true)

            validator.privilege_present?
          end
        end
      end
    end
  end

  describe 'error handling' do
    context 'when module_type is missing' do
      it 'raises ArgumentError' do
        expect do
          described_class.new(entity: entity)
        end.to raise_error(ArgumentError, /missing keyword.*module_type/)
      end
    end

    context 'when module_type is not in PRIVILEGE_MAP and not a task module' do
      let(:module_type) { 'unknown_module' }

      before do
        allow(acl_interface).to receive(:privilege?).and_return(false)
      end

      it 'calls ACL with nil privilege when module not in map' do
        expect(acl_interface).to receive(:privilege?).with(
          privilege: nil,
          entity: entity
        ).and_return(false)

        validator.privilege_present?
      end
    end

    context 'when Users::Acl::PublicInterface raises error' do
      before do
        allow(acl_interface).to receive(:privilege?).and_raise(StandardError, 'ACL error')
      end

      it 'propagates ACL errors' do
        expect do
          validator.privilege_present?
        end.to raise_error(StandardError, 'ACL error')
      end
    end

    context 'when Task::Services::PrivilegeValidator raises error' do
      let(:module_type) { 'ticket_task' }

      before do
        allow(task_privilege_validator).to receive(:view_privilege?).and_raise(StandardError, 'Task validator error')
      end

      it 'propagates task validator errors' do
        expect do
          validator.privilege_present?
        end.to raise_error(StandardError, 'Task validator error')
      end
    end
  end

  describe 'multiple calls behavior' do
    it 'calls privilege check for each call' do
      allow(acl_interface).to receive(:privilege?).and_return(true)
      validator.privilege_present?
      validator.privilege_present?

      expect(acl_interface).to have_received(:privilege?).twice
    end
  end

  describe '#task_module?' do
    %w[ticket_task problem_task change_task].each do |task_module_type|
      context "when module_type is #{task_module_type}" do
        let(:module_type) { task_module_type }

        it 'returns true' do
          expect(validator.send(:task_module?)).to be true
        end
      end
    end

    context 'when module_type is not a task module' do
      let(:module_type) { 'problem' }

      it 'returns false' do
        expect(validator.send(:task_module?)).to be false
      end
    end
  end
end
