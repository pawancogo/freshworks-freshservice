# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Communication::CommunicationMessageBlueprint, type: :blueprint do
  include CommunicationHelper
  include CommunicationChannelHelper
  include AttachmentHelper
  let(:communication) { create_communication(account) }

  before do
    stub_attachment_virus_check
    create_communication_channel(account, communication)
    # Ensure at least one attachment exists for the communication
    if communication.respond_to?(:all_attachments)
      attachment = build_fixture_attachment('spec/fixtures/files/image.gif', :attachments, { attachable_type: 'Communication::CommunicationMessage', attachable_id: communication.id })
      communication.all_attachments << attachment
    end
  end

  describe ':skeleton view' do
    it 'renders the expected fields' do
      blueprint = described_class.render_as_hash(communication, view: :skeleton)

      expect(blueprint.keys).to contain_exactly(:id, :workspace_id, :object_id, :object_type, :sender_id, :sender_email, :created_at, :updated_at, :subject)
    end
  end

  context 'index views' do
    it 'renders the expected fields for email_index' do
      blueprint = described_class.render_as_hash(communication, view: :email_index)

      expect(blueprint.keys).to contain_exactly(:communication_channels, :created_at, :id, :sender_id, :subject, :object_id, :object_type, :sender_email, :updated_at, :workspace_id)
      expect(blueprint[:communication_channels][0].keys).to contain_exactly(:notifiers, :channel_type)
      expect(blueprint[:communication_channels][0][:notifiers][0].keys.map(&:to_sym)).to contain_exactly(:address, :id, :type)
    end

    it 'renders the expected fields for email_index_public' do
      blueprint = described_class.render_as_hash(communication, view: :email_index_public)

      expect(blueprint.keys).to contain_exactly(:type, :meta_info, :notifiers, :created_at, :id, :sender_id, :object_id, :object_type, :updated_at)
      expect(blueprint[:meta_info].keys).to contain_exactly(:subject)
      expect(blueprint[:notifiers][0].keys.map(&:to_sym)).to contain_exactly(:address, :id, :type)
    end
  end

  describe 'create or show view' do
    it 'renders the expected fields for email_show_or_create' do
      blueprint = described_class.render_as_hash(communication, view: :email_show_or_create)
      expect(blueprint.keys).to contain_exactly(:id, :workspace_id, :object_id, :object_type, :sender_id, :sender_email, :subject, :message, :created_at, :updated_at, :communication_channels,
        :attachments)
      expect(blueprint[:communication_channels][0].keys).to contain_exactly(:channel_type, :notifiers)
      expect(blueprint[:communication_channels][0][:notifiers][0].keys.map(&:to_sym)).to contain_exactly(:address, :id, :type)
    end

    it 'renders the expected fields for email_show_or_create_public' do
      blueprint = described_class.render_as_hash(communication, view: :email_show_or_create_public)
      expect(blueprint.keys).to contain_exactly(:type, :meta_info, :notifiers, :created_at, :id, :sender_id, :object_id, :object_type, :updated_at)
      expect(blueprint[:meta_info].keys).to contain_exactly(:subject, :message, :attachments)
      expect(blueprint[:notifiers][0].keys.map(&:to_sym)).to contain_exactly(:address, :id, :type)
      # Check attachments structure
      expect(blueprint[:meta_info][:attachments]).to be_an(Array)
      unless blueprint[:meta_info][:attachments].empty?
        attachment_keys = blueprint[:meta_info][:attachments].first.keys.map(&:to_sym)
        expect(attachment_keys).not_to include(:canonical_url, :has_access)
      end
    end
  end

  describe ':zoom_create view' do
    it 'renders the expected fields' do
      blueprint = described_class.render_as_hash(communication, view: :zoom_create)
      expected_keys = %i(id workspace_id object_id sender_id sender_email subject communication_channels created_at updated_at object_type)
      expect(blueprint.keys).to contain_exactly(*expected_keys)
      expect(blueprint[:communication_channels][0].keys).to contain_exactly(*%i(id created_at updated_at communication_id workspace_id channel_type notifiers meta_info))
    end
  end

  describe ':zoom_index view' do
    it 'renders the expected fields' do
      blueprint = described_class.render_as_hash(communication, view: :zoom_index)
      expected_keys = %i(id workspace_id object_id sender_id sender_email subject communication_channels created_at updated_at object_type)
      expect(blueprint.keys).to contain_exactly(*expected_keys)
      expect(blueprint[:communication_channels][0].keys).to contain_exactly(*%i(id created_at updated_at communication_id workspace_id channel_type notifiers meta_info))
    end
  end

  describe ':zoom_public view' do
    it 'renders the expected fields' do
      blueprint = described_class.render_as_hash(communication, view: :zoom_public)
      expected_keys = %i(id object_id sender_id notifiers meta_info type created_at updated_at object_type)
      expect(blueprint.keys).to contain_exactly(*expected_keys)
    end
  end

  describe ':central_skeleton view' do
    it 'renders the expected fields' do
      blueprint = described_class.render_as_hash(communication, view: :central_skeleton)
      expected_keys = %i(id workspace_id object_id sender_id sender_email subject created_at updated_at object_type)
      expect(blueprint.keys).to contain_exactly(*expected_keys)
      expect(blueprint[:id]).to eq(communication.id)
      expect(blueprint[:object_type]).to eq({
                                              id: communication.object_type_before_type_cast,
                                              name: communication.object_type
                                            })
    end
  end

  describe ':central_associations view' do
    it 'renders the expected associations' do
      blueprint = described_class.render_as_hash(communication, view: :central_associations)
      expect(blueprint.keys).to contain_exactly(:ticket)
    end
  end

  describe ':central_heavy_fields view' do
    it 'renders the expected heavy fields' do
      blueprint = described_class.render_as_hash(communication, view: :central_heavy_fields)
      expect(blueprint.keys).to contain_exactly(:channel_communications)
    end
  end
end
