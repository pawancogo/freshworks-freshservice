# frozen_string_literal: true
require 'rails_helper'
require_relative('../spec_helper')

RSpec.describe InstanceManagement::DependencyCalculatorWorker, type: :worker, instance_management: true do
  describe 'Dependency Calculator' do
    it 'should calculate dependencies' do
      Account.current.global_workspace_from_cache.make_current
      allow_any_instance_of(Csat::SurveySandboxService).to receive(:list).and_return({ 'surveys' => [] })
      described_class.new.calculate_dependencies(InstanceManagement::Constants::GLOBAL_CONFIGURATIONS)
    end

    it 'calculate dependencies failed' do
      Account.current.global_workspace_from_cache.make_current
      allow_any_instance_of(described_class).to receive(:calculate_dependencies).and_raise('Exception')
      described_class.new.populate_dependencies
      Account.current.current_instance.reload
      assert_equal(Account.current.current_instance.additional_data['im_clone_dependency'], 'failed')
    end
  end

  describe '#calculate_dependencies rescue block' do
    let(:worker) { described_class.new }
    let(:handler_modules) do
      {
        'DepartmentConfiguration' => { has_dependency: true, remote: false },
        'UserConfiguration' => { has_dependency: false, remote: false },
        'AgentConfiguration' => { has_dependency: false, remote: false }
      }
    end

    before do
      allow(worker).to receive(:transform_feature_config).and_return(handler_modules)
    end

    context 'when module handler raises an exception' do
      it 'logs the error with backtrace when module handler fails' do
        module_handler = double('ModuleHandler')
        allow(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('DepartmentConfiguration').and_return(module_handler)
        allow(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('UserConfiguration').and_return(double('UserHandler', safe_send: true))
        allow(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('AgentConfiguration').and_return(double('AgentHandler', safe_send: true))
        test_error = StandardError.new('Database connection failed')
        test_error.set_backtrace(%w[line1 line2 line3])
        allow(module_handler).to receive(:safe_send).with(:populate_dependencies).and_raise(test_error)
        # Expect the error logging with backtrace
        expect(Rails.logger).to receive(:info).with(/Population of dependencies failed for module_type: "DepartmentConfiguration" with exception: Database connection failed \nBacktrace: line1\nline2\nline3/)
        worker.calculate_dependencies(handler_modules)
      end
      it 'continues processing other modules when one module fails' do
        department_handler = double('DepartmentHandler')
        user_handler = double('UserHandler')
        allow(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('DepartmentConfiguration').and_return(department_handler)
        allow(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('UserConfiguration').and_return(user_handler)
        allow(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('AgentConfiguration').and_return(double('AgentHandler', safe_send: true))
        # First module fails
        allow(department_handler).to receive(:safe_send).with(:populate_dependencies).and_raise(StandardError.new('Department error'))
        # Second module succeeds
        allow(user_handler).to receive(:safe_send).with(:populate_dependencies).and_return(true)
        # Expect error logging for the failed module
        expect(Rails.logger).to receive(:info).with(/Population of dependencies failed for module_type: "DepartmentConfiguration" with exception: Department error/)
        # Should not raise an exception and should continue processing
        expect { worker.calculate_dependencies(handler_modules) }.not_to raise_error
      end
      it 'handles multiple module failures and logs each error' do
        department_handler = double('DepartmentHandler')
        user_handler = double('UserHandler')
        allow(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('DepartmentConfiguration').and_return(department_handler)
        allow(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('UserConfiguration').and_return(user_handler)
        allow(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('AgentConfiguration').and_return(double('AgentHandler', safe_send: true))
        # Both modules fail
        allow(department_handler).to receive(:safe_send).with(:populate_dependencies).and_raise(StandardError.new('Department error'))
        allow(user_handler).to receive(:safe_send).with(:populate_dependencies).and_raise(StandardError.new('User error'))
        # Expect error logging for both failed modules
        expect(Rails.logger).to receive(:info).with(/Population of dependencies failed for module_type: "DepartmentConfiguration" with exception: Department error/)
        expect(Rails.logger).to receive(:info).with(/Population of dependencies failed for module_type: "UserConfiguration" with exception: User error/)
        # Should not raise an exception
        expect { worker.calculate_dependencies(handler_modules) }.not_to raise_error
      end
    end
  end

  describe '#calculate_dependencies guard clause' do
    let(:worker) { described_class.new }
    let(:handler_modules) do
      {
        'RemoteModule' => { has_dependency: true, remote: true },
        'LocalModule' => { has_dependency: true, remote: false }
      }
    end

    before do
      allow(worker).to receive(:transform_feature_config).and_return(handler_modules)
    end

    it 'skips modules with remote: true' do
      local_handler = double('LocalHandler')
      allow(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('LocalModule').and_return(local_handler)
      allow(local_handler).to receive(:safe_send).with(:populate_dependencies).and_return(true)
      # Should NOT call get_handler for RemoteModule
      expect(InstanceManagement::Core::ModuleFactory).not_to receive(:get_handler).with('RemoteModule')
      worker.calculate_dependencies(handler_modules)
    end
  end

  describe '#calculate_dependencies guards and execution' do
    let(:worker) { described_class.new }
    let(:handler_modules) do
      {
        'DepartmentConfiguration' => { has_dependency: true, remote: false },
        'UserConfiguration' => { has_dependency: false, remote: false }, # in excluded_configurations
        'AgentConfiguration' => { has_dependency: false, remote: false }, # in excluded_configurations
        'OtherConfiguration' => { has_dependency: false, remote: false }, # should be skipped
        'RemoteConfiguration' => { has_dependency: true, remote: true } # should be skipped due to remote
      }
    end

    before do
      allow(worker).to receive(:transform_feature_config).and_return(handler_modules)
    end

    it 'calls populate_dependencies for correct modules and skips others' do
      department_handler = double('DepartmentHandler')
      user_handler = double('UserHandler')
      agent_handler = double('AgentHandler')

      expect(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('DepartmentConfiguration').and_return(department_handler)
      expect(department_handler).to receive(:safe_send).with(:populate_dependencies)

      expect(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('UserConfiguration').and_return(user_handler)
      expect(user_handler).to receive(:safe_send).with(:populate_dependencies)

      expect(InstanceManagement::Core::ModuleFactory).to receive(:get_handler).with('AgentConfiguration').and_return(agent_handler)
      expect(agent_handler).to receive(:safe_send).with(:populate_dependencies)

      # Should NOT call get_handler for OtherConfiguration or RemoteConfiguration
      expect(InstanceManagement::Core::ModuleFactory).not_to receive(:get_handler).with('OtherConfiguration')
      expect(InstanceManagement::Core::ModuleFactory).not_to receive(:get_handler).with('RemoteConfiguration')

      worker.calculate_dependencies(handler_modules)
    end
  end
end
