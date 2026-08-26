# frozen_string_literal: false
require 'spec_helper'

RSpec.describe ServiceCatalog::ReferenceForm do
  include WorkspaceHelper

  describe 'Creating a new workspace should add a new reference form entry for service catalog module' do
    before_all do
      @account = Account.first.make_current
    end

    it 'Test create workspace should trigger fixture, archival should delete service catalog reference form, un archival should create form' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Workspace).to receive(:enqueue_delete_job).and_return(nil)
        allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |original, feature|
          (feature == :service_catalog) ? true : original.call(feature)
        end
        expect_any_instance_of(Workspace).to receive(:populate_ws_inline_seed)
        expect_any_instance_of(Workspace).to receive(:enqueue_workspace_seed).and_call_original
        allow(SeedFu::PopulateSeed).to receive(:populate).with(array_including('components/reference_form/db/fixtures/workspaces')).and_wrap_original do |original_method, _arg|
          custom_array = ['components/reference_form/db/fixtures/workspaces']
          original_method.call(custom_array)
        end
        workspace = @account.workspaces.create({ name: Faker::Lorem.characters(number: 8), account_id: @account.id, primary: false, state: Workspace::WORKSPACE_STATE[:active],
                                                 template_type: Workspace::TEMPLATE_TYPE[:it], seed_data: true, seed_template_data: true, display_id: @account.workspaces.maximum(:display_id) + 1 })
        workspace.reload
        form = workspace.service_catalog_reference_form
        expect(form).to be_present
        expect(form.service_form_id).to be_present
        expect(form.module_id).to be(FormService::Constants::FORM_MODULES[:service_catalog_reference_form])
        field = form.create_field({label: 'test label', field_type: :custom_decimal})
        expect(field.column_name).to be_nil
        workspace_display_id = workspace.display_id
        # archival check
        WorkspaceArchivalWorker.new.perform({workspace_display_id: workspace_display_id})
        form = ServiceCatalog::ReferenceForm.find_by(workspace_id: workspace_display_id)
        expect(form).to be_nil
        # un archival check
        workspace.state = Workspace::WORKSPACE_STATE[:archived]
        workspace.save!
        workspace.state = Workspace::WORKSPACE_STATE[:active]
        workspace.save!
        workspace.reload
        form = workspace.service_catalog_reference_form
        expect(form).to be_present
      end
    end
  end

  describe 'Enabling service_catalog feature on an account' do
    before_all do
      @account = Account.first.make_current
    end

    it 'should create service catalog reference form for all valid workspaces in the account' do
      Account.current.features.service_catalog.destroy
      ws1 = @account.workspaces.create({ name: Faker::Lorem.characters(number: 8), account_id: @account.id, primary: false, state: Workspace::WORKSPACE_STATE[:active],
                                         template_type: Workspace::TEMPLATE_TYPE[:it], seed_data: true, seed_template_data: true, display_id: @account.workspaces.maximum(:display_id) + 1 })
      ws1.service_catalog_reference_form.destroy if ws1.service_catalog_reference_form.present?

      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        Account.current.features.service_catalog.create
        ws1.reload
        form = ws1.service_catalog_reference_form
        expect(form).to be_present
        expect(form.service_form_id).to be_present
        expect(form.module_id).to be(FormService::Constants::FORM_MODULES[:service_catalog_reference_form])
      end
    end

    it 'negative case: create service catalog reference form throws error' do
      Account.current.features.service_catalog.destroy
      allow_any_instance_of(Workspace).to receive(:build_service_catalog_reference_form).and_raise(StandardError)
      ws1 = @account.workspaces.create({ name: Faker::Lorem.characters(number: 8), account_id: @account.id, primary: false, state: Workspace::WORKSPACE_STATE[:active],
                                         template_type: Workspace::TEMPLATE_TYPE[:it], seed_data: true, seed_template_data: true, display_id: @account.workspaces.maximum(:display_id) + 1 })
      ws1.service_catalog_reference_form.destroy if ws1.service_catalog_reference_form.present?

      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        Account.current.features.service_catalog.create
        ws1.reload
        form = ws1.service_catalog_reference_form
        expect(form).to be_nil
      end
    end

    context 'service_reference_form_feed: error cases' do
      let(:workspace) { instance_double(Workspace, global?: false, deleted?: false, service_catalog_reference_form: nil, display_id: '123') }
      let(:account) { instance_double(Account, workspaces: [workspace]) }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'handles nil form object during error' do
        allow(workspace).to receive(:build_service_catalog_reference_form).and_raise(StandardError.new('Test error'))

        ServiceCatalogReferenceFormSeed.new.perform({})

        expect(NewRelic::Agent).to have_received(:notice_error).with(
          kind_of(StandardError),
          custom_params: {
            description: 'Error creating service catalog reference form for workspace with id = 123',
            form_errors: ''  # Will be empty string since service_catalog_reference_form is nil
          }
        )
      end

      it 'handles form with nil errors during error' do
        form = instance_double(ServiceCatalog::ReferenceForm, errors: nil)
        allow(workspace).to receive(:build_service_catalog_reference_form).and_return(form)
        allow(form).to receive(:save!).and_raise(StandardError.new('Test error'))

        ServiceCatalogReferenceFormSeed.new.perform({})

        expect(NewRelic::Agent).to have_received(:notice_error).with(
          kind_of(StandardError),
          custom_params: {
            description: 'Error creating service catalog reference form for workspace with id = 123',
            form_errors: ''  # Will be empty since errors is nil
          }
        )
      end

      it 'handles form with empty errors during error' do
        errors = instance_double(ActiveModel::Errors, messages: {})
        form = instance_double(ServiceCatalog::ReferenceForm, errors: errors)
        allow(workspace).to receive(:build_service_catalog_reference_form).and_return(form)
        allow(form).to receive(:save!).and_raise(StandardError.new('Test error'))

        ServiceCatalogReferenceFormSeed.new.perform({})

        expect(NewRelic::Agent).to have_received(:notice_error).with(
          kind_of(StandardError),
          custom_params: {
            description: 'Error creating service catalog reference form for workspace with id = 123',
            form_errors: '{}'  # String representation of empty hash
          }
        )
      end

      it 'handles form with actual errors during error' do
        error_messages = {'name' => ['cannot be blank']}
        errors = instance_double(ActiveModel::Errors, messages: error_messages)
        form = instance_double(ServiceCatalog::ReferenceForm, errors: errors)
        allow(workspace).to receive(:build_service_catalog_reference_form).and_return(form)
        allow(form).to receive(:save!).and_raise(StandardError.new('Test error'))

        ServiceCatalogReferenceFormSeed.new.perform({})

        expect(NewRelic::Agent).to have_received(:notice_error).with(
          kind_of(StandardError),
          custom_params: {
            description: 'Error creating service catalog reference form for workspace with id = 123',
            form_errors: error_messages.to_s
          }
        )
      end
    end
  end
end
