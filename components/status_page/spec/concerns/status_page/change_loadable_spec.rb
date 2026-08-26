# frozen_string_literal: true

require_relative '../../spec_helper'

require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')

class TestChangeLoadableController < ApplicationController
  include StatusPage::ChangeLoadable

  attr_accessor :current_account, :current_user, :params
end

RSpec.describe StatusPage::ChangeLoadable, type: :controller do
  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include Itil::ChangeHelper
  include Change::ChangeWindowsTestHelper
  include ApiV2Helper

  before do
    setup
  end

  let(:valid_change) { create_change }
  let(:controller_instance) { TestChangeLoadableController.new }

  before do
    controller_instance.current_account = @account
    controller_instance.current_user = @user
    User.current = @user
    # Mock the privilege checking to avoid complex permission setup
    allow(@account.itil_changes).to receive(:permissible).and_return(@account.itil_changes)
  end

  describe 'concern inclusion' do
    it 'should be includable in controllers' do
      expect(TestChangeLoadableController.included_modules).to include(StatusPage::ChangeLoadable)
    end

    it 'should extend ActiveSupport::Concern' do
      expect(StatusPage::ChangeLoadable).to respond_to(:included)
    end

    it 'should add private methods to including class' do
      expect(controller_instance.private_methods).to include(:load_change)
      expect(controller_instance.private_methods).to include(:change_current_workspace)
    end
  end

  describe '#load_change' do
    context 'with valid change_id' do
      it 'should load change and set @change instance variable' do
        controller_instance.params = { change_id: valid_change.display_id }

        controller_instance.send(:load_change)

        expect(controller_instance.instance_variable_get(:@change)).to eq(valid_change)
      end

      it 'should load change using current_account.itil_changes scope' do
        controller_instance.params = { change_id: valid_change.display_id }

        expect(controller_instance.current_account.itil_changes).to receive(:find_by)
          .with(display_id: valid_change.display_id)
          .and_return(valid_change)

        controller_instance.send(:load_change)

        expect(controller_instance.instance_variable_get(:@change)).to eq(valid_change)
      end
    end

    context 'with invalid change_id' do
      it 'should not set @change and call log_and_render_404 for non-existent change' do
        controller_instance.params = { change_id: 'non-existent-change-id' }

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_change)

        expect(controller_instance.instance_variable_get(:@change)).to be_nil
      end

      it 'should not set @change and call log_and_render_404 for nil change_id' do
        controller_instance.params = { change_id: nil }

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_change)

        expect(controller_instance.instance_variable_get(:@change)).to be_nil
      end

      it 'should not set @change and call log_and_render_404 for empty string change_id' do
        controller_instance.params = { change_id: '' }

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_change)

        expect(controller_instance.instance_variable_get(:@change)).to be_nil
      end
    end

    context 'edge cases' do
      it 'should handle missing params gracefully' do
        controller_instance.params = {}

        expect(controller_instance).to receive('log_and_render_404')

        expect { controller_instance.send(:load_change) }.not_to raise_error
        expect(controller_instance.instance_variable_get(:@change)).to be_nil
      end

      it 'should handle integer change_id' do
        controller_instance.params = { change_id: valid_change.display_id.to_i }

        controller_instance.send(:load_change)

        expect(controller_instance.instance_variable_get(:@change)).to eq(valid_change)
      end
    end
  end

  describe '#change_current_workspace' do
    context 'with change having workspace' do
      it 'should call make_current on change workspace' do
        mock_workspace = double('workspace')
        valid_change.instance_variable_set(:@workspace, mock_workspace)
        allow(valid_change).to receive(:workspace).and_return(mock_workspace)

        controller_instance.instance_variable_set(:@change, valid_change)

        expect(mock_workspace).to receive(:make_current)

        controller_instance.send(:change_current_workspace)
      end

      it 'should access workspace through @change instance variable' do
        mock_workspace = double('workspace')
        allow(mock_workspace).to receive(:make_current)

        mock_change = double('change')
        allow(mock_change).to receive(:workspace).and_return(mock_workspace)

        controller_instance.instance_variable_set(:@change, mock_change)

        expect(mock_change).to receive(:workspace).and_return(mock_workspace)

        controller_instance.send(:change_current_workspace)
      end
    end

    context 'error scenarios' do
      it 'should raise error when change has no workspace' do
        mock_change = double('change')
        allow(mock_change).to receive(:workspace).and_return(nil)

        controller_instance.instance_variable_set(:@change, mock_change)

        expect { controller_instance.send(:change_current_workspace) }.to raise_error(NoMethodError)
      end

      it 'should raise error when @change is not set' do
        controller_instance.instance_variable_set(:@change, nil)

        expect { controller_instance.send(:change_current_workspace) }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#load_maintenance_window_from_change' do
    context 'with change having change_window' do
      it 'should load maintenance_window and set @maintenance_window instance variable' do
        change = create_change
        change_window = create_change_window
        change.update(change_window: change_window)

        controller_instance.instance_variable_set(:@change, change)

        controller_instance.send(:load_maintenance_window_from_change)

        expect(controller_instance.instance_variable_get(:@maintenance_window)).to eq(change_window)
      end

      it 'should access change_window through @change instance variable' do
        change = create_change
        change_window = create_change_window
        change.update(change_window: change_window)

        controller_instance.instance_variable_set(:@change, change)

        expect(change).to receive(:change_window).and_return(change_window)

        controller_instance.send(:load_maintenance_window_from_change)

        expect(controller_instance.instance_variable_get(:@maintenance_window)).to eq(change_window)
      end
    end

    context 'with change not having change_window' do
      it 'should not set @maintenance_window and call log_and_render_404 when change_window is nil' do
        change = create_change
        change.update(change_window: nil)

        controller_instance.instance_variable_set(:@change, change)

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_maintenance_window_from_change)

        expect(controller_instance.instance_variable_get(:@maintenance_window)).to be_nil
      end

      it 'should not set @maintenance_window and call log_and_render_404 when change has no change_window association' do
        change = create_change
        # Ensure change_window is nil
        allow(change).to receive(:change_window).and_return(nil)

        controller_instance.instance_variable_set(:@change, change)

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_maintenance_window_from_change)

        expect(controller_instance.instance_variable_get(:@maintenance_window)).to be_nil
      end
    end

    context 'error scenarios' do
      it 'should raise error when @change is not set' do
        controller_instance.instance_variable_set(:@change, nil)

        expect { controller_instance.send(:load_maintenance_window_from_change) }.to raise_error(NoMethodError)
      end
    end
  end

  describe 'method visibility' do
    it 'should define load_change as private method' do
      expect(controller_instance.private_methods).to include(:load_change)
      expect(controller_instance.public_methods).not_to include(:load_change)
    end

    it 'should define change_current_workspace as private method' do
      expect(controller_instance.private_methods).to include(:change_current_workspace)
      expect(controller_instance.public_methods).not_to include(:change_current_workspace)
    end

    it 'should define load_maintenance_window_from_change as private method' do
      expect(controller_instance.private_methods).to include(:load_maintenance_window_from_change)
      expect(controller_instance.public_methods).not_to include(:load_maintenance_window_from_change)
    end
  end

  describe 'integration' do
    it 'should work together - load change then change workspace' do
      mock_workspace = double('workspace')
      controller_instance.params = { change_id: valid_change.display_id }

      controller_instance.send(:load_change)
      expect(controller_instance.instance_variable_get(:@change)).to eq(valid_change)

      change = controller_instance.instance_variable_get(:@change)
      allow(change).to receive(:workspace).and_return(mock_workspace)

      expect(mock_workspace).to receive(:make_current)
      controller_instance.send(:change_current_workspace)
    end

    it 'should work together - load change then load maintenance_window_from_change' do
      change = create_change
      change_window = create_change_window
      change.update(change_window: change_window)

      controller_instance.params = { change_id: change.display_id }

      controller_instance.send(:load_change)
      expect(controller_instance.instance_variable_get(:@change)).to eq(change)

      controller_instance.send(:load_maintenance_window_from_change)
      expect(controller_instance.instance_variable_get(:@maintenance_window)).to eq(change_window)
    end
  end
end
