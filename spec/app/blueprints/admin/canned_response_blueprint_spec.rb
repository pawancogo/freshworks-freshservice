# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Admin::CannedResponseBlueprint, type: :blueprint do
  include CannedResponsesHelper
  include WorkspaceHelper

  let(:canned_response_record) { create_response(get_ca_params) }

  describe 'basic view' do
    context 'when account mode is itsm' do

      it 'includes workspace_id field' do
        json = Admin::CannedResponseBlueprint.render_as_json(canned_response_record, view: :basic)
        expect(json.keys).to include('workspace_id')
      end

      it 'excludes workspace_ids field' do
        json = Admin::CannedResponseBlueprint.render_as_json(canned_response_record, view: :basic)
        expect(json.keys).not_to include('workspace_ids')
      end

      it 'renders workspace_id value correctly' do
        json = Admin::CannedResponseBlueprint.render_as_json(canned_response_record, view: :basic)
        expect(json['workspace_id']).to eq(canned_response_record.workspace_id)
      end

      it 'excludes workspaces association' do
        json = Admin::CannedResponseBlueprint.render_as_json(canned_response_record, view: :basic)
        expect(json.keys).not_to include('workspaces')
      end
    end

    context 'when account mode is msp', account_mode: :msp do

      before_all do
        @account = Account.msp.first.make_current
      end

      before(:each) do
        create_cr_folder({ name: 'CR Folder', is_default: true})
      end

      it 'includes workspace_ids field' do
        json = Admin::CannedResponseBlueprint.render_as_json(canned_response_record, view: :basic)
        expect(json.keys).to include('workspace_ids')
      end

      it 'excludes workspace_id field' do
        json = Admin::CannedResponseBlueprint.render_as_json(canned_response_record, view: :basic)
        expect(json.keys).not_to include('workspace_id')
      end

      it 'converts workspace_id to array format' do
        json = Admin::CannedResponseBlueprint.render_as_json(canned_response_record, view: :basic)
        expect(json['workspace_ids']).to eq([canned_response_record.workspace_id])
      end

      context 'when its private API' do
        before do
          allow(Current).to receive(:private_api?).and_return(true)
        end

        it 'includes workspaces association' do
          json = Admin::CannedResponseBlueprint.render_as_json(canned_response_record, view: :basic)
          expect(json.keys).to include('workspaces')
        end

        it 'renders workspaces as array' do
          json = Admin::CannedResponseBlueprint.render_as_json(canned_response_record, view: :basic)
          expect(json['workspaces']).to be_an(Array)
        end
      end

      context 'when its public API' do
        before do
          allow(Current).to receive(:private_api?).and_return(false)
        end

        it 'excludes workspaces association' do
          json = Admin::CannedResponseBlueprint.render_as_json(canned_response_record, view: :basic)
          expect(json.keys).not_to include('workspaces')
        end
      end
    end
  end
end
