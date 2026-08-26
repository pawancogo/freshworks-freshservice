# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Admin::CrFolderBlueprint, type: :blueprint do
  include CannedResponsesHelper
  include WorkspaceHelper

  let(:cr_folder_record) { create_cr_folder({name: 'CR Folder', workspace_id: Workspace.primary_workspace_display_id}) }

  describe 'associated_skeleton view' do
    context 'when account mode is itsm' do

      it 'includes workspace_id field' do
        json = Admin::CrFolderBlueprint.render_as_json(cr_folder_record, view: :associated_skeleton)
        expect(json.keys).to include('workspace_id')
      end

      it 'excludes workspace_ids field' do
        json = Admin::CrFolderBlueprint.render_as_json(cr_folder_record, view: :associated_skeleton)
        expect(json.keys).not_to include('workspace_ids')
      end

      it 'renders workspace_id value correctly' do
        json = Admin::CrFolderBlueprint.render_as_json(cr_folder_record, view: :associated_skeleton)
        expect(json['workspace_id']).to eq(cr_folder_record.workspace_id)
      end
    end

    context 'when account mode is msp', account_mode: :msp do

      it 'includes workspace_ids field' do
        json = Admin::CrFolderBlueprint.render_as_json(cr_folder_record, view: :associated_skeleton)
        expect(json.keys).to include('workspace_ids')
      end

      it 'excludes workspace_id field' do
        json = Admin::CrFolderBlueprint.render_as_json(cr_folder_record, view: :associated_skeleton)
        expect(json.keys).not_to include('workspace_id')
      end

      it 'converts workspace_id to array format' do
        json = Admin::CrFolderBlueprint.render_as_json(cr_folder_record, view: :associated_skeleton)
        expect(json['workspace_ids']).to eq([cr_folder_record.workspace_id])
      end
    end
  end
end
