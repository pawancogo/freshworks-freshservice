# frozen_string_literal: true

require 'spec_helper'
require_relative '../../document_generator_helper.rb'

RSpec.describe ESignature::EsignDataDestroyer do
  include DocumentGeneratorHelper

  let!(:primary_workspace) { Workspace.primary_workspace }
  let!(:template1) { build_doc_template(name: 'Template 1', esign_app_id: 11111, workspace_id: primary_workspace.id, attachment: true) }
  let!(:template2) { build_doc_template(name: 'Template 2', esign_app_id: 10151, workspace_id: primary_workspace.id, attachment: true) }
  let!(:catalog_item) { build_catalog_item(workspace_id: primary_workspace.display_id, template_id: template2.id) }
  let!(:requested_item) { build_requested_item(workspace_id: primary_workspace.display_id, catalog_item_id: catalog_item.id) }
  let!(:requested_document) { build_requested_document(name: 'Requested Document', status: :signature_awaiting, template_id: template2.id, requested_item_id: requested_item.id, esign_app_id: 10151, workspace_id: primary_workspace.id, signature_request_id: '12345') }
  let(:args) { { esign_provider_app_id: 10151 } }

  describe 'Esign data destroyer' do
    it 'updates esign settings for matching workspaces, nullifies esign_app_id for matching templates and cancels signature meta data for matching requested documents when cancel_request is true' do
      Config.update_esign_provider(primary_workspace, 10151)
      described_class.new.perform(args.merge(cancel_requests: true))
      expect(primary_workspace.reload.esign_app_id).to eq(0)
      expect(template1.reload.esign_app_id).to eq(11111)
      expect(template2.reload.esign_app_id).to be_nil
      expect(requested_document.reload.status).to eq('signature_cancelled')
    end

    it 'does not cancel signature meta data for requested documents when cancel_request is false' do
      Config.update_esign_provider(primary_workspace, 10151)
      described_class.new.perform(args)
      expect(primary_workspace.reload.esign_app_id).to eq(0)
      expect(template1.reload.esign_app_id).to eq(11111)
      expect(template2.reload.esign_app_id).to be_nil
      expect(requested_document.reload.status).to eq('signature_awaiting')
    end

    it 'logs errors if an exception occurs' do
      allow_any_instance_of(ESignature::EsignDataDestroyer).to receive(:update_esign_provider_for_workspaces).and_raise(StandardError.new('Test error'))
      expect(Rails.logger).to receive(:tagged).with('ESIGN_DATA_DESTROYER')
      described_class.new.perform(args)
    end
  end

  after do
    template1.destroy
    template2.destroy
    catalog_item.destroy
    requested_item.destroy
    requested_document.destroy
  end
end
