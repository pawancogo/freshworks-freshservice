# frozen_string_literal: true

require 'spec_helper'
require_relative '../../document_generator_helper'

RSpec.describe ESignature::MarketplaceSignService, type: :unit do
  include DocumentGeneratorHelper

  before do
    stub_request(:any, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
    primary_workspace = Workspace.primary_workspace
    signature_info = [
      {
        'id' => 1,
        'name' => 'Signer 1',
        'order' => 1,
        'x' => 100,
        'y' => 200,
        'page' => 1,
        'width' => 150,
        'height' => 50
      },
      {
        'id' => 2,
        'name' => 'Signer 2',
        'order' => 2,
        'x' => 300,
        'y' => 400,
        'page' => 2,
        'width' => 200,
        'height' => 75
      }
    ]

    @docusign_app_id = MarketplaceConfig::MKP_EXTENSION_IDS['docusign_esign']

    @template = build_doc_template(
      workspace_id: primary_workspace.display_id,
      configs: { 'signature_info' => signature_info },
      attachment: true,
      esign_app_id: @docusign_app_id
    )

    @catalog_item = build_catalog_item(
      workspace_id: primary_workspace.display_id,
      template_id: @template.id
    )

    @requested_item = build_requested_item(
      workspace_id: primary_workspace.display_id,
      catalog_item_id: @catalog_item.id
    )

    @requested_document = build_requested_document(
      template_id: @template.id,
      user_id: Account.current.users.first.id,
      requested_item_id: @requested_item.id,
      status: :signature_awaiting,
      esign_app_id: @docusign_app_id
    )
  end

  describe '#build_send_input_payload' do
    it 'includes fs_document_signers with width and height keys and values' do
      service = described_class.new(requested_document: @requested_document)

      # Mock DocuSign app configuration
      docusign_app_config = {
        id: @docusign_app_id,
        name: 'DocuSign - Orch',
        esign_provider_name: 'docusign_esign',
        description: 'Perform operations on DocuSign account, users, envelopes and documents.',
        installed_app_id: '1014423',
        esign_enabled: true,
        app_enabled: true,
        show_upgrade: true
      }
      allow(service).to receive(:find_installed_esign_app).and_return(docusign_app_config)

      resolved_props = [
        {
          'order' => 1,
          'label' => 'Signer 1',
          'signeeName' => 'John Doe',
          'signeeEmail' => 'john.doe@example.com'
        },
        {
          'order' => 2,
          'label' => 'Signer 2',
          'signeeName' => 'Jane Smith',
          'signeeEmail' => 'jane.smith@example.com'
        }
      ]

      allow(service).to receive(:resolve_signature_properties).and_return(resolved_props)
      allow(RequestedDocumentBlueprint).to receive(:render_as_hash).and_return({})

      payload = service.send(:build_send_input_payload)

      expect(payload).to have_key(:fs_document_signers)
      expect(payload[:fs_document_signers]).to be_an(Array)
      expect(payload[:fs_document_signers].length).to eq(2)

      # Verify all signers have width and height keys
      payload[:fs_document_signers].each do |signer|
        expect(signer).to have_key(:width)
        expect(signer).to have_key(:height)
      end

      # Verify specific values are converted to strings
      first_signer = payload[:fs_document_signers][0]
      expect(first_signer[:width]).to eq('150')
      expect(first_signer[:height]).to eq('50')

      second_signer = payload[:fs_document_signers][1]
      expect(second_signer[:width]).to eq('200')
      expect(second_signer[:height]).to eq('75')
    end

    it 'includes fs_document_meta with page_layout and coordinate_system from document_template' do
      page_layout = { '1' => { 'width' => 612, 'height' => 792 } }
      coordinate_system = { 'origin' => 'top_left' }
      mock_template = double('DocumentTemplate', page_layout: page_layout, coordinate_system: coordinate_system)
      allow(@requested_document).to receive(:document_template).and_return(mock_template)
      service = described_class.new(requested_document: @requested_document)
      allow(RequestedDocumentBlueprint).to receive(:render_as_hash).and_return({})
      allow(service).to receive(:find_installed_esign_app).and_return(
        id: @docusign_app_id,
        version_id: 'v1',
        installed_app_id: '1014423',
        esign_provider_name: 'docusign_esign',
        configs: {}
      )
      allow(service).to receive(:resolve_signature_properties).and_return([])
      allow(service).to receive(:build_signers).and_return([])

      payload = service.send(:build_send_input_payload)

      expect(payload).to have_key(:fs_document_meta)
      expect(payload[:fs_document_meta][:page_layout]).to eq(page_layout)
      expect(payload[:fs_document_meta][:coordinate_system]).to eq(coordinate_system)
    end

    it 'includes fs_document_meta with empty hashes when document_template has nil page_layout and coordinate_system' do
      @template.update!(page_layout: nil, coordinate_system: nil)
      service = described_class.new(requested_document: @requested_document)
      allow(RequestedDocumentBlueprint).to receive(:render_as_hash).and_return({})
      allow(service).to receive(:find_installed_esign_app).and_return(
        id: @docusign_app_id,
        version_id: 'v1',
        installed_app_id: '1014423',
        esign_provider_name: 'docusign_esign',
        configs: {}
      )
      allow(service).to receive(:resolve_signature_properties).and_return([])
      allow(service).to receive(:build_signers).and_return([])

      payload = service.send(:build_send_input_payload)

      expect(payload[:fs_document_meta][:page_layout]).to eq({})
      expect(payload[:fs_document_meta][:coordinate_system]).to eq({})
    end

    it 'includes fs_document_meta with empty hashes when document_template is nil' do
      service = described_class.new(requested_document: @requested_document)
      allow(RequestedDocumentBlueprint).to receive(:render_as_hash).and_return({})
      allow(@requested_document).to receive(:document_template).and_return(nil)
      allow(service).to receive(:find_installed_esign_app).and_return(
        id: @docusign_app_id,
        version_id: 'v1',
        installed_app_id: '1014423',
        esign_provider_name: 'docusign_esign',
        configs: {}
      )
      allow(service).to receive(:resolve_signature_properties).and_return([])
      allow(service).to receive(:build_signers).and_return([])

      payload = service.send(:build_send_input_payload)

      expect(payload[:fs_document_meta][:page_layout]).to eq({})
      expect(payload[:fs_document_meta][:coordinate_system]).to eq({})
    end
  end
end
