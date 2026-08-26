# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Workspace::Itsm::CannedResponses, type: :model do

  let(:canned_response_class) { described_class.new }

  describe 'CannedResponses seeding (validation only)' do
    it 'has a default General folder seeded' do
      general_folder = Admin::CannedResponses::Folder.find_by(name: 'General', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      expect(general_folder).not_to be_nil
      expect(general_folder.is_default).to be true
      expect(general_folder.folder_type).to eq(Admin::CannedResponses::Folder::FOLDER_TYPE_KEYS_BY_TOKEN[:default])
      expect(general_folder.account_id).to eq(Account.current.id)
      expect(general_folder.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end

    it 'has a Personal folder seeded' do
      personal_folder = Admin::CannedResponses::Folder.find_by(name: "Personal_#{Account.current.id}", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      expect(personal_folder).not_to be_nil
      expect(personal_folder.is_default).to be true
      expect(personal_folder.folder_type).to eq(Admin::CannedResponses::Folder::FOLDER_TYPE_KEYS_BY_TOKEN[:personal])
      expect(personal_folder.account_id).to eq(Account.current.id)
      expect(personal_folder.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end

    it "has a canned response titled 'We've received your request' seeded" do
      response = Admin::CannedResponses::Response.find_by(title: "We've received your request", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      expect(response).not_to be_nil
      expect(response.content_html).to include("Hi {{ticket.requester.name}}")
      expect(response.folder_id).to eq(Admin::CannedResponses::Folder.find_by(name: 'General').id)
      expect(response.account_id).to eq(Account.current.id)
      expect(response.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end
  end

  describe '#seed (behavior)' do
    it 'calls seed_many on folders and responses' do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ template_type: 'it', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      expect(Admin::CannedResponses::Folder).to receive(:seed_many)
      expect(Admin::CannedResponses::Response).to receive(:seed_many)
      canned_response_class.seed
    end

    it 'calls the correct seeding method based on template type' do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ template_type: 'hr', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      expect(canned_response_class).to receive(:seed_hr_workspace_data_cr)
      canned_response_class.seed
    end
    it 'calls the correct seeding method based on template type for IT' do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ template_type: 'it', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      expect(canned_response_class).to receive(:seed_it_workspace_data_cr)
      canned_response_class.seed
    end

    it 'calls the correct seeding method based on template type for Facilities' do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ template_type: 'facilities', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      expect(canned_response_class).to receive(:seed_facilities_workspace_data_cr)
      canned_response_class.seed
    end

    it 'seeds with the correct account_id' do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ template_type: 'it', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      expect(Admin::CannedResponses::Folder).to receive(:seed_many).with(
        :account_id, :name, :workspace_id,
        [
          hash_including(account_id: Account.current.id),
          hash_including(account_id: Account.current.id)
        ]
      )
      expect(Admin::CannedResponses::Response).to receive(:seed_many).with(
        :account_id, :workspace_id, :title,
        [
          hash_including(account_id: Account.current.id)
        ]
      )
      canned_response_class.seed
    end
  end

  it 'seeds with the correct workspace_id' do
    allow(Current).to receive(:workspace_creation_seeding).and_return({ template_type: 'it', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    expect(Admin::CannedResponses::Folder).to receive(:seed_many).with(
      :account_id, :name, :workspace_id,
      [
        hash_including(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID),
        hash_including(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      ]
    )
    expect(Admin::CannedResponses::Response).to receive(:seed_many).with(
      :account_id, :workspace_id, :title,
      [
        hash_including(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      ]
    )
    canned_response_class.seed
  end

end
