# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Journeys::JourneyPermission, type: :unit do
  let(:test_class) do
    Class.new do
      include Journeys::JourneyPermission
    end
  end
  let(:test_instance) { test_class.new }

  describe '#journey_request_activity_view_permission?' do
    context 'when task is blank' do
      it 'returns false for nil task' do
        expect(test_instance.journey_request_activity_view_permission?(nil)).to be false
      end

      it 'returns false for empty string task' do
        expect(test_instance.journey_request_activity_view_permission?('')).to be false
      end
    end

    context 'when task is not a Journey task' do
      let(:non_journey_task) { double('Task', taskable_type: 'SomeOtherType') }

      it 'returns true' do
        expect(test_instance.journey_request_activity_view_permission?(non_journey_task)).to be true
      end

      it 'returns true when taskable_type is nil' do
        nil_taskable_task = double('Task', taskable_type: nil)
        expect(test_instance.journey_request_activity_view_permission?(nil_taskable_task)).to be true
      end
    end

    context 'when task is a Journey task' do
      let(:journey_task) { double('Task', taskable_type: 'Journey') }

      context 'when API returns true' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_task_permission)
            .with(journey_task, false, 'VIEW_JOURNEY_REQUESTS')
            .and_return(true)
        end

        it 'returns true' do
          expect(test_instance.journey_request_activity_view_permission?(journey_task)).to be true
          expect(::Journeys::ApiHelper).to have_received(:check_task_permission)
            .with(journey_task, false, 'VIEW_JOURNEY_REQUESTS')
        end
      end

      context 'when API returns false' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_task_permission)
            .with(journey_task, false, 'VIEW_JOURNEY_REQUESTS')
            .and_return(false)
        end

        it 'returns false' do
          expect(test_instance.journey_request_activity_view_permission?(journey_task)).to be false
          expect(::Journeys::ApiHelper).to have_received(:check_task_permission)
            .with(journey_task, false, 'VIEW_JOURNEY_REQUESTS')
        end
      end

      context 'when API raises an exception' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_task_permission)
            .with(journey_task, false, 'VIEW_JOURNEY_REQUESTS')
            .and_raise(StandardError.new('API Error'))
        end

        it 'raises the exception' do
          expect { test_instance.journey_request_activity_view_permission?(journey_task) }
            .to raise_error(StandardError, 'API Error')
        end
      end
    end
  end

  describe '#journey_request_activity_edit_permission?' do
    context 'when task is blank' do
      it 'returns false for nil task' do
        expect(test_instance.journey_request_activity_edit_permission?(nil)).to be false
      end

      it 'returns false for empty string task' do
        expect(test_instance.journey_request_activity_edit_permission?('')).to be false
      end
    end

    context 'when task is not a Journey task' do
      let(:non_journey_task) { double('Task', taskable_type: 'SomeOtherType') }

      it 'returns true' do
        expect(test_instance.journey_request_activity_edit_permission?(non_journey_task)).to be true
      end

      it 'returns true when taskable_type is nil' do
        nil_taskable_task = double('Task', taskable_type: nil)
        expect(test_instance.journey_request_activity_edit_permission?(nil_taskable_task)).to be true
      end
    end

    context 'when task is a Journey task' do
      let(:journey_task) { double('Task', taskable_type: 'Journey') }

      context 'when API returns true' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_task_permission)
            .with(journey_task, true, 'EDIT_JOURNEY_REQUESTS')
            .and_return(true)
        end

        it 'returns true' do
          expect(test_instance.journey_request_activity_edit_permission?(journey_task)).to be true
          expect(::Journeys::ApiHelper).to have_received(:check_task_permission)
            .with(journey_task, true, 'EDIT_JOURNEY_REQUESTS')
        end
      end

      context 'when API returns false' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_task_permission)
            .with(journey_task, true, 'EDIT_JOURNEY_REQUESTS')
            .and_return(false)
        end

        it 'returns false' do
          expect(test_instance.journey_request_activity_edit_permission?(journey_task)).to be false
          expect(::Journeys::ApiHelper).to have_received(:check_task_permission)
            .with(journey_task, true, 'EDIT_JOURNEY_REQUESTS')
        end
      end

      context 'when API raises an exception' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_task_permission)
            .with(journey_task, true, 'EDIT_JOURNEY_REQUESTS')
            .and_raise(StandardError.new('API Error'))
        end

        it 'raises the exception' do
          expect { test_instance.journey_request_activity_edit_permission?(journey_task) }
            .to raise_error(StandardError, 'API Error')
        end
      end
    end
  end

  describe '#journey_request_view_permission?' do
    context 'when journey_request_id is blank' do
      it 'returns false for nil' do
        expect(test_instance.journey_request_view_permission?(nil)).to be false
      end

      it 'returns false for empty string' do
        expect(test_instance.journey_request_view_permission?('')).to be false
      end
    end

    context 'when journey_request_id is present' do
      let(:journey_request_id) { 123 }

      context 'when API returns true' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_journey_request_permission)
            .with(journey_request_id, check_view_access: true, check_edit_access: false)
            .and_return(true)
        end

        it 'returns true' do
          expect(test_instance.journey_request_view_permission?(journey_request_id)).to be true
          expect(::Journeys::ApiHelper).to have_received(:check_journey_request_permission)
            .with(journey_request_id, check_view_access: true, check_edit_access: false)
        end
      end

      context 'when API returns false' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_journey_request_permission)
            .with(journey_request_id, check_view_access: true, check_edit_access: false)
            .and_return(false)
        end

        it 'returns false' do
          expect(test_instance.journey_request_view_permission?(journey_request_id)).to be false
          expect(::Journeys::ApiHelper).to have_received(:check_journey_request_permission)
            .with(journey_request_id, check_view_access: true, check_edit_access: false)
        end
      end

      context 'when API raises an exception' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_journey_request_permission)
            .with(journey_request_id, check_view_access: true, check_edit_access: false)
            .and_raise(StandardError.new('API Error'))
        end

        it 'raises the exception' do
          expect { test_instance.journey_request_view_permission?(journey_request_id) }
            .to raise_error(StandardError, 'API Error')
        end
      end
    end
  end

  describe '#journey_request_edit_permission?' do
    context 'when journey_request_id is blank' do
      it 'returns false for nil' do
        expect(test_instance.journey_request_edit_permission?(nil)).to be false
      end

      it 'returns false for empty string' do
        expect(test_instance.journey_request_edit_permission?('')).to be false
      end
    end

    context 'when journey_request_id is present' do
      let(:journey_request_id) { 123 }

      context 'when API returns true' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_journey_request_permission)
            .with(journey_request_id, check_view_access: false, check_edit_access: true)
            .and_return(true)
        end

        it 'returns true' do
          expect(test_instance.journey_request_edit_permission?(journey_request_id)).to be true
          expect(::Journeys::ApiHelper).to have_received(:check_journey_request_permission)
            .with(journey_request_id, check_view_access: false, check_edit_access: true)
        end
      end

      context 'when API returns false' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_journey_request_permission)
            .with(journey_request_id, check_view_access: false, check_edit_access: true)
            .and_return(false)
        end

        it 'returns false' do
          expect(test_instance.journey_request_edit_permission?(journey_request_id)).to be false
          expect(::Journeys::ApiHelper).to have_received(:check_journey_request_permission)
            .with(journey_request_id, check_view_access: false, check_edit_access: true)
        end
      end

      context 'when API raises an exception' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_journey_request_permission)
            .with(journey_request_id, check_view_access: false, check_edit_access: true)
            .and_raise(StandardError.new('API Error'))
        end

        it 'raises the exception' do
          expect { test_instance.journey_request_edit_permission?(journey_request_id) }
            .to raise_error(StandardError, 'API Error')
        end
      end
    end
  end

  describe '#journey_request_activity_permission?' do
    context 'when task is blank' do
      it 'returns false for nil task' do
        expect(test_instance.journey_request_activity_permission?(nil)).to be false
      end

      it 'returns false for empty string task' do
        expect(test_instance.journey_request_activity_permission?('')).to be false
      end
    end

    context 'when task is not a Journey task' do
      let(:non_journey_task) { double('Task', taskable_type: 'SomeOtherType') }

      it 'returns true for view permission (check_edit=false)' do
        expect(test_instance.journey_request_activity_permission?(non_journey_task, false)).to be true
      end

      it 'returns true for edit permission (check_edit=true)' do
        expect(test_instance.journey_request_activity_permission?(non_journey_task, true)).to be true
      end
    end

    context 'when task is a Journey task' do
      let(:journey_task) { double('Task', taskable_type: 'Journey') }

      context 'for view permission (check_edit=false)' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_task_permission)
            .with(journey_task, false, 'VIEW_JOURNEY_REQUESTS')
            .and_return(true)
        end

        it 'calls API with correct parameters and returns result' do
          result = test_instance.journey_request_activity_permission?(journey_task, false)
          expect(result).to be true
          expect(::Journeys::ApiHelper).to have_received(:check_task_permission)
            .with(journey_task, false, 'VIEW_JOURNEY_REQUESTS')
        end
      end

      context 'for edit permission (check_edit=true)' do
        before do
          allow(::Journeys::ApiHelper).to receive(:check_task_permission)
            .with(journey_task, true, 'EDIT_JOURNEY_REQUESTS')
            .and_return(false)
        end

        it 'calls API with correct parameters and returns result' do
          result = test_instance.journey_request_activity_permission?(journey_task, true)
          expect(result).to be false
          expect(::Journeys::ApiHelper).to have_received(:check_task_permission)
            .with(journey_task, true, 'EDIT_JOURNEY_REQUESTS')
        end
      end
    end
  end

  describe '#check_journey_task_update_permission' do
    let(:task) { double('Task', owner: task_owner, completed?: task_completed) }
    let(:current_user) { double('User', privilege?: has_privilege) }
    let(:error_handler) { double('ErrorHandler') }
    let(:task_owner) { double('User') }
    let(:task_completed) { false }
    let(:has_privilege) { true }

    context 'when user is the task owner' do
      let(:task_owner) { current_user }

      it 'returns true immediately without checking other permissions' do
        expect(test_instance).not_to receive(:check_completed_task_update_permission)
        expect(test_instance).not_to receive(:check_active_task_update_permission)
        result = test_instance.check_journey_task_update_permission(task, current_user, error_handler)
        expect(result).to be true
      end
    end

    context 'when user is not the task owner' do
      context 'and task is completed (lines 41-42)' do
        let(:task_completed) { true }

        it 'delegates to check_completed_task_update_permission' do
          expect(test_instance).to receive(:check_completed_task_update_permission)
            .with(task, current_user, error_handler)
            .and_return(true)
          result = test_instance.check_journey_task_update_permission(task, current_user, error_handler)
          expect(result).to be true
        end
      end

      context 'and task is not completed' do
        let(:task_completed) { false }

        it 'delegates to check_active_task_update_permission' do
          expect(test_instance).to receive(:check_active_task_update_permission)
            .with(task, current_user, error_handler)
            .and_return(false)
          result = test_instance.check_journey_task_update_permission(task, current_user, error_handler)
          expect(result).to be false
        end
      end
    end

    context 'when error_handler is nil' do
      let(:error_handler) { nil }
      let(:task_owner) { current_user }

      it 'still returns true for owner' do
        result = test_instance.check_journey_task_update_permission(task, current_user, nil)
        expect(result).to be true
      end
    end
  end

  describe '#check_journey_task_view_permission' do
    let(:task) { double('Task', owner: task_owner) }
    let(:current_user) { double('User', privilege?: has_privilege) }
    let(:error_handler) { double('ErrorHandler') }
    let(:task_owner) { double('User') }
    let(:has_privilege) { true }

    context 'when user is the task owner' do
      let(:task_owner) { current_user }

      it 'returns true immediately without checking other permissions' do
        expect(test_instance).not_to receive(:journey_request_activity_view_permission?)
        expect(current_user).not_to receive(:privilege?)
        result = test_instance.check_journey_task_view_permission(task, current_user, error_handler)
        expect(result).to be true
      end
    end

    context 'when user is not the task owner' do
      context 'and user has view_journey_requests privilege' do
        let(:has_privilege) { true }

        context 'and journey_request_activity_view_permission returns true' do
          before do
            allow(test_instance).to receive(:journey_request_activity_view_permission?)
              .with(task)
              .and_return(true)
          end

          it 'returns true' do
            result = test_instance.check_journey_task_view_permission(task, current_user, error_handler)
            expect(result).to be true
          end
        end

        context 'and journey_request_activity_view_permission returns false' do
          before do
            allow(test_instance).to receive(:journey_request_activity_view_permission?)
              .with(task)
              .and_return(false)
            allow(test_instance).to receive(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
              .and_return(:error_result)
          end

          it 'returns error result' do
            result = test_instance.check_journey_task_view_permission(task, current_user, error_handler)
            expect(result).to eq(:error_result)
          end
        end
      end

      context 'and user does not have view_journey_requests privilege (line 50)' do
        let(:has_privilege) { false }

        before do
          allow(test_instance).to receive(:handle_permission_error)
            .with(:access_denied, 403, error_handler)
            .and_return(:privilege_error_result)
        end

        it 'returns error result without checking journey permissions' do
          expect(test_instance).not_to receive(:journey_request_activity_view_permission?)
          result = test_instance.check_journey_task_view_permission(task, current_user, error_handler)
          expect(result).to eq(:privilege_error_result)
        end
      end
    end

    context 'when current_user is nil' do
      let(:current_user) { nil }

      before do
        allow(test_instance).to receive(:handle_permission_error)
          .with(:access_denied, 403, error_handler)
          .and_return(:nil_user_error)
      end

      it 'returns error result' do
        result = test_instance.check_journey_task_view_permission(task, nil, error_handler)
        expect(result).to eq(:nil_user_error)
      end
    end
  end

  # Additional tests for edge cases and full coverage
  describe 'edge cases and full coverage' do
    context 'when task has blank attributes' do
      let(:blank_task) { double('Task', taskable_type: '') }

      it 'treats empty string taskable_type as non-Journey task for view permission' do
        expect(test_instance.journey_request_activity_view_permission?(blank_task)).to be true
      end

      it 'treats empty string taskable_type as non-Journey task for edit permission' do
        expect(test_instance.journey_request_activity_edit_permission?(blank_task)).to be true
      end
    end

    # Test coverage for missing lines
    context 'journey_request_activity_permission? coverage' do
      it 'returns false when task is blank (line 7)' do
        expect(test_instance.journey_request_activity_permission?(nil)).to be false
        expect(test_instance.journey_request_activity_permission?('')).to be false
      end

      it 'returns true when task is not Journey type (line 8)' do
        non_journey_task = double('Task', taskable_type: 'SomeOtherType')
        expect(test_instance.journey_request_activity_permission?(non_journey_task)).to be true

        nil_taskable_task = double('Task', taskable_type: nil)
        expect(test_instance.journey_request_activity_permission?(nil_taskable_task)).to be true
      end
    end

    context 'when journey_request_id is various blank values' do
      [nil, '', '   ', "\t", "\n"].each do |blank_value|
        it "returns false for journey_request_view_permission? with #{blank_value.inspect}" do
          expect(test_instance.journey_request_view_permission?(blank_value)).to be false
        end

        it "returns false for journey_request_edit_permission? with #{blank_value.inspect}" do
          expect(test_instance.journey_request_edit_permission?(blank_value)).to be false
        end
      end
    end

    context 'when journey_request_id is various falsy values' do
      [0, false].each do |falsy_value|
        it "returns false for journey_request_view_permission? with #{falsy_value.inspect}" do
          expect(test_instance.journey_request_view_permission?(falsy_value)).to be false
        end

        it "returns false for journey_request_edit_permission? with #{falsy_value.inspect}" do
          expect(test_instance.journey_request_edit_permission?(falsy_value)).to be false
        end
      end
    end

    context 'when journey_request_id is truthy but not expected' do
      [123, 'valid_id', 1.5].each do |truthy_value|
        before do
          allow(::Journeys::ApiHelper).to receive(:check_journey_request_permission).and_return(true)
        end

        it "handles journey_request_view_permission? with #{truthy_value.inspect}" do
          expect(test_instance.journey_request_view_permission?(truthy_value)).to be true
          expect(::Journeys::ApiHelper).to have_received(:check_journey_request_permission)
            .with(truthy_value, check_view_access: true, check_edit_access: false)
        end

        it "handles journey_request_edit_permission? with #{truthy_value.inspect} (line 35)" do
          expect(test_instance.journey_request_edit_permission?(truthy_value)).to be true
          expect(::Journeys::ApiHelper).to have_received(:check_journey_request_permission)
            .with(truthy_value, check_view_access: false, check_edit_access: true)
        end
      end
    end

    context 'module inclusion verification' do
      it 'can be included in classes' do
        test_class = Class.new { include Journeys::JourneyPermission }
        instance = test_class.new

        expect(instance).to respond_to(:journey_request_activity_view_permission?)
        expect(instance).to respond_to(:journey_request_activity_edit_permission?)
        expect(instance).to respond_to(:journey_request_view_permission?)
        expect(instance).to respond_to(:journey_request_edit_permission?)
        expect(instance).to respond_to(:journey_request_activity_permission?)
        expect(instance).to respond_to(:check_journey_task_update_permission)
        expect(instance).to respond_to(:check_journey_task_view_permission)
      end
    end
  end

  # Private method tests (using send to access private methods)
  describe 'private methods' do
    describe '#check_active_task_update_permission' do
      let(:task) { double('Task', owner: task_owner, taskable_type: 'Journey') }
      let(:current_user) { double('User', privilege?: has_privilege) }
      let(:error_handler) { double('ErrorHandler') }
      let(:task_owner) { double('User') }
      let(:has_privilege) { true }

      context 'when user is the task owner' do
        let(:task_owner) { current_user }

        it 'returns true immediately' do
          expect(current_user).not_to receive(:privilege?)
          expect(test_instance).not_to receive(:journey_request_activity_view_permission?)
          result = test_instance.send(:check_active_task_update_permission, task, current_user, error_handler)
          expect(result).to be true
        end
      end

      context 'when user is not the task owner' do
        context 'and user has edit_journey_requests privilege' do
          let(:has_privilege) { true }

          context 'and journey_request_activity_view_permission returns true' do
            before do
              allow(::Journeys::ApiHelper).to receive(:check_task_permission)
                .with(task, false, 'VIEW_JOURNEY_REQUESTS')
                .and_return(true)
            end

            it 'returns true' do
              result = test_instance.send(:check_active_task_update_permission, task, current_user, error_handler)
              expect(result).to be true
            end
          end

          context 'and journey_request_activity_view_permission returns false' do
            before do
              allow(::Journeys::ApiHelper).to receive(:check_task_permission)
                .with(task, false, 'VIEW_JOURNEY_REQUESTS')
                .and_return(false)
              allow(test_instance).to receive(:handle_permission_error)
                .with(:access_denied, 403, error_handler)
                .and_return(:view_error_result)
            end

            it 'returns error result' do
              result = test_instance.send(:check_active_task_update_permission, task, current_user, error_handler)
              expect(result).to eq(:view_error_result)
            end
          end
        end

        context 'and user does not have edit_journey_requests privilege' do
          let(:has_privilege) { false }

          before do
            allow(test_instance).to receive(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
              .and_return(:privilege_error_result)
          end

          it 'returns error result without checking view permissions' do
            expect(test_instance).not_to receive(:journey_request_activity_view_permission?)
            result = test_instance.send(:check_active_task_update_permission, task, current_user, error_handler)
            expect(result).to eq(:privilege_error_result)
          end
        end
      end
    end

    describe '#check_completed_task_update_permission' do
      let(:task) { double('Task', task_type: task_type) }
      let(:current_user) { double('User', privilege?: has_privilege) }
      let(:error_handler) { double('ErrorHandler') }
      let(:task_type) { 'some_type' }
      let(:has_privilege) { true }

      context 'when task is PLAIN_TASK type' do
        let(:task_type) { 'TaskForm::PLAIN_TASK' }

        before do
          stub_const('TaskForm::PLAIN_TASK', 'TaskForm::PLAIN_TASK')
          allow(test_instance).to receive(:handle_permission_error)
            .with(:access_denied, 403, error_handler)
            .and_return(:plain_task_error)
        end

        it 'returns error result' do
          result = test_instance.send(:check_completed_task_update_permission, task, current_user, error_handler)
          expect(result).to eq(:plain_task_error)
        end
      end

      context 'when user does not have edit_journey_requests privilege (line 67)' do
          let(:has_privilege) { false }

          before do
            stub_const('TaskForm::PLAIN_TASK', 'TaskForm::PLAIN_TASK')
            allow(task).to receive(:task_type).and_return('other_type')
            allow(test_instance).to receive(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
              .and_return(:privilege_error_result)
          end

          it 'returns error result' do
            result = test_instance.send(:check_completed_task_update_permission, task, current_user, error_handler)
            expect(result).to eq(:privilege_error_result)
          end
        end

      context 'when user has nil privilege (line 67)' do
          let(:current_user) { nil }

          before do
            stub_const('TaskForm::PLAIN_TASK', 'TaskForm::PLAIN_TASK')
            allow(task).to receive(:task_type).and_return('other_type')
            allow(test_instance).to receive(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
              .and_return(:nil_user_error)
          end

          it 'returns error result for nil user' do
            result = test_instance.send(:check_completed_task_update_permission, task, current_user, error_handler)
            expect(result).to eq(:nil_user_error)
          end
        end

      context 'when current_user privilege method returns false (line 67 second condition)' do
          let(:current_user) { double('User') }

          before do
            stub_const('TaskForm::PLAIN_TASK', 'TaskForm::PLAIN_TASK')
            allow(task).to receive(:task_type).and_return('other_type') # Not PLAIN_TASK
            allow(current_user).to receive(:privilege?).with(:edit_journey_requests).and_return(false)
            allow(test_instance).to receive(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
              .and_return(:no_privilege_error)
          end

          it 'returns error result when privilege check fails' do
            result = test_instance.send(:check_completed_task_update_permission, task, current_user, error_handler)
            expect(result).to eq(:no_privilege_error)
          end
        end

      context 'when user has privilege and task is not PLAIN_TASK' do
        let(:has_privilege) { true }
        let(:task_type) { 'other_type' }

        context 'and journey_request_activity_edit_permission returns true' do
          before do
            stub_const('TaskForm::PLAIN_TASK', 'TaskForm::PLAIN_TASK')
            allow(test_instance).to receive(:journey_request_activity_edit_permission?)
              .with(task)
              .and_return(true)
          end

          it 'returns true' do
            result = test_instance.send(:check_completed_task_update_permission, task, current_user, error_handler)
            expect(result).to be true
          end
        end

        context 'and journey_request_activity_edit_permission returns false' do
          before do
            stub_const('TaskForm::PLAIN_TASK', 'TaskForm::PLAIN_TASK')
            allow(test_instance).to receive(:journey_request_activity_edit_permission?)
              .with(task)
              .and_return(false)
            allow(test_instance).to receive(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
              .and_return(:edit_permission_error)
          end

          it 'returns error result' do
            result = test_instance.send(:check_completed_task_update_permission, task, current_user, error_handler)
            expect(result).to eq(:edit_permission_error)
          end
        end
      end
    end

    describe '#handle_permission_error' do
      let(:error_handler) { double('ErrorHandler') }
      let(:error_type) { :access_denied }
      let(:status_code) { 403 }

      context 'when error_handler is present' do
        before do
          allow(error_handler).to receive(:call)
        end

        it 'calls the error_handler with error_type and status_code' do
          test_instance.send(:handle_permission_error, error_type, status_code, error_handler)
          expect(error_handler).to have_received(:call).with(error_type, status_code)
        end
      end

      context 'when error_handler is nil' do
        it 'returns false (lines 76-77)' do
          result = test_instance.send(:handle_permission_error, error_type, status_code, nil)
          expect(result).to be false
        end
      end
    end

    # Additional coverage for missing lines in private methods
    describe 'private method edge cases' do
      let(:task) { double('Task', owner: task_owner, taskable_type: 'Journey') }
      let(:current_user) { double('User', privilege?: has_privilege) }
      let(:error_handler) { double('ErrorHandler') }
      let(:task_owner) { double('User') }
      let(:has_privilege) { true }

      describe '#check_active_task_update_permission' do
        context 'when user is the task owner (line 59)' do
          let(:task_owner) { current_user }

          it 'returns true immediately without checking other permissions' do
            expect(current_user).not_to receive(:privilege?)
            expect(test_instance).not_to receive(:journey_request_activity_edit_permission?)
            result = test_instance.send(:check_active_task_update_permission, task, current_user, error_handler)
            expect(result).to be true
          end
        end

        context 'when journey_request_activity_view_permission returns false (line 61)' do
          before do
            allow(test_instance).to receive(:journey_request_activity_view_permission?)
              .with(task).and_return(false)
            allow(test_instance).to receive(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
              .and_return(:view_permission_error)
          end

          it 'calls handle_permission_error' do
            result = test_instance.send(:check_active_task_update_permission, task, current_user, error_handler)
            expect(result).to eq(:view_permission_error)
            expect(test_instance).to have_received(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
          end
        end
      end

      describe '#check_completed_task_update_permission' do
        context 'when task is PLAIN_TASK (line 67 first condition)' do
          before do
            stub_const('TaskForm::PLAIN_TASK', 'TaskForm::PLAIN_TASK')
            allow(task).to receive(:task_type).and_return(TaskForm::PLAIN_TASK)
            allow(current_user).to receive(:privilege?).with(:edit_journey_requests).and_return(true) # User has privilege but task is PLAIN_TASK
            allow(test_instance).to receive(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
              .and_return(:plain_task_error)
          end

          it 'calls handle_permission_error immediately due to PLAIN_TASK' do
            result = test_instance.send(:check_completed_task_update_permission, task, current_user, error_handler)
            expect(result).to eq(:plain_task_error)
            expect(test_instance).to have_received(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
          end
        end

        context 'when journey_request_activity_edit_permission returns false (line 68)' do
          before do
            stub_const('TaskForm::PLAIN_TASK', 'TaskForm::PLAIN_TASK')
            allow(task).to receive(:task_type).and_return('other_type')
            allow(test_instance).to receive(:journey_request_activity_edit_permission?)
              .with(task).and_return(false)
            allow(test_instance).to receive(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
              .and_return(:edit_permission_error)
          end

          it 'calls handle_permission_error' do
            result = test_instance.send(:check_completed_task_update_permission, task, current_user, error_handler)
            expect(result).to eq(:edit_permission_error)
            expect(test_instance).to have_received(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
          end
        end

        context 'when user has privilege but journey_request_activity_edit_permission returns false (line 68)' do
          before do
            stub_const('TaskForm::PLAIN_TASK', 'TaskForm::PLAIN_TASK')
            allow(task).to receive(:task_type).and_return('other_type')
            allow(current_user).to receive(:privilege?).with(:edit_journey_requests).and_return(true)
            allow(test_instance).to receive(:journey_request_activity_edit_permission?)
              .with(task).and_return(false)
            allow(test_instance).to receive(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
              .and_return(:journey_permission_error)
          end

          it 'calls handle_permission_error for journey permission failure' do
            result = test_instance.send(:check_completed_task_update_permission, task, current_user, error_handler)
            expect(result).to eq(:journey_permission_error)
            expect(test_instance).to have_received(:handle_permission_error)
              .with(:access_denied, 403, error_handler)
          end
        end

        context 'when all checks pass (line 70)' do
          before do
            stub_const('TaskForm::PLAIN_TASK', 'TaskForm::PLAIN_TASK')
            allow(task).to receive(:task_type).and_return('other_type')
            allow(current_user).to receive(:privilege?).with(:edit_journey_requests).and_return(true)
            allow(test_instance).to receive(:journey_request_activity_edit_permission?)
              .with(task).and_return(true)
          end

          it 'returns true' do
            result = test_instance.send(:check_completed_task_update_permission, task, current_user, error_handler)
            expect(result).to be true
          end
        end
      end
    end
  end
end
