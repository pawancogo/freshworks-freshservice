# frozen_string_literal: true

# Custom lookup fields whose labels produce field names containing _email or _id
# (e.g. label "Email" → lf_email) must resolve {{ticket.<base>_id}} and
# {{ticket.<base>_email}} in workflow Add Note and ticket email notifications.

require_relative '../../../integration_spec_helper'
require_relative 'placeholder_test_helper'

::RSpec.describe 'Ticket custom lookup label placeholders', type: :request do
  include ::TicketHelper
  include ::WorkflowsHelper
  include ::PlaceholderTestHelper
  include ::Integration::Core::TicketApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:lookup_user) { create(:user_agent) }
  let(:workspace) { Account.current.workspaces.first }
  let(:workspace_id) { workspace.display_id }
  let(:timestamp) { Time.now.to_i }
  let(:api_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json'
    }
  end
  let(:email_field) do
    create_ticket_all_users_lookup_field!(label: 'Email', field_alias: 'email', workspace_id: workspace_id)
  end

  describe 'workflow Add Note' do
    before do
      make_account_current
      workspace.make_current
      enable_feature(:workflow)
      allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(true)
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      Account.current.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
    end

    after do
      make_account_current
      disable_feature(:workflow) if Account.current.features_included?(:workflow)
      Account.current.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_call_original
    end

    describe 'lookup label Email' do
      let(:note_prefix) { "Lookup Email wf #{timestamp}: " }

      it 'resolves _id and _email placeholders in the workflow note', testID: 'TC-61827541' do
        base = ticket_lookup_placeholder_base(email_field)

        create_workflow_with_placeholders(
          placeholders: ["#{base}_id", "#{base}_email"],
          note_prefix: note_prefix
        )

        ticket = create_ticket_with_lookup_field!(
          field: email_field,
          user: lookup_user,
          workspace_id: workspace_id,
          headers: api_headers,
          requester_email: admin_user.email
        )
        trigger_workflow(service_request: ticket, user: admin_user)

        verify_workflow_note_contains_values(
          service_request: ticket,
          expected_values: [lookup_user.id.to_s, lookup_user.email],
          note_prefix: note_prefix
        )
      end
    end

    describe 'lookup label Id' do
      let(:note_prefix) { "Lookup Id wf #{timestamp}: " }

      it 'resolves _id placeholder in the workflow note', testID: 'TC-61827543' do
        field = create_ticket_all_users_lookup_field!(label: 'Id', field_alias: 'id', workspace_id: workspace_id)
        base = ticket_lookup_placeholder_base(field)

        create_workflow_with_placeholders(
          placeholders: ["#{base}_id", "#{base}_email"],
          note_prefix: note_prefix
        )

        ticket = create_ticket_with_lookup_field!(
          field: field,
          user: lookup_user,
          workspace_id: workspace_id,
          headers: api_headers,
          requester_email: admin_user.email
        )
        trigger_workflow(service_request: ticket, user: admin_user)

        verify_workflow_note_contains_values(
          service_request: ticket,
          expected_values: [lookup_user.id.to_s],
          note_prefix: note_prefix
        )
      end
    end
  end

  describe 'ticket email notification' do
    let(:base) { ticket_lookup_placeholder_base(email_field) }

    before do
      make_account_current
      workspace.make_current
      @mock_smtp = MockSmtp.new
      @original_perform_deliveries = ActionMailer::Base.perform_deliveries
      allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
      allow(Mail).to receive(:delivery_method).and_return(@mock_smtp)
      ActionMailer::Base.perform_deliveries = true
      configure_new_ticket_lookup_email_template!(workspace: workspace, base_token: base)
    end

    after do
      @mock_smtp&.clear_mails
      ActionMailer::Base.perform_deliveries = @original_perform_deliveries if defined?(@original_perform_deliveries)
    end

    it 'resolves _id and _email placeholders in NEW_TICKET notification email', testID: 'TC-61827542' do
      ticket = create_ticket_with_lookup_field!(
        field: email_field,
        user: lookup_user,
        workspace_id: workspace_id,
        headers: api_headers,
        requester_email: admin_user.email
      )

      Sidekiq::Testing.inline! do
        Helpdesk::TicketNotifier.notify_by_email(EmailNotification::NEW_TICKET, ticket)
      end

      mail = @mock_smtp.delivered_mails.find { |m| Array(m.to).map(&:to_s).include?(admin_user.email) }
      expect(mail).to be_present, "expected notification email to #{admin_user.email}"
      body = mail.html_part&.body&.to_s || mail.body.to_s
      expect_lookup_placeholders_resolved_in_html!(body, user: lookup_user)
    end
  end
end
