# frozen_string_literal: true

require_relative '../../spec_helper'

module Solution
  RSpec.describe FoldersV2Controller, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include FoldersCommonCases
    include SolutionsHelper
    include WorkspaceHelper
    include WorkspacesHelper
    include ClientHelper
    include ControllerTestHelper

    def request_params
      { version: '_', format: :json }
    end

    def wrap_cname(params)
      { folders_v2: params }
    end

    before do
      setup
      stub_private_api
      add_test_agent(@account).make_current
    end

    describe '#update' do
      context 'when account mode is MSP', account_mode: :msp do
        let!(:msp_client) { Client.msp_client }
        let(:category) { create_category(workspace_id: msp_client.display_id) }
        # MSP FolderValidation#validate_visibility_workspace_mapping calls
        # applicable_to_workspace_ids.include? when visibility is anyone; nil blows up.
        # logged_users avoids that branch while still exercising validate_group_folder / FolderDelegator.
        let(:folder) do
          create_folder(
            category_id: category.id,
            visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:logged_users],
            applicable_to_workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
          )
        end

        context 'when FolderDelegator receives portal fields' do
          before do
            @account.make_current
            allow(@account).to receive(:msp_enabled?).and_return(false)
          end

          it 'does not merge portal_access_mode/portal_ids into delegator args when esm_multiple_portals_itsm? is false' do
            allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
            captured_args = nil
            allow(Solution::FolderDelegator).to receive(:new).and_wrap_original do |method, *args|
              captured_args = args[0]
              method.call(*args)
            end

            put(:update, construct_params(id: folder.id, name: "#{folder.name} line214-off"))

            expect(response).to have_http_status(:ok)
            expect(captured_args).not_to have_key(:portal_access_mode)
            expect(captured_args).not_to have_key(:portal_ids)
          end
        end
      end
    end

    # Direct coverage for validate_group_folder portal merge (folders_v2_controller.rb ~214).
    describe '#validate_group_folder' do
      let(:folder) { instance_double(Solution::Folder, is_default?: false) }
      let(:category) { instance_double(Solution::Category, is_default?: false) }
      let(:delegator) { instance_double(Solution::FolderDelegator, valid?: true) }
      let(:visibility) { Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:logged_users] }

      def assign_params_for_validate_group_folder!
        p = ActionController::Parameters.new(
          action: 'update',
          folders_v2: {
            visibility: visibility,
            portal_access_mode: 'specific',
            portal_ids: [101, 102]
          }
        )
        p.permit!
        controller.params = p
      end

      before do
        controller.instance_variable_set(:@item, folder)
        controller.instance_variable_set(:@category, category)
        allow(controller).to receive(:render_custom_errors)
        assign_params_for_validate_group_folder!
      end

      it 'merges portal_access_mode and portal_ids into FolderDelegator args when esm_multiple_portals_itsm? is true' do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)

        expect(Solution::FolderDelegator).to receive(:new).with(
          hash_including(
            action: 'update',
            visibility: visibility,
            portal_access_mode: 'specific',
            portal_ids: [101, 102],
            category: category
          ),
          folder
        ).and_return(delegator)

        controller.send(:validate_group_folder)
      end

      it 'does not merge portal fields into FolderDelegator args when esm_multiple_portals_itsm? is false' do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)

        expect(Solution::FolderDelegator).to receive(:new).with(
          hash_not_including(:portal_access_mode, :portal_ids),
          folder
        ).and_return(delegator)

        controller.send(:validate_group_folder)
      end
    end
  end
end
