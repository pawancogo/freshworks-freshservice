# frozen_string_literal: true

require_relative '../../spec_helper'

require Rails.root.join('components/ticket/spec/helpers/ticket/tickets_test_helper.rb')
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')

# Test controller class for testing NotImplementedError
class TestControllerWithoutDisruptionSource < ApplicationController
  include StatusPage::DisruptionValidator
end

RSpec.describe StatusPage::DisruptionValidator, type: :controller do
  controller(ApplicationController) do
    include StatusPage::DisruptionValidator

    attr_reader :disruption_source

    def set_disruption_source(source)
      @disruption_source = source
    end
  end

  routes { StatusPage::Engine.routes }

  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerTestHelper
  include TicketHelper
  include Change::ChangeWindowsTestHelper
  include ApiV2Helper
  include StatusPage::ConfigsHelper

  before do
    setup
    stub_private_api
    @account.features.status_page.create
    @account.reload
    allow(controller).to receive(:current_account).and_return(@account)
    allow(controller).to receive(:current_user).and_return(@user)
    allow(controller).to receive('log_and_render_404')
    User.current = @user
  end

  after do
    @account.features.status_page.destroy!
  end

  let(:status_page_config) { save_status_page_config.config }
  let(:sp_disruption_id) { 101 }
  let(:different_disruption_id) { sp_disruption_id + 1 }
  let(:status_page_id) { status_page_config[:status_pages].first[:id] }

  before do
    controller.instance_variable_set(:@disruption_source, nil)
    allow(controller).to receive(:current_status_page).and_return({ id: status_page_id })
    controller.params = {}
  end

  describe '#disruption_source' do
    it 'should raise NotImplementedError when not implemented' do
      instance = TestControllerWithoutDisruptionSource.new
      expect { instance.send(:disruption_source) }.to raise_error(NotImplementedError, /must implement #disruption_source/)
    end
  end

  describe '#disruption_id_param' do
    it 'should default to :id' do
      controller.params = { id: sp_disruption_id }
      expect(controller.send(:disruption_id_param)).to eq(:id)
    end
  end

  describe '#validate_disruption_id' do
    context 'with ticket as disruption source' do
      let(:ticket) { create_ticket }
      let!(:module_mapping) do
        StatusPage::ModuleMapping.create!(
          module: ticket,
          status_page_id: status_page_id,
          disruption_id: sp_disruption_id,
          account_id: @account.id
        )
      end

      before do
        controller.set_disruption_source(ticket)
        controller.params = { incident_id: sp_disruption_id }
        allow(controller).to receive(:disruption_id_param).and_return(:incident_id)
      end

      context 'when module mapping exists with correct disruption_id' do
        it 'should not call log_and_render_404' do
          expect(controller).not_to receive('log_and_render_404')
          controller.send(:validate_disruption_id)
        end

        it 'should set @module_mapping instance variable' do
          controller.send(:validate_disruption_id)
          expect(controller.instance_variable_get(:@module_mapping)).to eq(module_mapping)
        end

        it 'should pass validation' do
          expect { controller.send(:validate_disruption_id) }.not_to raise_error
        end
      end

      context 'when module mapping does not exist' do
        before { StatusPage::ModuleMapping.delete_all }

        it 'should call log_and_render_404' do
          expect(controller).to receive('log_and_render_404')
          controller.send(:validate_disruption_id)
        end

        it 'should not set @module_mapping' do
          controller.send(:validate_disruption_id)
          expect(controller.instance_variable_get(:@module_mapping)).to be_nil
        end
      end

      context 'when module mapping exists but disruption_id does not match' do
        before { module_mapping.update!(disruption_id: different_disruption_id) }

        it 'should call log_and_render_404' do
          expect(controller).to receive('log_and_render_404')
          controller.send(:validate_disruption_id)
        end

        it 'should set @module_mapping but still fail validation' do
          controller.send(:validate_disruption_id)
          expect(controller.instance_variable_get(:@module_mapping)).to eq(module_mapping)
        end
      end

      context 'when module mapping exists for different status_page_id' do
        let(:different_status_page_id) { status_page_id + 1 }
        let!(:module_mapping) do
          StatusPage::ModuleMapping.create!(
            module: ticket,
            status_page_id: different_status_page_id,
            disruption_id: sp_disruption_id,
            account_id: @account.id
          )
        end

        it 'should call log_and_render_404' do
          expect(controller).to receive('log_and_render_404')
          controller.send(:validate_disruption_id)
        end

        it 'should not set @module_mapping' do
          controller.send(:validate_disruption_id)
          expect(controller.instance_variable_get(:@module_mapping)).to be_nil
        end
      end

      context 'with different disruption_id_param' do
        before do
          controller.params = { maintenance_id: sp_disruption_id }
          allow(controller).to receive(:disruption_id_param).and_return(:maintenance_id)
        end

        it 'should use the correct param key' do
          expect(controller).not_to receive('log_and_render_404')
          controller.send(:validate_disruption_id)
        end
      end

      context 'when params disruption_id is string' do
        before do
          controller.params = { incident_id: sp_disruption_id.to_s }
          allow(controller).to receive(:disruption_id_param).and_return(:incident_id)
        end

        it 'should convert string to integer for comparison' do
          expect(controller).not_to receive('log_and_render_404')
          controller.send(:validate_disruption_id)
        end
      end
    end

    context 'with maintenance_window as disruption source' do
      let(:maintenance_window) { create_change_window }
      let!(:module_mapping) do
        StatusPage::ModuleMapping.create!(
          module: maintenance_window,
          status_page_id: status_page_id,
          disruption_id: sp_disruption_id,
          account_id: @account.id
        )
      end

      before do
        controller.set_disruption_source(maintenance_window)
        controller.params = { maintenance_id: sp_disruption_id }
        allow(controller).to receive(:disruption_id_param).and_return(:maintenance_id)
      end

      context 'when module mapping exists with correct disruption_id' do
        it 'should not call log_and_render_404' do
          expect(controller).not_to receive('log_and_render_404')
          controller.send(:validate_disruption_id)
        end

        it 'should set @module_mapping instance variable' do
          controller.send(:validate_disruption_id)
          expect(controller.instance_variable_get(:@module_mapping)).to eq(module_mapping)
        end
      end

      context 'when module mapping does not exist' do
        before { StatusPage::ModuleMapping.delete_all }

        it 'should call log_and_render_404' do
          expect(controller).to receive('log_and_render_404')
          controller.send(:validate_disruption_id)
        end
      end
    end
  end
end
