# frozen_string_literal: true

require 'spec_helper'

# ApiContactsController#invite_multiple — ITSM branch (lines 214–215):
# assignment + `enqueue… unless result.skip_email` (both branches of `unless`).
RSpec.describe ApiContactsController, type: :controller, v2_controller: true, account_mode: :msp do
  include UsersTestHelper
  include ControllerTestHelper
  include ApiUsersTestHelper
  include ClientHelper
  include WorkspaceHelper

  before { setup }

  before_all do
    @account.reload
    @account.save
  end

  describe '#invite_multiple when multiple_portals_itsm_enabled?' do
    before do
      stub_private_api
      workspace_form_setup(@account)
      @workspace = @account.workspaces.primary_workspace
      @contact = add_new_user(@account, name: 'Invitee', email: Faker::Internet.email, workspace_id: @workspace.display_id)
      @account.make_current
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      @contact.update!(active: false)
      allow_any_instance_of(Account).to receive_message_chain(:all_contacts, :find_by).and_return(@contact)
    end

    it 'enqueues activation when resolve_accessible returns skip_email false (line 215, enqueue runs)' do
      portal = @workspace.portal
      result = PortalSelector::Result.new(portal: portal, skip_email: false, error: nil)
      allow(PortalSelector).to receive(:resolve_accessible).with(@contact).and_return(result)
      expect(@contact).to receive(:enqueue_activation_email).with(nil, portal).and_return(true)

      post(:invite_multiple, params: construct_params({ ids: @contact.id.to_s })[:params])

      expect(response).to have_http_status(:accepted)
    end

    it 'does not enqueue when resolve_accessible returns skip_email true (line 215, enqueue skipped)' do
      result = PortalSelector::Result.new(portal: nil, skip_email: true, error: nil)
      allow(PortalSelector).to receive(:resolve_accessible).with(@contact).and_return(result)
      expect(@contact).not_to receive(:enqueue_activation_email)

      post(:invite_multiple, params: construct_params({ ids: @contact.id.to_s })[:params])

      expect(response).to have_http_status(:accepted)
    end
  end
end
