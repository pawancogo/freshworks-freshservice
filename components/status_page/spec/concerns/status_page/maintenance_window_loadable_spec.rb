# frozen_string_literal: true

require_relative '../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')

class TestMaintenanceWindowLoadableController < ApplicationController
  include StatusPage::MaintenanceWindowLoadable

  attr_accessor :current_account, :current_user, :params
end

RSpec.describe StatusPage::MaintenanceWindowLoadable, type: :controller do
  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include Itil::ItilModuleHelper
  include ApiV2Helper
  include Change::ChangeWindowsTestHelper

  before do
    setup
  end

  let(:valid_maintenance_window) do
    create_change_window(
      workspace_id: Workspace.primary_workspace_display_id
    )
  end

  let(:controller_instance) { TestMaintenanceWindowLoadableController.new }

  before do
    controller_instance.current_account = @account
    controller_instance.current_user = @user
  end

  describe 'concern inclusion' do
    it 'should be includable in controllers' do
      expect(TestMaintenanceWindowLoadableController.included_modules).to include(StatusPage::MaintenanceWindowLoadable)
    end

    it 'should extend ActiveSupport::Concern' do
      expect(StatusPage::MaintenanceWindowLoadable).to respond_to(:included)
    end

    it 'should add private methods to including class' do
      expect(controller_instance.private_methods).to include(:load_maintenance_window)
      expect(controller_instance.private_methods).to include(:change_current_workspace)
    end
  end

  describe '#load_maintenance_window' do
    context 'with valid maintenance_window_id' do
      it 'should load maintenance window and set @maintenance_window instance variable' do
        controller_instance.params = { maintenance_window_id: valid_maintenance_window.id }

        controller_instance.send(:load_maintenance_window)

        expect(controller_instance.instance_variable_get(:@maintenance_window)).to eq(valid_maintenance_window)
      end
    end

    context 'with invalid maintenance_window_id' do
      it 'should not set @maintenance_window and call log_and_render_404 for non-existent maintenance window' do
        controller_instance.params = { maintenance_window_id: 999999 }

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_maintenance_window)

        expect(controller_instance.instance_variable_get(:@maintenance_window)).to be_nil
      end

      it 'should not set @maintenance_window and call log_and_render_404 for nil maintenance_window_id' do
        controller_instance.params = { maintenance_window_id: nil }

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_maintenance_window)

        expect(controller_instance.instance_variable_get(:@maintenance_window)).to be_nil
      end

      it 'should not set @maintenance_window and call log_and_render_404 for empty string maintenance_window_id' do
        controller_instance.params = { maintenance_window_id: '' }

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_maintenance_window)

        expect(controller_instance.instance_variable_get(:@maintenance_window)).to be_nil
      end
    end

    context 'edge cases' do
      it 'should handle missing params gracefully' do
        controller_instance.params = {}

        expect(controller_instance).to receive('log_and_render_404')

        expect { controller_instance.send(:load_maintenance_window) }.not_to raise_error
        expect(controller_instance.instance_variable_get(:@maintenance_window)).to be_nil
      end

      it 'should handle integer maintenance_window_id' do
        controller_instance.params = { maintenance_window_id: valid_maintenance_window.id.to_i }

        controller_instance.send(:load_maintenance_window)

        expect(controller_instance.instance_variable_get(:@maintenance_window)).to eq(valid_maintenance_window)
      end
    end

    context 'archived workspace filtering' do
      let(:archived_workspace) { FactoryBot.create(:workspace, account: @account, state: 2) }
      let(:archived_maintenance_window) do
        create_change_window(
          type: :maintenance_window,
          workspace_id: archived_workspace.id
        )
      end

      it 'should not load maintenance window from archived workspace' do
        controller_instance.params = { maintenance_window_id: archived_maintenance_window.id }

        expect(controller_instance).to receive('log_and_render_404')

        controller_instance.send(:load_maintenance_window)

        expect(controller_instance.instance_variable_get(:@maintenance_window)).to be_nil
      end
    end
  end

  describe '#change_current_workspace' do
    context 'with maintenance window having workspace' do
      it 'should call make_current on maintenance window workspace' do
        mock_workspace = double('workspace')
        valid_maintenance_window.instance_variable_set(:@workspace, mock_workspace)
        allow(valid_maintenance_window).to receive(:workspace).and_return(mock_workspace)

        controller_instance.instance_variable_set(:@maintenance_window, valid_maintenance_window)

        expect(mock_workspace).to receive(:make_current)

        controller_instance.send(:change_current_workspace)
      end

      it 'should access workspace through @maintenance_window instance variable' do
        mock_workspace = double('workspace')
        allow(mock_workspace).to receive(:make_current)

        mock_maintenance_window = double('maintenance_window')
        allow(mock_maintenance_window).to receive(:workspace).and_return(mock_workspace)

        controller_instance.instance_variable_set(:@maintenance_window, mock_maintenance_window)

        expect(mock_maintenance_window).to receive(:workspace).and_return(mock_workspace)

        controller_instance.send(:change_current_workspace)
      end
    end

    context 'error scenarios' do
      it 'should handle maintenance window with nil workspace gracefully' do
        mock_maintenance_window = double('maintenance_window')
        allow(mock_maintenance_window).to receive(:workspace).and_return(nil)

        controller_instance.instance_variable_set(:@maintenance_window, mock_maintenance_window)

        expect { controller_instance.send(:change_current_workspace) }.not_to raise_error
      end

      it 'should raise error when @maintenance_window is not set' do
        controller_instance.instance_variable_set(:@maintenance_window, nil)

        expect { controller_instance.send(:change_current_workspace) }.to raise_error(NoMethodError)
      end
    end
  end

  describe 'method visibility' do
    it 'should define load_maintenance_window as private method' do
      expect(controller_instance.private_methods).to include(:load_maintenance_window)
      expect(controller_instance.public_methods).not_to include(:load_maintenance_window)
    end

    it 'should define change_current_workspace as private method' do
      expect(controller_instance.private_methods).to include(:change_current_workspace)
      expect(controller_instance.public_methods).not_to include(:change_current_workspace)
    end
  end

  describe 'integration' do
    it 'should work together - load maintenance window then change workspace' do
      mock_workspace = double('workspace')
      controller_instance.params = { maintenance_window_id: valid_maintenance_window.id }

      controller_instance.send(:load_maintenance_window)
      expect(controller_instance.instance_variable_get(:@maintenance_window)).to eq(valid_maintenance_window)

      maintenance_window = controller_instance.instance_variable_get(:@maintenance_window)
      allow(maintenance_window).to receive(:workspace).and_return(mock_workspace)

      expect(mock_workspace).to receive(:make_current)
      controller_instance.send(:change_current_workspace)
    end
  end
end
