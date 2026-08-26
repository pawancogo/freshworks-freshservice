# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Helper::BaseScReferenceForms, type: :module do
  include AccountHelper
  include WorkspaceHelper
  include ClientHelper

  shared_examples 'service catalog reference form seeder' do
    describe '#seed' do
      context 'when service catalog feature is enabled' do
        before(:each) do
          target_workspace.make_current
          Account.current.features.service_catalog.destroy if Account.current.features_included?(:service_catalog)
          Account.current.features.service_catalog.create
        end

        it 'creates service catalog reference form for target workspace' do
          described_class.call
          expect(ServiceCatalog::ReferenceForm.where(account_id: Account.current.id, workspace_id: target_workspace.display_id).count).to eq(1)
          reference_form = target_workspace.reload.service_catalog_reference_form
          expect(reference_form).to be_present
          expect(reference_form.name).to eq("wrkspace_#{target_workspace.display_id}_service_catalog_reference_form")
          expect(reference_form.active).to be_truthy
        end

        it 'skips workspaces that should be excluded based on logic' do
          excluded_workspace.make_current
          expect(excluded_workspace.reload.service_catalog_reference_form).to be_blank
        end

        it 'skips workspaces that already have reference forms' do
          # it already has the reference form when feature is created
          # again call it using described_class.cal
          expect { described_class.call }.not_to change { ServiceCatalog::ReferenceForm.count }
        end

        it 'handles errors gracefully' do
          allow_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:save!).and_raise(StandardError.new("Test error"))
          expect { described_class.call }.not_to raise_error
        end
      end

      context 'when service catalog feature is not enabled' do
        it 'does not create any reference forms' do
          target_workspace.make_current
          expect { described_class.call }.not_to change { ServiceCatalog::ReferenceForm.count }
        end
      end
    end
  end

  describe Seeds::Workspace::Itsm::ServiceCatalogReferenceForms do
    let(:target_workspace) { Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: Account.current.id) }
    let(:excluded_workspace) { Account.current.global_workspace_from_cache }
    let(:deleted_workspace) { Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:archived], account_id: Account.current.id) }

    include_examples 'service catalog reference form seeder'

    it 'skips deleted workspaces' do
      deleted_workspace.make_current
      expect { described_class.call }.not_to change { ServiceCatalog::ReferenceForm.count }
      expect(deleted_workspace.reload.service_catalog_reference_form).to be_blank
    end
  end

  describe Seeds::Account::Msp::ServiceCatalogReferenceForms, account_mode: :msp do
    let(:target_workspace) { Account.current.global_workspace_from_cache }
    let(:excluded_workspace) { Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: Account.current.id) }

    include_examples 'service catalog reference form seeder'
  end
end
