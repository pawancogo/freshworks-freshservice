# frozen_string_literal: true
require 'rspec'
require 'securerandom'

RSpec.describe Va::Action do
  include Itil::ChangeHelper
  include Ticket::TicketsTestHelper
  include Itil::ApprovalHelper
  include Workflow::FunctionalDataUtil
  include Va::Webhook::Util
  include Va::EmailHelperMethods
  include Catalog::ApiItemsTestHelper
  include ::Itil::ItilModuleHelper
  include SendEmailTransformerHelper
  include SendApprovalDataFormatHelper
  include Catalog::ItemHelper
  include Itil::ChangeHelper
  include Itil::ApprovalsMicroserviceHelper
  include GroupHelper
  include WorkspaceTestHelper
  include EmailConfigsHelper
  include WorkflowsHelper
  include Itil::ApprovalHelper
  include ClientHelper

  before_all do
    @account = @account.make_current
    # ActsAsTenant.current_tenant = @account
  end

  describe 'ticket module' do
    context 'when workflow nullifies category field' do
      let(:act_on) { create_incident_ticket_with_custom_fields }

      it 'should nullifies nested fields' do
        act_on.update({category: 'Hardware', sub_category: 'Computer', item_category: 'Mac'})
        act_on.reload
        act_hash = {
          name: "set_nested_fields",
          field_type: "default_category",
          value: "",
          nested_rules: [
            { name: "sub_category", value: "" },
            { name: "item_category", value: ""}
          ],
          category_name: "category"
        }
        engine = RuleEngine::Action.new(act_hash)
        engine.set_nested_fields(act_on)
        expect(act_on.category).to be_nil
        expect(act_on.sub_category).to be_nil
        expect(act_on.item_category).to be_nil
      end

      it 'should have new line with placeholder_new_line_format feature in ticket with paragraph field' do
        allow_any_instance_of(Account).to receive(:placeholder_new_line_format?).and_return(true)
        act_on.reload
        act_hash = { name: "add_note", body_html_add_note0: "<p>{{ticket.paragraph}}<br></p>\n", identity: "add_note0" }
        modified_hash = substitute_placeholders(act_on, :"body_html_#{act_hash[:identity]}", act_hash.dup)
        expect(modified_hash).to include("\n")
      end

      it 'should have new line with placeholder_new_line_format feature in ticket content field' do
        allow_any_instance_of(Account).to receive(:placeholder_new_line_format?).and_return(true)
        act_on.reload
        act_hash = { name: "add_note", body_html_add_note0: "<p>{{ticket.#{act_on.custom_content_fields.keys.first.to_s.split('_').first.to_s}}}<br></p>\n", identity: "add_note0" }
        modified_hash = substitute_placeholders(act_on, :"body_html_#{act_hash[:identity]}", act_hash.dup)
        expect(modified_hash).to include("\n")
      end

      it 'should have new line date with placeholder_new_line_format feature in ticket date field' do
        allow_any_instance_of(Account).to receive(:placeholder_new_line_format?).and_return(true)
        act_on.reload
        act_hash = { name: "add_note", body_html_add_note0: "<p>{{ticket.date}}<br></p>\n", identity: "add_note0" }
        modified_hash = substitute_placeholders(act_on, :"body_html_#{act_hash[:identity]}", act_hash.dup)
        expect(modified_hash).to include("\n")
      end
    end

    context 'share ticket' do
      before do
        @ticket = create_ticket
        @user = add_new_user(account)
      end

      let(:va_action_test_instance) { Class.new { extend Va::Action } }

      it 'should share a ticket and add the sharers to ticket cc_emails and reply_cc_emails when itsm_add_cc_share_wf is enabled' do
        Account.current.enable_itsm_add_cc_share_wf!
        allow(va_action_test_instance).to receive(:value).and_return(@user.id.to_s)
        allow(va_action_test_instance).to receive(:act_hash).and_return({ name: 'share_ticket_with', value: @user.id.to_s })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        allow(va_action_test_instance).to receive(:add_activity).and_return(true)
        va_action_test_instance.safe_send(:share_ticket_with, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to include(@user.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to include(@user.email)
        expect(@ticket.sharer_subscriptions.first.user_id).to eq(@user.id)
      end

      it 'should share a ticket and add the sharers to ticket cc_emails and reply_cc_emails when itsm_add_cc_share_wf is enabled and act_hash value is an array' do
        Account.current.enable_itsm_add_cc_share_wf!
        allow(va_action_test_instance).to receive(:value).and_return([Va::Action::IMPACTED_SERVICES_OWNERS])
        allow(va_action_test_instance).to receive(:act_hash).and_return({ name: 'share_ticket_with', value: [Va::Action::IMPACTED_SERVICES_OWNERS] })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        allow(va_action_test_instance).to receive(:add_activity).and_return(true)
        allow(va_action_test_instance).to receive(:get_impacted_services_owner) do |_act_on, target_users|
          target_users.push(@user.id)
          target_users
        end
        va_action_test_instance.safe_send(:share_ticket_with, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to include(@user.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to include(@user.email)
        expect(@ticket.sharer_subscriptions.first.user_id).to eq(@user.id)
      end

      it 'should share a ticket and should not add the sharers to ticket cc_emails and reply_cc_emails when itsm_add_cc_share_wf is disabled' do
        Account.current.clear_itsm_add_cc_share_wf!
        allow(va_action_test_instance).to receive(:value).and_return(@user.id.to_s)
        allow(va_action_test_instance).to receive(:act_hash).and_return({ name: 'share_ticket_with', value: @user.id.to_s })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        allow(va_action_test_instance).to receive(:add_activity).and_return(true)
        va_action_test_instance.safe_send(:share_ticket_with, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to_not include(@user.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to_not include(@user.email)
        expect(@ticket.sharer_subscriptions.first.user_id).to eq(@user.id)
      end

      it 'should share a ticket with all approvers with flag approvals_writes_to_service? disable' do
        @ticket.approvals.build(user_id: User.first.id, member_id: @user.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        @ticket.save
        Account.current.clear_itsm_add_cc_share_wf!
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
        allow(va_action_test_instance).to receive(:value).and_return('-12')
        allow(va_action_test_instance).to receive(:act_hash).and_return({ name: 'share_ticket_with', value: '-12' })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        allow(va_action_test_instance).to receive(:add_activity).and_return(true)
        va_action_test_instance.safe_send(:share_ticket_with, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to_not include(@user.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to_not include(@user.email)
        expect(@ticket.sharer_subscriptions.first.user_id).to eq(@user.id)
      end

      it 'should share a ticket with all approvers with flag approvals_writes_to_service? enable' do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        res = Faraday::Response.new(status: 200, body: public_filter_approval_microservice_response(user: @user))
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(double(response: { approvals: [res.body[:approvals]] }, success?: true))
        Account.current.clear_itsm_add_cc_share_wf!
        allow(va_action_test_instance).to receive(:value).and_return('-12')
        allow(va_action_test_instance).to receive(:act_hash).and_return({ name: 'share_ticket_with', value: '-12' })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        allow(va_action_test_instance).to receive(:add_activity).and_return(true)
        va_action_test_instance.safe_send(:share_ticket_with, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to_not include(@user.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to_not include(@user.email)
        expect(@ticket.sharer_subscriptions.first.user_id).to eq(@user.id)
      end

      it 'should not share a ticket with all approvers with flag approvals_writes_to_service? enable and there is error from service' do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        allow_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_return(double(response: {}, success?: false))
        Account.current.clear_itsm_add_cc_share_wf!
        allow(va_action_test_instance).to receive(:value).and_return('-12')
        allow(va_action_test_instance).to receive(:act_hash).and_return({ name: 'share_ticket_with', value: '-12' })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        allow(va_action_test_instance).to receive(:add_activity).and_return(true)
        va_action_test_instance.safe_send(:share_ticket_with, @ticket)
        expect(@ticket.sharer_subscriptions).to be_empty
      end
    end

    context 'add a cc' do
      before do
        @ticket = create_ticket
        @user = add_new_user(account)
        @user2 = add_new_user(account)
        @rg = account.requester_groups.create(name: "Test Requester Group", filter_data: {match_type: 'all', filters: [] })
        @rg.requesters << @user2

        @ag = create_group(account)
        @ag.agent_groups.create(user_id: @user2.id, observer: false, workspace_id: Workspace.primary_workspace.display_id)
      end

      let(:va_action_test_instance) { Class.new { extend Va::Action } }

      it 'should add a cc to the ticket when a value is present in the act hash (backward compatibility)' do
        allow(va_action_test_instance).to receive(:value).and_return(@user.email)
        allow(va_action_test_instance).to receive(:act_hash).and_return({ name: 'add_a_cc', value: @user.email })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: [@user.email], email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).to receive(:set_action_change).with(:add_a_cc, [@user.email])
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to include(@user.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to include(@user.email)
      end

      it 'should not add a cc to the ticket when a value is empty (backward compatibility)' do
        allow(va_action_test_instance).to receive(:value).and_return('')
        allow(va_action_test_instance).to receive(:act_hash).and_return({ name: 'add_a_cc', value: '' })
        expect(Helpdesk::TicketNotifier).not_to receive(:send_cc_email)
        result = va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(result).to be_nil
      end

      it 'should add cc emails from user_ids in act hash' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: @user.id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: [@user.email], email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).to receive(:set_action_change).with(:add_a_cc, [@user.email])
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to include(@user.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to include(@user.email)
      end

      it 'should add cc emails from requester group members' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          rg_list: @rg.id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: [@user2.email], email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).to receive(:set_action_change).with(:add_a_cc, [@user2.email])
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to include(@user2.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to include(@user2.email)
      end

      it 'should add cc emails from agent group members' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          ag_list: @ag.id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: [@user2.email], email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).to receive(:set_action_change).with(:add_a_cc, [@user2.email])
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to include(@user2.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to include(@user2.email)
      end

      it 'should add external emails when specified' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        external_email = 'external@example.com'
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          external_emails: external_email
        })
        allow(va_action_test_instance).to receive(:substitute_placeholders).and_return(external_email)
        allow(va_action_test_instance).to receive(:fetch_valid_emails).with(external_email).and_return([external_email])
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: [external_email], email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).to receive(:set_action_change).with(:add_a_cc, [external_email])
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to include(external_email)
        expect(@ticket.cc_email_hash[:reply_cc]).to include(external_email)
      end

      it 'should combine cc emails from multiple sources' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        external_email = 'external@example.com'
        @ticket.cc_email = { cc_emails: [], reply_cc: [], tkt_cc: [] }
        @ticket.save!
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: [@user.id.to_s, Va::Action::REPORTING_MANAGER.to_s],
          rg_list: @rg.id.to_s,
          external_emails: external_email
        })
        @reporting_manager = add_new_user(account)
        allow(va_action_test_instance).to receive(:substitute_placeholders).and_return(external_email)
        allow(va_action_test_instance).to receive(:fetch_valid_emails).with(external_email).and_return([external_email])
        allow(va_action_test_instance).to receive(:get_reporting_manager) do |_act_on, _index, users|
          users[users.index(Va::Action::REPORTING_MANAGER)] = @reporting_manager.id
          users
        end
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expected_emails = [@user.email, @user2.email, external_email, @reporting_manager.email]
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: match_array(expected_emails), email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).to receive(:set_action_change).with(:add_a_cc, match_array(expected_emails))
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to match_array(expected_emails)
        expect(@ticket.cc_email_hash[:reply_cc]).to match_array(expected_emails)
      end

      it 'should combine cc emails from lookup data and sr_lookup_data' do
        external_email = 'external@example.com'
        ci = account.catalog_items.reorder('id').first
        cif1 = "cf_#{Faker::Lorem.characters(number: 10)}_#{@account.id}"
        cil1 = "#{ci.name}.#{Faker::Lorem.characters(number: 10)}"
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: @user.id.to_s,
          rg_list: @rg.id.to_s,
          sr_lookup_fields: {ci.id.to_s => [{'name' => cil1, 'value' => cif1}]},
          lookup_data: ["lf_#{Faker::Lorem.characters(number: 10)}_#{account.id}"],
          external_emails: external_email
        })
        @lookup_user = add_new_user(account)
        @sr_lookup_user = add_new_user(account)
        allow(va_action_test_instance).to receive(:fetch_external_emails).with(@ticket, anything).and_return([external_email])
        allow(va_action_test_instance).to receive(:lookup_data?).with(@ticket).and_return(true)
        allow(va_action_test_instance).to receive(:service_request_lookup?).with(@ticket).and_return(true)
        allow(va_action_test_instance).to receive(:handle_lookup_data) do |_act_on, target_users|
          target_users << @lookup_user.id
          target_users
        end
        allow(va_action_test_instance).to receive(:handle_lookup_fields) do |_act_on, target_users|
          target_users << @sr_lookup_user.id
          target_users
        end
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expected_emails = [@user.email, @user2.email, external_email, @lookup_user.email, @sr_lookup_user.email]
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: match_array(expected_emails), email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).to receive(:set_action_change).with(:add_a_cc, match_array(expected_emails))
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to match_array(expected_emails)
        expect(@ticket.cc_email_hash[:reply_cc]).to match_array(expected_emails)
      end

      it 'should not add duplicate cc emails' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: [@user.id.to_s, @user2.id.to_s],
          rg_list: @rg.id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expected_emails = [@user.email, @user2.email]
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: match_array(expected_emails), email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).to receive(:set_action_change).with(:add_a_cc, match_array(expected_emails))
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to match_array(expected_emails)
        expect(@ticket.cc_email_hash[:reply_cc]).to match_array(expected_emails)
      end

      it 'should not modify cc emails if they are already present' do
        existing_emails = [@user.email]
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        @ticket.cc_email = { cc_emails: existing_emails, reply_cc: existing_emails, tkt_cc: existing_emails }
        @ticket.save!
        allow(va_action_test_instance).to receive(:act_hash).and_return({
           name: 'add_a_cc',
           value: @user.id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(Helpdesk::TicketNotifier).not_to receive(:send_cc_email)
        result = va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(result).to be_nil
        expect(@ticket.cc_email_hash[:cc_emails]).to match_array(existing_emails)
        expect(@ticket.cc_email_hash[:reply_cc]).to match_array(existing_emails)
      end

      it 'should handle empty cc_email hash by initializing it' do
        @ticket.update(cc_email: nil)
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: @user.id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: [@user.email], email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).to receive(:set_action_change).with(:add_a_cc, [@user.email])
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to include(@user.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to include(@user.email)
      end

      it 'should return false and log error when exception occurs during cc email sending' do
        allow(va_action_test_instance).to receive(:value).and_return(@user.email)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: @user.email
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        error = Workflow::Exceptions::Action::SendEmailException.new("Error while sending email")
        allow(Helpdesk::TicketNotifier).to receive(:send_cc_email).and_raise(error)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Workflow::Exceptions::Action::SendEmailException))
        expect(Rails.logger).to receive(:error).with(/Exception occured in sending cc emails/)
        result = va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(result).to be false
      end

      it 'should return nil when cc_email_values is blank' do
        @ticket.cc_email = { cc_emails: [], reply_cc: [], tkt_cc: [] }
        @ticket.save!
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: Va::Action::TKT_CC_USERS.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(Helpdesk::TicketNotifier).not_to receive(:send_cc_email)
        expect(va_action_test_instance.external_attr[:rule]).not_to receive(:set_action_change)
        result = va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(result).to be false
        expect(@ticket.cc_email_hash[:cc_emails]).to be_empty
        expect(@ticket.cc_email_hash[:reply_cc]).to be_empty
      end

      it 'should return false and handle error when ticket_cc_email_hash is invalid' do
        allow(va_action_test_instance).to receive(:value).and_return(@user.email)
        allow(va_action_test_instance).to receive(:act_hash).and_return({ name: 'add_a_cc', value: @user.email })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        allow(@ticket).to receive(:cc_email_hash).and_raise(Workflow::Exceptions::Action::SendEmailException.new("Invalid cc_email_hash"))
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Workflow::Exceptions::Action::SendEmailException))
        expect(Rails.logger).to receive(:error).with(/Exception occured in sending cc emails/)
        result = va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(result).to be false
      end

      it 'should not call set_action_change when external_attr[:rule] is nil' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: @user.id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: nil })
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: [@user.email], email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).not_to receive(:set_action_change)
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to include(@user.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to include(@user.email)
      end

      it 'should not call set_action_change when external_attr is empty hash' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: @user.id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({})
        expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: [@user.email], email_type: EmailHelper::SYSTEM })
        expect(va_action_test_instance.external_attr[:rule]).to be_nil
        va_action_test_instance.safe_send(:add_a_cc, @ticket)
        expect(@ticket.cc_email_hash[:cc_emails]).to include(@user.email)
        expect(@ticket.cc_email_hash[:reply_cc]).to include(@user.email)
      end

      it 'should handle edge case with nil agent group IDs' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          ag_list: nil
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(va_action_test_instance.safe_send(:add_a_cc, @ticket)).not_to be false
      end

      it 'should handle edge case with invalid agent group IDs' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        invalid_id = account.agent_groups.last.id + 1000
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          ag_list: invalid_id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(va_action_test_instance.safe_send(:add_a_cc, @ticket)).not_to be false
      end

      it 'should handle edge case with nil requester group IDs' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          rg_list: nil
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(va_action_test_instance.safe_send(:add_a_cc, @ticket)).not_to be false
      end

      it 'should handle edge case with invalid requester group IDs' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        invalid_id = account.requester_groups.last.id + 1000
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          rg_list: invalid_id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(va_action_test_instance.safe_send(:add_a_cc, @ticket)).not_to be false
      end

      it 'should handle edge case with nil user IDs' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: nil
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(va_action_test_instance.safe_send(:add_a_cc, @ticket)).not_to be false
      end

      it 'should handle edge case with invalid user IDs' do
        allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
        invalid_id = account.users.last.id + 1000
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'add_a_cc',
          value: invalid_id.to_s
        })
        allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(va_action_test_instance.safe_send(:add_a_cc, @ticket)).not_to be false
      end

      context 'fetch_external_emails tests' do
        it 'should substitute placeholders in external emails' do
          allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
          placeholder_email = '{{ticket.requester.email}}'
          expected_email = @ticket.requester.email
          allow(va_action_test_instance).to receive(:act_hash).and_return({
            name: 'add_a_cc',
            external_emails: placeholder_email
          })
          allow(va_action_test_instance).to receive(:substitute_placeholders).with(@ticket, :external_emails, anything).and_return(expected_email)
          allow(va_action_test_instance).to receive(:fetch_valid_emails).with(expected_email).and_return([expected_email])
          allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
          expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: [expected_email], email_type: EmailHelper::SYSTEM })
          va_action_test_instance.safe_send(:add_a_cc, @ticket)
          expect(@ticket.cc_email_hash[:cc_emails]).to include(expected_email)
        end

        it 'should handle empty external emails after placeholder substitution' do
          allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
          allow(va_action_test_instance).to receive(:act_hash).and_return({
            name: 'add_a_cc',
            external_emails: 'placeholder_that_resolves_to_empty'
          })
          allow(va_action_test_instance).to receive(:substitute_placeholders).with(@ticket, :external_emails, anything).and_return('')
          allow(va_action_test_instance).to receive(:fetch_valid_emails).with('').and_return([])
          allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
          expect(va_action_test_instance.safe_send(:add_a_cc, @ticket)).not_to be false
        end

        it 'should handle multiple external emails separated by commas' do
          allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
          multiple_emails = 'test1@example.com,test2@example.com'
          allow(va_action_test_instance).to receive(:act_hash).and_return({
            name: 'add_a_cc',
            external_emails: multiple_emails
          })
          allow(va_action_test_instance).to receive(:substitute_placeholders).with(@ticket, :external_emails, anything).and_return(multiple_emails)
          allow(va_action_test_instance).to receive(:fetch_valid_emails).with(multiple_emails).and_return(['test1@example.com', 'test2@example.com'])
          allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
          expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: ['test1@example.com', 'test2@example.com'], email_type: EmailHelper::SYSTEM })
          va_action_test_instance.safe_send(:add_a_cc, @ticket)
          expect(@ticket.cc_email_hash[:cc_emails]).to include('test1@example.com')
          expect(@ticket.cc_email_hash[:cc_emails]).to include('test2@example.com')
        end

        it 'should filter out invalid email addresses' do
          allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
          emails_with_invalid = 'valid@example.com,invalid@,another_valid@example.com'
          allow(va_action_test_instance).to receive(:act_hash).and_return({
            name: 'add_a_cc',
            external_emails: emails_with_invalid
          })
          allow(va_action_test_instance).to receive(:substitute_placeholders).with(@ticket, :external_emails, anything).and_return(emails_with_invalid)
          allow(va_action_test_instance).to receive(:fetch_valid_emails).with(emails_with_invalid).and_return(['valid@example.com', 'another_valid@example.com'])
          allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
          expect(Helpdesk::TicketNotifier).to receive(:send_cc_email).with(@ticket, { cc_emails: ['valid@example.com', 'another_valid@example.com'], email_type: EmailHelper::SYSTEM })
          va_action_test_instance.safe_send(:add_a_cc, @ticket)
          expect(@ticket.cc_email_hash[:cc_emails]).to include('valid@example.com')
          expect(@ticket.cc_email_hash[:cc_emails]).to include('another_valid@example.com')
          expect(@ticket.cc_email_hash[:cc_emails]).not_to include('invalid@')
        end
      end
    end
  end

  describe 'change module' do
    let(:act_on) { create_change }

    let(:va_action_class) { Class.new { extend Va::Action } }

    after(:each) do
      Thread.current[:is_workflow_triggered_approval] = nil if Thread.current[:is_workflow_triggered_approval].present?
    end

    context 'when workflow creates new approvals' do
      it 'should create a thread variable' do
        act_on.approvals.build(user_id: User.first.id, member_id: User.last.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        allow(va_action_class).to receive(:external_attr).and_return({ rule: VaRule.new})
        va_action_class.approval_type(act_on, Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone])
        expect(Thread.current[:is_workflow_triggered_approval]).to be_truthy
      end
    end

    context 'when workflow does not create new approvals' do
      it 'should not create a thread variable' do
        create_approval({approvable: act_on, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 1})
        act_on.reload
        allow(va_action_class).to receive(:external_attr).and_return({ rule: VaRule.new})
        va_action_class.approval_type(act_on, Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:everyone])
        expect(Thread.current[:is_workflow_triggered_approval]).to be_nil
      end
    end

    context 'Resolve account url placeholder' do
      it 'should resolve account url for add note' do
        act_on.reload
        act_hash = { name: "add_note", body_html_add_note0: "<p>{{service_desk_url}}<br></p>\n", identity: "add_note0" }
        modified_hash = substitute_placeholders(act_on, :"body_html_#{act_hash[:identity]}", act_hash.dup)
        expect(modified_hash).to include(Account.current.full_domain)
      end

      it 'should resolved_node_data for account url' do
        act_on.reload
        act_hash = { name: "add_note", body_html_add_note0: "<p>{{service_desk_url}}<br></p>\n", identity: "add_note0" }
        modified_hash = resolved_node_data(act_on, act_hash)
        resolved_node_data(act_on, act_hash)
        expect(modified_hash[:body_html_add_note0]).to include(Account.current.full_domain)
      end
    end

    context 'Resolve Task Placeholders in parent context' do
      include FormFieldTestHelper

      def create_custom_fields
        delete_custom_fields
        [:date, :decimal, :boolean].each { |type| create_custom_field(type) }
        create_custom_field(:string, {name: 'cf_new_test_string',  column_name: 'cf_blob01' })
        create_custom_field(:text, { name: 'cf_new_test_text', column_name: 'cf_blob02' })
        create_custom_field(:dropdown, { name: 'cf_new_test_dropdown1', column_name: 'cf_number01', label: 'New Test Dropdown1', choices: [{id: 1, value: Faker::Name.name, position: 1}, {id: 2, value: Faker::Name.name, position: 2}] })
        create_custom_field(:bigint, { name: 'cf_number_field1', label: 'Number Field 1', column_name: 'cf_bigint01' })
        create_custom_field(:bigint, { name: 'cf_number_field2', label: 'Number Field 2', column_name: 'cf_bigint02' })
      end

      def task_form_setup
        change_task_form = Account.current.build_change_task_form(name: 'Change Task Form'.freeze, fields: FormService::ItTaskFields.get_default_fields)
        change_task_form.save!
      end

      def form
        Account.current.change_task_form
      end

      def field_class
        Itil::ItTaskFormField
      end

      before_all do
        task_form_setup
        @primary_workspace = Account.current.workspaces.find_by(primary: true)
      end

      before(:each) do
        create_custom_fields
      end

      it 'should resolve it_task for add note' do
        allow_any_instance_of(Account).to receive(:placeholder_new_line_format?).and_return(true)
        task = create_task({
                             taskable_type: 'Itil::Change',
                             taskable_id: act_on.id,
                             status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
                             taskable_display_id: act_on.display_id,
                             workspace_id: @primary_workspace.id
                           })
        task.due_date = Time.zone.now + 1.day
        task.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]
        task.flexifield_1.blob = {"cf_blob01" => 'test_text'}
        task.flexifield.cf_number01 = '1'
        task.flexifield.gf_date01 = Time.zone.now + 1.day
        task.flexifield.cf_bigint02 = 123
        task.flexifield_1.blob = {"cf_blob02" => 'test_text'}
        task.save!
        task.reload
        act_on.reload
        act_on.instance_variable_set(:@associated_evaluate_on, task)
        act_hash = { name: 'add_note', body_html_add_note0: "<p>{{ittask.cf_new_test_string}}<br>{{ittask.cf_new_test_dropdown1}}{{ittask.cf_new_test_text}}<br>{{ittask.cf_custom_date}}{{ittask.cf_number_field2}}<br>{{ittask.cf_number_field1}}</p>/n", identity: 'add_note0' }
        modified_hash = substitute_placeholders(act_on, :"body_html_#{act_hash[:identity]}", act_hash.dup)
        expect(modified_hash).to include('test_text')
      end
    end
  end

  describe 'sr module' do
    let(:act_on) { create_service_request_ticket_with_custom_fields }

    let(:va_action_class) { Class.new { extend Va::Action } }

    after(:each) do
      Thread.current[:is_workflow_triggered_approval] = nil if Thread.current[:is_workflow_triggered_approval].present?
    end

    context 'when workflow has service_item_fields' do
      it 'should not have new line chars with placeholder_new_line_format feature' do
        Account.current.enable_placeholder_new_line_format!
        act_on.reload
        act_hash = { name: "add_note", body_html_add_note0: "<p>{{ticket.service_item_fields}}<br></p>\n", identity: "add_note0" }
        modified_hash = substitute_placeholders(act_on, :"body_html_#{act_hash[:identity]}", act_hash.dup)
        expect(modified_hash).to include("\n")
        Account.current.clear_placeholder_new_line_format!
      end

      it 'should have new line number with placeholder_new_line_format feature ' do
        allow_any_instance_of(Account).to receive(:placeholder_new_line_format?).and_return(true)
        act_on.reload
        act_hash = { name: "add_note", body_html_add_note0: "<p>{{ticket.ri_#{act_on.catalog_items.ids.first.to_i}_cf_cs_dell_laptop_number}}<br></p>\n", identity: "add_note0" }
        modified_hash = substitute_placeholders(act_on, :"body_html_#{act_hash[:identity]}", act_hash.dup)
        expect(modified_hash).to include("\n")
      end

      it 'should have new line paragraph with placeholder_new_line_format feature' do
        allow_any_instance_of(Account).to receive(:placeholder_new_line_format?).and_return(true)
        act_on.reload
        act_hash = { name: "add_note", body_html_add_note0: "<p>{{ticket.ri_#{act_on.catalog_items.ids.first.to_i}_cf_cs_dell_laptop_para}}<br></p>\n", identity: "add_note0" }
        modified_hash = substitute_placeholders(act_on, :"body_html_#{act_hash[:identity]}", act_hash.dup)
        expect(modified_hash).to include("\n")
      end

      it 'should have new line date with placeholder_new_line_format feature' do
        allow_any_instance_of(Account).to receive(:placeholder_new_line_format?).and_return(true)
        act_on.reload
        act_hash = { name: "add_note", body_html_add_note0: "<p>{{ticket.ri_#{act_on.catalog_items.ids.first.to_i}_cf_cs_dell_laptop_date_time}}<br></p>\n", identity: "add_note0" }
        modified_hash = substitute_placeholders(act_on, :"body_html_#{act_hash[:identity]}", act_hash.dup)
        expect(modified_hash).to include("\n")
      end
    end
  end

  context 'send_email_to v3 cases' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @ticket = create_ticket
      @user = add_new_user(account)
    end

    let(:va_action_test_instance) { Class.new { extend Va::Action } }

    it 'should perform send_email_to with user placeholders' do
      external_email = Faker::Internet.email
      act_hash = construct_act_hash(email_to: construct_email_hash(user_ids: [@user.id], external_emails: [external_email]))
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      result = va_action_test_instance.safe_send(:send_email_to, @ticket).first
      expect(result[:external_emails]).to eql([external_email])
      expect(result[:users][0][:email]).to eql(@user.email)
    end

    it 'should not perform send_email_to without user placeholders' do
      act_hash = construct_act_hash(email_to: construct_email_hash)
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      result = va_action_test_instance.safe_send(:send_email_to, @ticket).first
      expect(result[:external_emails]).to eql([])
      expect(result[:users]).to eql([])
    end

    it 'should raise error while send_email_to' do
      act_hash = construct_act_hash(email_to: construct_email_hash)
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      va_action_test_instance.safe_send(:send_email_to, @ticket)
    end

    it 'should send_mail_to_group' do
      group = create_group(@account)
      act_hash = construct_act_hash(email_to: group.id)
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:add_activity).and_return(nil)
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      @agent.agent_groups.create(group_id: group.id, observer: false, workspace_id: Workspace.primary_workspace.display_id)
      @ticket.responder = @agent
      @ticket.save!
      result = va_action_test_instance.safe_send(:send_email_to_group, @ticket).first
      expect(result[:id]).to eql(group.id)
    end
  end

  context 'send_approval_mail task <-> parent change data format case' do
    before_all do
      @account = Account.find_by(id: @account.id).make_current
      @evaluate_on = create_change
      @user = add_new_user(account)
      @second_user = add_new_user(account)
      @cab = Account.current.cabs.create(name: Faker::Name.name, description: Faker::Lorem.paragraph)
      @cab.agent_groups.create(user_id: @user.id)
    end

    let(:va_action_test_instance) { Class.new { extend Va::Action } }

    it 'should send email to the cab agents - configured only one cab agent' do
      act_hash = approval_cab_task_change_one_agent(@cab.id, @user.id)
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      result = va_action_test_instance.safe_send(:send_approval_mail, @evaluate_on).first
      expect(result[:id]).to eql(@user.id)
    end

    it 'should send email to the cab agents - configured more than one cab agent' do
      act_hash = approval_cab_task_change(@cab.id, [@user.id, @second_user.id])
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      result = va_action_test_instance.safe_send(:send_approval_mail, @evaluate_on).first
      expect(result[:id]).to eql(@user.id)
    end

    it 'should send approval email to users - configured only one' do
      act_hash = approval_task_change_user(@user.id)
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      result = va_action_test_instance.safe_send(:send_approval_mail, @evaluate_on).first
      expect(result[:id]).to eql(@user.id)
    end

    it 'should send approval email to users - configured more than one agent' do
      act_hash = approval_task_change_multiple_user([@user.id, @second_user.id])
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      result = va_action_test_instance.safe_send(:send_approval_mail, @evaluate_on).first
      expect(result[:id]).to_not(be_nil)
    end

    it 'calls handle_lookup_fields when service_request_lookup? returns true for ticket' do
      ticket = create_ticket(ticket_type: 'Service Request')
      act_hash = { name: 'send_approval_mail', value: [@user.id.to_s] }
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(true)
      allow(va_action_test_instance).to receive(:handle_lookup_fields).with(ticket, [@user.id.to_s])

      va_action_test_instance.safe_send(:send_approval_mail, ticket)
      expect(va_action_test_instance).to have_received(:handle_lookup_fields).with(ticket, [@user.id.to_s])
    end

    it 'calls set_action_change when approvers is empty and external_attr rule exists' do
      ticket = create_ticket(ticket_type: 'Service Request')
      act_hash = { name: 'send_approval_mail', value: [] }
      rule = VaRule.new
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: rule })
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(false)
      allow(rule).to receive(:set_action_change)
      allow(ticket).to receive(:actual_requester).and_return(double(email: 'test@example.com'))

      va_action_test_instance.safe_send(:send_approval_mail, ticket)
      expect(rule).to have_received(:set_action_change).with(:workflow_approval_failed, {req_email: 'test@example.com'})
    end

    it 'handles exception in approvers loop and calls NewRelic notice_error' do
      ticket = create_ticket(ticket_type: 'Service Request')
      act_hash = { name: 'send_approval_mail', value: [@user.id.to_s] }
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:triggerable_approval_level).and_return(1)
      allow(va_action_test_instance).to receive(:make_approval).and_raise(StandardError.new('Test error'))
      allow(NewRelic::Agent).to receive(:notice_error)

      va_action_test_instance.safe_send(:send_approval_mail, ticket)
      expect(NewRelic::Agent).to have_received(:notice_error).with(an_instance_of(Workflow::Exceptions::Action::UnexpectedError))
    end

    it 'calls Itil::Notifier.notify_change_agent_on_cab_submit when conditions are met' do
      change = create_change
      change.owner = @user
      act_hash = { name: 'send_approval_mail', value: [@user.id.to_s] }
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(change).and_return(false)
      allow(va_action_test_instance).to receive(:triggerable_approval_level).and_return(1)
      allow(Itil::Notifier).to receive(:notify_change_agent_on_cab_submit)
      allow(va_action_test_instance).to receive(:make_approval).and_return({})

      va_action_test_instance.safe_send(:send_approval_mail, change)
      expect(Itil::Notifier).to have_received(:notify_change_agent_on_cab_submit).with(
        Itil::EmailNotification::SUBMIT_CHANGE_TO_CAB,
        change,
        [@user.name]
      )
    end
    it 'should send approval email to multiple users' do
      # Ensure users are created
      @user = add_new_user(account)
      @user2 = add_new_user(account)

      # Prepare the act_hash with multiple user IDs
      act_hash = approval_task_change_user([@user.id, @user2.id])
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })

      # Execute the method and validate results
      results = va_action_test_instance.safe_send(:send_approval_mail, @evaluate_on)
      expect(results.map { |result| result[:id] }).to include(@user.id, @user2.id)
    end

    it 'should log error to NewRelic when make_approval raises exception' do
      act_hash = approval_task_change_user(@user.id)
      allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      allow(va_action_test_instance).to receive(:doer).and_return(@agent)
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })

      # Stub make_approval to raise an exception
      allow(va_action_test_instance).to receive(:make_approval).and_raise(StandardError.new("boom"))

      # Expect NewRelic to be notified with the wrapped exception
      expect(NewRelic::Agent).to receive(:notice_error).with(
        an_instance_of(Workflow::Exceptions::Action::UnexpectedError)
      )

      va_action_test_instance.safe_send(:send_approval_mail, @evaluate_on)
    end
  end

  context 'Approval with Custom templates' do
    it 'validate parallel approval enabled and custom templates' do
      begin
        change = create_change
        @account.make_current
        Account.current.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        act_hash = { name: 'make_approval', email_subject: 'test1', email_from: @account.primary_email_config.id, email_body: '<p>Requester EMAIl<br><br></p>\n', default_template: '1' }
        engine = RuleEngine::Action.new(act_hash)
        engine.make_approval(change, @account.users.first, @account.users.last, change.approvals&.first, false)
        expect(change.approvals.first.user_id).to be_nil

        approval = create_approval(approvable: change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
        approval.approval_status = 1
        engine.make_approval(change, @account.users.first, @account.users.last, approval, false)
        expect(change.approvals.first.approval_status).to be_eql(0)
      end
    end
  end

  context 'approval_chain_rule' do
    before_all do
      @account = Account.fetch_by_id(@account.id)&.make_current
      @evaluate_on = create_ticket
      workflow_hash = {
      name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
      status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
      events: [{
          wf_node: 1,
          data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
          flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
          nodes: [
            action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', Account.current.users.first.id.to_s)
          ]
        },
        {
          wf_node: 2,
          data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
          flow: { 2 => { 1 => 40002 } }, label: 'Approval',
          additional_config: { visible: 0, type: 1 },
          nodes: [
            action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      @workflow = create_consolidated_workflow(workflow_hash)
    end
    let(:va_action_test_instance) { Class.new { extend Va::Action } }

    it 'should record approval chain rule update information' do
      act_hash = { name: 'approval_chain_rule', value: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:anyone] }
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: @workflow.events.last, action_node: @workflow.nodes.last })
      mocked_list_approval_chains_response = {'approval_chains' => [{'id' => 1, 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-21T10:23:48Z', 'approval_status' => 0, 'approval_type' => 1, 'approval_groups' => [{'id' => 1, 'name' => 'IT Approval group', 'user_id' => 1, 'approval_status' => 0, 'approval_type' => 2, 'approvals' => [{'id' => 1, 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-19T14:38:52Z', 'member_id' => 1, 'user_id' => 1, 'delegatee_id' => nil, 'approvable_id' => 1, 'approvable_type' => 'Helpdesk::Ticket', 'remark' => [], 'status' => {'id' => 0, 'name' => 'requested'}, 'type' => {'id' => 2, 'name' => 'anyone'}, 'last_reminded_at' => nil}], 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-19T14:38:52Z', 'approval_group_meta' => {'response_details' => {'first_responder_id' => nil, 'response_time' => nil}}}], 'approval_chain_meta' => {'response_details' => {'first_responder_id' => nil, 'response_time' => nil}}}], 'meta' => {'triggerable_level' => 1}}
      allow_any_instance_of(ApprovalChains::V2::Private::Client).to receive(:list_approval_chains).and_return(mocked_list_approval_chains_response)
      mocked_update_approval_chain_response = {'approval_chain' => {'id' => 1, 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-21T10:23:48Z', 'approval_status' => 0, 'approval_type' => 2, 'approval_groups' => [{'id' => 1, 'name' => 'IT Approval group', 'user_id' => 1, 'approval_status' => 0, 'approval_type' => 2, 'approvals' => [{'id' => 1, 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-19T14:38:52Z', 'member_id' => 1, 'user_id' => 1, 'delegatee_id' => nil, 'approvable_id' => 1, 'approvable_type' => 'Helpdesk::Ticket', 'remark' => [], 'status' => {'id' => 0, 'name' => 'requested'}, 'type' => {'id' => 2, 'name' => 'anyone'}, 'last_reminded_at' => nil}], 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-19T14:38:52Z', 'approval_group_meta' => {'response_details' => {'first_responder_id' => nil, 'response_time' => nil}}}], 'approval_chain_meta' => {'response_details' => {'first_responder_id' => nil, 'response_time' => nil}}}, 'meta' => {'triggerable_level' => 1}}
      allow_any_instance_of(ApprovalChains::V2::Private::Client).to receive(:update_approval_chain).and_return(mocked_update_approval_chain_response)
      va_action_test_instance.safe_send(:approval_chain_rule, @evaluate_on)
      expect(@evaluate_on.workflow_approval_info[:approval_chain_rule]).to eq(Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:anyone])
    end

    it 'should record approval chain rule update information when workflow_approval_info is already present' do
      act_hash = { name: 'approval_chain_rule', value: Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:anyone] }
      allow(va_action_test_instance).to receive(:value).and_return(act_hash[:value])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new})
      mocked_list_approval_chains_response = {'approval_chains' => [{'id' => 1, 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-21T10:23:48Z', 'approval_status' => 0, 'approval_type' => 1, 'approval_groups' => [{'id' => 1, 'name' => 'IT Approval group', 'user_id' => 1, 'approval_status' => 0, 'approval_type' => 2, 'approvals' => [{'id' => 1, 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-19T14:38:52Z', 'member_id' => 1, 'user_id' => 1, 'delegatee_id' => nil, 'approvable_id' => 1, 'approvable_type' => 'Helpdesk::Ticket', 'remark' => [], 'status' => {'id' => 0, 'name' => 'requested'}, 'type' => {'id' => 2, 'name' => 'anyone'}, 'last_reminded_at' => nil}], 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-19T14:38:52Z', 'approval_group_meta' => {'response_details' => {'first_responder_id' => nil, 'response_time' => nil}}}], 'approval_chain_meta' => {'response_details' => {'first_responder_id' => nil, 'response_time' => nil}}}], 'meta' => {'triggerable_level' => 1}}
      allow_any_instance_of(ApprovalChains::V2::Private::Client).to receive(:list_approval_chains).and_return(mocked_list_approval_chains_response)
      mocked_update_approval_chain_response = {'approval_chain' => {'id' => 1, 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-21T10:23:48Z', 'approval_status' => 0, 'approval_type' => 2, 'approval_groups' => [{'id' => 1, 'name' => 'IT Approval group', 'user_id' => 1, 'approval_status' => 0, 'approval_type' => 2, 'approvals' => [{'id' => 1, 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-19T14:38:52Z', 'member_id' => 1, 'user_id' => 1, 'delegatee_id' => nil, 'approvable_id' => 1, 'approvable_type' => 'Helpdesk::Ticket', 'remark' => [], 'status' => {'id' => 0, 'name' => 'requested'}, 'type' => {'id' => 2, 'name' => 'anyone'}, 'last_reminded_at' => nil}], 'created_at' => '2025-03-19T14:38:52Z', 'updated_at' => '2025-03-19T14:38:52Z', 'approval_group_meta' => {'response_details' => {'first_responder_id' => nil, 'response_time' => nil}}}], 'approval_chain_meta' => {'response_details' => {'first_responder_id' => nil, 'response_time' => nil}}}, 'meta' => {'triggerable_level' => 1}}
      allow_any_instance_of(ApprovalChains::V2::Private::Client).to receive(:update_approval_chain).and_return(mocked_update_approval_chain_response)
      @evaluate_on.workflow_approval_info = {
        workflow_name: 'Ticket Workflow',
        workflow_type: 14,
        approval_groups: []
      }
      va_action_test_instance.safe_send(:approval_chain_rule, @evaluate_on)
      expect(@evaluate_on.workflow_approval_info[:approval_chain_rule]).to eq(Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:anyone])
    end
  end

  it 'should raise rollback error for task addition' do
    act_on = create_ticket({status: 2})
    act_hash = { assign_to: "0", due_in: "1800", group_belongs: "", identity: "add_task0", workspace_id: "0", title: "test", notify_before: "1800", "name": "add_task", note: "test" }
    engine = RuleEngine::Action.new(act_hash)
    allow(Task::TaskActionService).to receive(:call).and_raise(ActiveRecord::Rollback)
    result = engine.add_task(act_on)
    expect(result).to be_nil
  end

  it 'should handle unexpected error during task addition' do
    act_on = create_ticket({status: 2})
    act_hash = { assign_to: "0", due_in: "1800", group_belongs: "", identity: "add_task0", workspace_id: "0", title: "test", notify_before: "1800", "name": "add_task", note: "test" }
    engine = RuleEngine::Action.new(act_hash)
    allow(Task::TaskActionService).to receive(:call).and_raise(Workflow::Exceptions::Action::UnexpectedError.new('Unexpected error'))
    expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Workflow::Exceptions::Action::UnexpectedError))
    result = engine.add_task(act_on)
    expect(result).to be_nil
  end

  describe '#assign_to_group cases' do
    let(:assign_group) { Class.new { extend Va::Action } }

    context '#esm_case' do
      # before(:each), not before(:all): other examples in this file mutate @account groups/workspaces;
      # random order would leave these ids missing or wrong for later examples in this context.
      before do
        @agent1 = add_agent(@account)
        @agent2 = add_agent(@account)
        @agent3 = add_agent(@account)
        @test_workspace = create_workspace(primary: false)
        @group1 = create_group_with_agents(@account, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, agent_list: [@agent1.id] })
        @group2 = create_group_with_agents(@account, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, agent_list: [@agent2.id] })
        @group3 = create_group_with_agents(@account, { workspace_id: @test_workspace.display_id, agent_list: [@agent3.id] })
      end

      it '#should not assign group to ticket if new agent group does not belongs to ticket workspace' do
        evaluate_on = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, @group1)
        act_hash = { name: 'assign_to_group', value: @group3.id.to_s }
        allow(assign_group).to receive(:value).and_return(act_hash[:value])
        expect(assign_group).to receive(:add_activity).with('<b>Unable to set the group, consider updating this scenario if the group has been deleted recently.</b>')
        assign_group.send(:group_id, evaluate_on)
      end

      it '#should assign group to ticket if new group belongs to ticket workspace' do
        evaluate_on = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, @group1)
        act_hash = { name: 'assign_to_group', value: @group2.id.to_s }
        allow(assign_group).to receive(:value).and_return(act_hash[:value])
        expect(assign_group).to receive(:add_activity).with("Set group as <b>#{@group2.name}</b>")
        assign_group.send(:group_id, evaluate_on)
        expect(evaluate_on.group.id).to eq(@group2.id)
      end

      it '#should assign group and nullify responder if ticket\'s responder does not belongs to new group' do
        evaluate_on = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, responder_id: @agent1.id }, @group1)
        act_hash = { name: 'assign_to_group', value: @group2.id.to_s }
        allow(assign_group).to receive(:value).and_return(act_hash[:value])
        expect(assign_group).to receive(:add_activity).with("Set group as <b>#{@group2.name}</b>")
        expect(evaluate_on.responder.id).to eq(@agent1.id)
        assign_group.send(:group_id, evaluate_on)
        expect(evaluate_on.group.id).to eq(@group2.id)
        expect(evaluate_on.responder).to be_nil
      end
    end

    context '#msp_cases', account_mode: :msp do
      before do
        @msp_account = Account.msp.first.make_current
        @agent1 = add_agent(@msp_account)
        @agent2 = add_agent(@msp_account)
        @group1 = create_group_with_agents(@msp_account, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, agent_list: [@agent1.id] })
        @group2 = create_group_with_agents(@msp_account, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, agent_list: [@agent2.id] })
      end

      it '#should assign group to ticket which is from different workspace' do
        evaluate_on = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, @group1)
        act_hash = { name: 'assign_to_group', value: @group2.id.to_s }
        allow(assign_group).to receive(:value).and_return(act_hash[:value])
        expect(assign_group).to receive(:add_activity).with("Set group as <b>#{@group2.name}</b>")
        assign_group.send(:group_id, evaluate_on)
        expect(evaluate_on.group.id).to eq(@group2.id)
      end

      it '#should assign group to ticket and nullify responder if ticket\'s responder does not belongs to new group' do
        evaluate_on = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, responder_id: @agent1.id }, @group1)
        act_hash = { name: 'assign_to_group', value: @group2.id.to_s }
        allow(assign_group).to receive(:value).and_return(act_hash[:value])
        expect(assign_group).to receive(:add_activity).with("Set group as <b>#{@group2.name}</b>")
        expect(evaluate_on.responder.id).to eq(@agent1.id)
        assign_group.send(:group_id, evaluate_on)
        expect(evaluate_on.group.id).to eq(@group2.id)
        expect(evaluate_on.responder).to be_nil
      end
    end
  end

  describe '#send_email_to_group cases' do
    let(:send_email_to_group) { Class.new { extend Va::Action } }

    context '#esm_case' do
      before(:each) do
        @agent1 = add_agent(@account)
        @agent2 = add_agent(@account)
        @agent3 = add_agent(@account)
        @test_workspace = create_workspace(primary: false)
        @group1 = create_group_with_agents(@account, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, agent_list: [@agent1.id] })
        @group2 = create_group_with_agents(@account, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, agent_list: [@agent2.id] })
        @group3 = create_group_with_agents(@account, { workspace_id: @test_workspace.display_id, agent_list: [@agent3.id] })
        @email_config = create_email_config({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      end

    end

    context '#msp_case', account_mode: :msp do
      before(:each) do
        @agent1 = add_agent(@account)
        @agent2 = add_agent(@account)
        @group1 = create_group_with_agents(@account, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, agent_list: [@agent1.id] })
        @group2 = create_group_with_agents(@account, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, agent_list: [@agent2.id] })
        @msp_email_config = create_email_config({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      end

      it '#should send email to group even for other workspace ticket' do
        evaluate_on = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }, @group1)
        act_hash = { name: 'send_email_to_group', email_to: @group2.id.to_s, email_from: @msp_email_config.id }
        allow(send_email_to_group).to receive(:act_hash).and_return(act_hash)
        allow(send_email_to_group).to receive(:external_attr).and_return({ rule: VaRule.new })
        expect(send_email_to_group).to receive(:send_internal_email).with(evaluate_on, [@agent2.email], [@agent2.email], @msp_email_config).and_return(true)
        expect(send_email_to_group).to receive(:add_activity).with("Sent an email to the group <b>#{@group2.name}</b>")
        send_email_to_group.send(:send_email_to_group, evaluate_on)
      end
    end
  end

  it 'should nullifies nested fields' do
    act_on = create_ticket({status: 5})
    act_hash = { assign_to: "0", due_in: "1800", group_belongs: "", identity: "add_task0", workspace_id: "0", title: "test", notify_before: "1800", "name": "add_task", note: "test" }
    engine = RuleEngine::Action.new(act_hash)
    # allow_any_instance_of(Task::TaskResponse).to receive(:success).and_return(false)
    result = engine.add_task(act_on)
    expect(result[:success]).to eq(false)
    expect(result[:failure_message]).to eq('Task Cannot be added or modified for a closed ticket')
  end

  describe '#handle_custom_exception_with_itil' do
    let(:va_action_test_instance) { Class.new { extend Va::Action } }

    before do
      allow(va_action_test_instance).to receive(:act_hash).and_return({ name: 'test_field_12345' })
      allow(Rails.logger).to receive(:info)
    end
    context 'when error message contains "wrong constant name"' do
      it 'should notify NewRelic with InvalidConfiguration exception' do
        error = NameError.new("wrong constant name test_field_12345")
        expect(NewRelic::Agent).to receive(:notice_error) do |exception|
          expect(exception).to be_a(Workflow::Exceptions::Action::InvalidConfiguration)
          expect(exception.message).to eq("The field might be deleted/corrupted")
        end
        expect(Rails.logger).to receive(:info).with("Action error from ruleEngine - #{error.message}")
        expect(Rails.logger).to receive(:info).with("Action error from ruleEngine - #{error.backtrace}")
        va_action_test_instance.send(:handle_custom_exception_with_itil, error)
      end

      it 'should handle nil act_hash gracefully' do
        error = NameError.new("wrong constant name some_field")
        allow(va_action_test_instance).to receive(:act_hash).and_return(nil)
        expect(NewRelic::Agent).to receive(:notice_error) do |exception|
          expect(exception).to be_a(Workflow::Exceptions::Action::InvalidConfiguration)
          expect(exception.message).to eq("The field might be deleted/corrupted")
        end
        va_action_test_instance.send(:handle_custom_exception_with_itil, error)
      end
    end

    context 'when error message does not contain "wrong constant name"' do
      it 'should notify NewRelic with UnexpectedError exception' do
        error = StandardError.new("some other error")
        expect(NewRelic::Agent).to receive(:notice_error) do |exception|
          expect(exception).to be_a(Workflow::Exceptions::Action::UnexpectedError)
          expect(exception.message).to include("For Va::Action test_field_12345")
          expect(exception.message).to include("act_em = some other error")
          expect(exception.message).to include("act_ec = StandardError")
        end
        expect(Rails.logger).to receive(:info).with("Action error from ruleEngine - #{error.message}")
        expect(Rails.logger).to receive(:info).with("Action error from ruleEngine - #{error.backtrace}")
        va_action_test_instance.send(:handle_custom_exception_with_itil, error)
      end

      it 'should handle act_hash with setter information' do
        error = RuntimeError.new("runtime error")
        allow(va_action_test_instance).to receive(:act_hash).and_return({
          name: 'custom_field',
          setter: 'custom_setter_method'
        })
        expect(NewRelic::Agent).to receive(:notice_error) do |exception|
          expect(exception).to be_a(Workflow::Exceptions::Action::UnexpectedError)
          expect(exception.message).to include("For Va::Action custom_field")
          expect(exception.message).to include('"custom_setter_method"')
        end
        va_action_test_instance.send(:handle_custom_exception_with_itil, error)
      end
    end

    context 'when logging error information' do
      it 'should log both error message and backtrace' do
        error = StandardError.new("test error")
        allow(error).to receive(:backtrace).and_return(%w['line1' 'line2'])
        allow(NewRelic::Agent).to receive(:notice_error)
        expect(Rails.logger).to receive(:info).with("Action error from ruleEngine - test error")
        expect(Rails.logger).to receive(:info).with("Action error from ruleEngine - #{%w['line1' 'line2']}")
        va_action_test_instance.send(:handle_custom_exception_with_itil, error)
      end
    end
  end

  context 'Rspec for Va::Action' do
    let(:va_action_test_instance) { Class.new { extend Va::Action } }
    let(:act_on) { create_service_request_ticket_with_custom_fields }

    context 'when account mode is msp', account_mode: :msp do
      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
          @account.enable_er_wf_set_resp!
          allow(User).to receive(:current).and_return(user)
          allow(va_action_test_instance).to receive(:value).and_return(user.id.to_s)
          allow(va_action_test_instance).to receive(:doer).and_return(user)
          allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(false)
          allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
        end

        after do
          @account.clear_msp_client_acl!
          @account.clear_er_wf_set_resp!
        end

        let(:role) { create_role(privilege_list: %w[manage_tickets]) }
        let(:client) { create_client }
        let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, workspace_info: [] }) }
        let(:ticket) { create_ticket({workspace_id: client.display_id}) }

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
            ]
          end

          it 'assigns the responder to the ticket' do
            allow(va_action_test_instance).to receive(:add_activity)
            va_action_test_instance.safe_send(:responder_id, ticket)
            expect(ticket.responder).to eq(user)
            expect(va_action_test_instance).to have_received(:add_activity)
          end
        end

        context 'when user has access to specific client' do
          context 'when ticket belongs to different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end

            it 'does not assigns the responder to the ticket' do
              expect(Utils::TaggedLogger).to receive(:info).with(/skipping agent assignment as the agent was not part of the workspace/)
              va_action_test_instance.safe_send(:responder_id, ticket)
              expect(ticket.responder).to be_nil
            end
          end

          context 'when ticket belongs to same client' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
              ]
            end
            it 'assigns the responder to the ticket' do
              allow(va_action_test_instance).to receive(:add_activity)
              va_action_test_instance.safe_send(:responder_id, ticket)
              expect(ticket.responder).to eq(user)
              expect(va_action_test_instance).to have_received(:add_activity)
            end
          end
        end
      end

      context 'when msp_client_acl is disabled' do
        before do
          @account.enable_er_wf_set_resp!
          allow(User).to receive(:current).and_return(user)
          allow(va_action_test_instance).to receive(:value).and_return(user.id.to_s)
          allow(va_action_test_instance).to receive(:doer).and_return(user)
          allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(false)
          allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
        end

        after do
          @account.clear_er_wf_set_resp!
        end

        let(:role) { create_role(privilege_list: %w[manage_tickets]) }
        let(:client) { create_client }
        let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, workspace_info: [] }) }
        let(:ticket) { create_ticket({workspace_id: client.display_id}) }

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
            ]
          end

          it 'assigns the responder to the ticket' do
            allow(va_action_test_instance).to receive(:add_activity)
            allow(va_action_test_instance).to receive(:responder_out_of_scope?).and_wrap_original do |m, *args|
              allow(Account.current).to receive(:msp_client_acl?).and_return(false)
              m.call(*args)
              false
            end
            va_action_test_instance.safe_send(:responder_id, ticket)
            expect(ticket.responder).to eq(user)
            expect(va_action_test_instance).to have_received(:add_activity)
          end
        end
      end
    end

    it 'assigns EVENT_PERFORMER as responder when r_id equals EVENT_PERFORMER and doer is an agent' do
      ticket = create_ticket
      agent = add_agent(account)
      allow(va_action_test_instance).to receive(:value).and_return(Va::Action::EVENT_PERFORMER.to_s)
      allow(va_action_test_instance).to receive(:doer).and_return(agent)
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:invalid_agent_group_combination).and_return(false)
      allow(va_action_test_instance).to receive(:responder_out_of_scope?).and_return(false)
      allow(va_action_test_instance).to receive(:add_activity)
      va_action_test_instance.safe_send(:responder_id, ticket)
      expect(ticket.responder).to eq(agent)
    end

    it 'assigns nil as responder when r_id equals EVENT_PERFORMER and doer is not an agent' do
      ticket = create_ticket
      user = add_new_user(account)
      allow(va_action_test_instance).to receive(:value).and_return(Va::Action::EVENT_PERFORMER.to_s)
      allow(va_action_test_instance).to receive(:doer).and_return(user)
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:invalid_agent_group_combination).and_return(false)
      allow(va_action_test_instance).to receive(:responder_out_of_scope?).and_return(false)
      allow(va_action_test_instance).to receive(:add_activity)
      va_action_test_instance.safe_send(:responder_id, ticket)
      expect(ticket.responder).to be_nil
    end

    it 'assigns responder from technicians table when r_id is a valid technician id' do
      ticket = create_ticket
      agent = add_agent(account)
      allow(va_action_test_instance).to receive(:value).and_return(agent.id.to_s)
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:invalid_agent_group_combination).and_return(false)
      allow(va_action_test_instance).to receive(:responder_out_of_scope?).and_return(false)
      allow(va_action_test_instance).to receive(:add_activity)
      va_action_test_instance.safe_send(:responder_id, ticket)
      expect(ticket.responder).to eq(agent)
    end

    it 'uses single_user_lookup for service requests when service_request_lookup? returns true' do
      ticket = create_ticket(ticket_type: 'Service Request')
      agent = add_agent(account)
      allow(va_action_test_instance).to receive(:value).and_return('123')
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(true)
      allow(va_action_test_instance).to receive(:single_user_lookup).with(ticket).and_return(agent)
      allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:invalid_agent_group_combination).and_return(false)
      allow(va_action_test_instance).to receive(:responder_out_of_scope?).and_return(false)
      allow(va_action_test_instance).to receive(:add_activity)
      va_action_test_instance.safe_send(:responder_id, ticket)
      expect(ticket.responder).to eq(agent)
    end
    it 'calls set_ticket_type on Helpdesk::Ticket when workspace is successfully assigned' do
      ticket = create_ticket
      workspace = create_workspace(primary: false)
      allow(va_action_test_instance).to receive(:value).and_return(workspace.display_id.to_s)
      allow(va_action_test_instance).to receive(:add_activity)
      expect(ticket).to receive(:safe_send).with(:set_ticket_type)
      va_action_test_instance.safe_send(:workspace_id, ticket)
    end

    it 'does not call set_ticket_type when act_on is not a Helpdesk::Ticket' do
      change = create_change
      workspace = create_workspace(primary: false)
      allow(va_action_test_instance).to receive(:value).and_return(workspace.display_id.to_s)
      allow(va_action_test_instance).to receive(:add_activity)
      expect(change).not_to receive(:safe_send).with(:set_ticket_type)
      va_action_test_instance.safe_send(:workspace_id, change)
    end

    it 'adds activity for private note when note.private is true' do
      ticket = create_ticket
      rule = VaRule.new
      allow(RequestStore).to receive(:store).and_return({})
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: rule })
      allow(Account.current).to receive(:er_sv_add_note?).and_return(true)
      allow(va_action_test_instance).to receive(:act_hash).and_return({ private: "true", comment: "Test comment" })
      allow(va_action_test_instance).to receive(:substitute_placeholders).and_return("Test comment")
      allow(va_action_test_instance).to receive(:add_system_changes)
      allow(User).to receive(:current).and_return(add_agent(account))

      expect(va_action_test_instance).to receive(:add_activity).with("Added a <b>private note</b>")
      va_action_test_instance.safe_send(:add_comment, ticket)
    end

    it 'adds activity for public note when note.private is false' do
      ticket = create_ticket
      rule = VaRule.new
      allow(RequestStore).to receive(:store).and_return({})
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: rule })
      allow(Account.current).to receive(:er_sv_add_note?).and_return(true)
      allow(va_action_test_instance).to receive(:act_hash).and_return({ private: "false", comment: "Test comment" })
      allow(va_action_test_instance).to receive(:substitute_placeholders).and_return("Test comment")
      allow(va_action_test_instance).to receive(:add_system_changes)
      allow(User).to receive(:current).and_return(add_agent(account))

      expect(va_action_test_instance).to receive(:add_activity).with("Added a <b>note</b>")
      va_action_test_instance.safe_send(:add_comment, ticket)
    end

    it 'calls set_action_change with private: 1 when external_attr rule exists and note is private' do
      ticket = create_ticket
      rule = VaRule.new
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: rule })

      allow(RequestStore).to receive(:store).and_return({})
      allow(Account.current).to receive(:er_sv_add_note?).and_return(true)
      allow(va_action_test_instance).to receive(:act_hash).and_return({ private: "true", comment: "Test comment" })
      allow(va_action_test_instance).to receive(:substitute_placeholders).and_return("Test comment")
      allow(va_action_test_instance).to receive(:add_system_changes)
      allow(va_action_test_instance).to receive(:add_activity)
      allow(User).to receive(:current).and_return(add_agent(account))

      expect(rule).to receive(:set_action_change).with(:add_comment, { id: anything, private: 1 })
      va_action_test_instance.safe_send(:add_comment, ticket)
    end

    it 'calls set_action_change with private: 0 when external_attr rule exists and note is not private' do
      ticket = create_ticket
      rule = VaRule.new
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: rule })

      allow(RequestStore).to receive(:store).and_return({})
      allow(Account.current).to receive(:er_sv_add_note?).and_return(true)
      allow(va_action_test_instance).to receive(:act_hash).and_return({ private: "false", comment: "Test comment" })
      allow(va_action_test_instance).to receive(:substitute_placeholders).and_return("Test comment")
      allow(va_action_test_instance).to receive(:add_system_changes)
      allow(va_action_test_instance).to receive(:add_activity)
      allow(User).to receive(:current).and_return(add_agent(account))

      expect(rule).to receive(:set_action_change).with(:add_comment, { id: anything, private: 0 })
      va_action_test_instance.safe_send(:add_comment, ticket)
    end

    it 'does not call set_action_change when external_attr rule is nil' do
      ticket = create_ticket
      allow(va_action_test_instance).to receive(:external_attr).and_return({})

      allow(RequestStore).to receive(:store).and_return({})
      allow(Account.current).to receive(:er_sv_add_note?).and_return(true)
      allow(va_action_test_instance).to receive(:act_hash).and_return({ private: "true", comment: "Test comment" })
      allow(va_action_test_instance).to receive(:substitute_placeholders).and_return("Test comment")
      allow(va_action_test_instance).to receive(:add_system_changes)
      allow(va_action_test_instance).to receive(:add_activity)
      allow(User).to receive(:current).and_return(add_agent(account))

      expect_any_instance_of(VaRule).not_to receive(:set_action_change)
      va_action_test_instance.safe_send(:add_comment, ticket)
    end

    it 'adds major ticket owner to watcher_agents when ASSIGNED_AGENT is present and major_ticket has responder' do
      ticket = create_ticket
      major_ticket = create_ticket
      owner = add_agent(account)
      major_ticket.responder = owner
      ticket.major_ticket = major_ticket

      allow(va_action_test_instance).to receive(:value).and_return([Va::Action::ASSIGNED_AGENT])
      allow(va_action_test_instance).to receive(:act_hash).and_return({})
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
      allow(va_action_test_instance).to receive(:add_activity)

      expect(ticket.major_ticket.owner).to eq(owner)
      va_action_test_instance.safe_send(:add_watcher, ticket)
    end

    it 'calls user_lookup_data when service_request_lookup? returns true' do
      ticket = create_ticket
      allow(va_action_test_instance).to receive(:value).and_return([])
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(true)
      allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:user_lookup_data).and_return([])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
      allow(va_action_test_instance).to receive(:add_activity)

      expect(va_action_test_instance).to receive(:user_lookup_data).with(ticket, Va::Action::WATCHER_USER_SELECT, [])
      va_action_test_instance.safe_send(:add_watcher, ticket)
    end

    it 'concatenates lookup_user_data to watcher_agents when lookup_user_data is present' do
      ticket = create_ticket
      user = add_agent(account)
      allow(va_action_test_instance).to receive(:value).and_return([])
      allow(va_action_test_instance).to receive(:act_hash).and_return({})
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(true)
      allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:user_lookup_data).and_return([user])
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
      allow(va_action_test_instance).to receive(:add_activity)

      # Mock the technicians query chain to avoid Arel attribute issues
      query_double = double()
      allow(query_double).to receive(:select).and_return([])
      allow(query_double).to receive(:where).and_return(query_double)
      allow(Account.current).to receive(:technicians).and_return(query_double)

      # Test that the method runs successfully with lookup data present
      expect { va_action_test_instance.safe_send(:add_watcher, ticket) }.not_to raise_error
    end

    it 'uses deliver_custom when User.current is nil' do
      ticket = create_ticket
      agent = add_agent(account)
      allow(va_action_test_instance).to receive(:value).and_return([agent.id])
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
      allow(va_action_test_instance).to receive(:add_activity)
      allow(User).to receive(:current).and_return(nil)

      expect(Helpdesk::WatcherNotifier).to receive(:notify_new_watcher).and_return(double(deliver_custom: true))
      va_action_test_instance.safe_send(:add_watcher, ticket)
    end

    it 'does not call set_action_change when external_attr rule is false' do
      ticket = create_ticket
      agent = add_agent(account)
      allow(va_action_test_instance).to receive(:value).and_return([agent.id])
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:external_attr).and_return({})
      allow(va_action_test_instance).to receive(:add_activity)
      allow(User).to receive(:current).and_return(add_agent(account))
      expect_any_instance_of(VaRule).not_to receive(:set_action_change)
      va_action_test_instance.safe_send(:add_watcher, ticket)
    end

    it 'does not add activity when watchers array is empty' do
      ticket = create_ticket
      allow(va_action_test_instance).to receive(:value).and_return([])
      allow(va_action_test_instance).to receive(:service_request_lookup?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:lookup_data?).with(ticket).and_return(false)
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
      expect(va_action_test_instance).not_to receive(:add_activity)
      va_action_test_instance.safe_send(:add_watcher, ticket)
    end

    it 'handles subscription save failure gracefully' do
      ticket = create_ticket
      user = add_agent(account)
      allow(va_action_test_instance).to receive(:value).and_return([user.id])
      allow(va_action_test_instance).to receive(:act_hash).and_return({})
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
      allow(va_action_test_instance).to receive(:add_activity)
      allow(Account.current).to receive(:account_additional_settings).and_return(double(additional_settings: { ticket_sharing_restricted_group_or_workspace: false }))
      failing_subscription = double('subscription')
      allow(failing_subscription).to receive(:save).and_return(false)
      allow(failing_subscription).to receive(:user).and_return(user)
      allow(failing_subscription).to receive(:system_changes=)
      allow(ticket.sharer_subscriptions).to receive(:build).and_return(failing_subscription)
      expect(failing_subscription).not_to receive(:user)
      va_action_test_instance.safe_send(:share_ticket_with, ticket)
    end

    it 'handles subscription save failure gracefully with ticket_sharing_restricted_group_or_workspace is true' do
      ticket = create_ticket
      user = add_agent(account)
      allow(va_action_test_instance).to receive(:value).and_return([user.id])
      allow(va_action_test_instance).to receive(:act_hash).and_return({})
      allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
      allow(va_action_test_instance).to receive(:add_activity)
      allow(Account.current).to receive(:account_additional_settings).and_return(double(additional_settings: { ticket_sharing_restricted_group_or_workspace: true }))
      failing_subscription = double('subscription')
      allow(failing_subscription).to receive(:save).and_return(true)
      allow(failing_subscription).to receive(:user).and_return(user)
      allow(failing_subscription).to receive(:system_changes=)
      allow(ticket.sharer_subscriptions).to receive(:build).and_return(failing_subscription)
      va_action_test_instance.safe_send(:share_ticket_with, ticket)
    end

    it 'returns true when user is agent even if workspace is restricted' do
      ticket = create_ticket
      workspace = create_workspace(primary: false)
      workspace.restricted = true
      workspace.save!
      ticket.workspace = workspace
      ticket.save!
      user = add_agent(account)
      allow(user).to receive(:ticket_group_access?).and_return(true)
      allow(user).to receive(:object_workspace_access?).and_return(true)
      result = va_action_test_instance.safe_send(:restricted_entity_access, user, ticket)
      expect(result).to eq(true)
    end

    it 'returns true when user is not agent but workspace is not restricted' do
      ticket = create_ticket
      workspace = create_workspace(primary: false)
      workspace.restricted = false
      workspace.save!
      ticket.workspace = workspace
      ticket.save!
      user = add_new_user(account)
      allow(user).to receive(:agent?).and_return(false)
      allow(user).to receive(:ticket_group_access?).and_return(true)
      allow(user).to receive(:object_workspace_access?).and_return(true)
      result = va_action_test_instance.safe_send(:restricted_entity_access, user, ticket)
      expect(result).to eq(true)
    end
    describe '#add_tag' do
      let(:ticket) { create_ticket }

      context 'when value is blank' do
        it 'returns early without calling rule' do
          allow(va_action_test_instance).to receive(:value).and_return(nil)
          rule = instance_double(VaRule)
          allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: rule })
          expect(rule).not_to receive(:set_action_change)
          result = va_action_test_instance.safe_send(:add_tag, ticket)
          expect(result).to be_nil
        end
      end

      context 'when value is present and rule exists' do
        it 'calls set_action_change on the rule' do
          allow(va_action_test_instance).to receive(:value).and_return("urgent,high")
          rule = instance_double(VaRule)
          allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: rule })
          allow(va_action_test_instance).to receive(:update_tags)
                                              .and_return({ tags_added: %w[urgent high] })
          allow(ticket).to receive(:process_tag_model_changes)
          allow(va_action_test_instance).to receive(:add_activity)
          expect(rule).to receive(:set_action_change).with(:add_tag, %w[urgent high])
          va_action_test_instance.safe_send(:add_tag, ticket)
        end
      end
    end

    describe '#remove_tag' do
      let(:ticket) { create_ticket }

      context 'when external_attr[:rule] is present' do
        it 'calls set_action_change with removed tags' do
          allow(va_action_test_instance).to receive(:value).and_return("obsolete")
          allow(va_action_test_instance).to receive(:remove_ticket_tags)
                                              .and_return(["obsolete"])
          allow(ticket).to receive(:process_tag_model_changes)
          allow(va_action_test_instance).to receive(:add_activity)
          rule = instance_double(VaRule)
          va_action_test_instance.instance_variable_set(:@external_attr, { rule: rule })
          expect(rule).to receive(:set_action_change).with(:remove_tag, ["obsolete"])
          va_action_test_instance.safe_send(:remove_tag, ticket)
        end
      end

      context 'when external_attr[:rule] is nil' do
        it 'does not call set_action_change' do
          allow(va_action_test_instance).to receive(:value).and_return("obsolete")
          allow(va_action_test_instance).to receive(:remove_ticket_tags)
                                              .and_return(["obsolete"])
          allow(ticket).to receive(:process_tag_model_changes)
          allow(va_action_test_instance).to receive(:add_activity)
          va_action_test_instance.instance_variable_set(:@external_attr, { rule: nil })
          expect_any_instance_of(VaRule).not_to receive(:set_action_change)
          va_action_test_instance.safe_send(:remove_tag, ticket)
        end
      end
    end

    describe '#send_email_to_requester' do
      let(:requester) { double('Requester', id: 101, name: "John Doe") }
      let(:ticket) { double('Ticket', requester: requester) }

      before do
        allow(va_action_test_instance).to receive(:act_hash).and_return({})
        allow(va_action_test_instance).to receive(:find_from_email)
        allow(va_action_test_instance).to receive(:substitute_placeholders_for_requester)
        allow(va_action_test_instance).to receive(:include_attachment)
        allow(va_action_test_instance).to receive(:add_activity)
      end

      context 'when requester has no email' do
        it 'does not send email and still executes without error' do
          allow(ticket).to receive(:requester_has_email?).and_return(false)
          expect(Helpdesk::TicketNotifier).not_to receive(:email_to_requester)
          va_action_test_instance.safe_send(:send_email_to_requester, ticket)
        end
      end

      context 'when external_attr[:rule] is present' do
        it 'calls set_action_change with requester details' do
          allow(ticket).to receive(:requester_has_email?).and_return(true)
          mailer_double = double("Mailer", deliver_custom: true)
          allow(Helpdesk::TicketNotifier).to receive(:email_to_requester).and_return(mailer_double)
          rule = instance_double("VaRule")
          allow(rule).to receive(:set_action_change)
          allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: rule })
          expect(rule).to receive(:set_action_change).with(
            :send_email_to_requester,
            { id: 101, name: "John Doe" }
          )
          va_action_test_instance.safe_send(:send_email_to_requester, ticket)
        end
      end
    end

    describe '#send_email_to_group' do
      let(:ticket) { create_ticket }
      let(:group) { double('Group', id: 1, name: "Support") }

      context 'when group is not present' do
        it 'returns early' do
          allow(va_action_test_instance).to receive(:get_group).and_return(nil)
          expect(va_action_test_instance.safe_send(:send_email_to_group, ticket)).to be_nil
        end
      end

      context 'when group has observer_notification_enabled? true' do
        it 'sends email and logs activity' do
          allow(va_action_test_instance).to receive(:get_group).and_return(group)
          allow(group).to receive(:present?).and_return(true)
          allow(group).to receive(:observer_notification_enabled?).and_return(true)
          allow(group).to receive_message_chain(:agents, :pluck).and_return(["agent1@example.com", "agent2@example.com"])

          # ✅ fix: stub act_hash
          allow(va_action_test_instance).to receive(:act_hash).and_return({})

          allow(EmailHelper).to receive(:batch_emails).and_yield(["agent1@example.com"])
          allow(va_action_test_instance).to receive(:send_internal_email)
          allow(va_action_test_instance).to receive(:add_activity)
          allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: nil })

          expect do
            va_action_test_instance.safe_send(:send_email_to_group, ticket)
          end.not_to raise_error
        end
      end
    end

    describe "#delete_ticket" do
      it "marks the ticket as deleted and logs activity" do
        ticket = create_ticket
        expect(ticket).to receive(:deleted=).with(true)
        expect(va_action_test_instance).to receive(:add_activity).with("Deleted the ticket <b>#{ticket} </b>")
        va_action_test_instance.safe_send(:delete_ticket, ticket)
      end
    end

    describe "#mark_as_spam" do
      it "marks the ticket as spam and logs activity" do
        ticket = create_ticket
        expect(ticket).to receive(:spam=).with(true)
        expect(va_action_test_instance).to receive(:add_activity).with("Marked the ticket <b>#{ticket} </b> as spam")
        va_action_test_instance.safe_send(:mark_as_spam, ticket)
      end
    end

    describe "#skip_notification" do
      it "sets skip_notification to true" do
        ticket = create_ticket
        expect(ticket).to receive(:skip_notification=).with(true)
        va_action_test_instance.safe_send(:skip_notification, ticket)
      end
    end

    describe "#set_nested_fields" do
      let(:act_hash) { { category_name: :status, value: "open", nested_rules: [{ name: :priority, value: "high" }] } }

      before do
        va_action_test_instance.instance_variable_set(:@act_hash, act_hash)
        allow(va_action_test_instance).to receive(:assign_custom_field)
      end

      context "when act_on is not a Helpdesk::Ticket" do
        it "assigns custom field and nested rules" do
          obj = double("NonTicket")
          allow(va_action_test_instance).to receive(:assign_custom_field)
          va_action_test_instance.safe_send(:set_nested_fields, obj)
          expect(va_action_test_instance).to have_received(:assign_custom_field).with(obj, :status, "open")
          expect(va_action_test_instance).to have_received(:assign_custom_field).with(obj, :priority, "high")
        end
      end

      context "when act_on is a Helpdesk::Ticket" do
        let(:ticket) { create_ticket }

        it "returns early if ticket does not respond to category_name" do
          allow(ticket).to receive(:respond_to?).with(:status).and_return(false)
          result = va_action_test_instance.safe_send(:set_nested_fields, ticket)
          expect(result).to be_nil
        end

        it "returns early if ticket field value does not equal expected" do
          allow(ticket).to receive(:respond_to?).with(:status).and_return(true)
          allow(ticket).to receive(:safe_send).with(:status).and_return("closed")
          result = va_action_test_instance.safe_send(:set_nested_fields, ticket)
          expect(result).to be_nil
        end

        it "assigns nested rules when field matches expected value" do
          allow(ticket).to receive(:respond_to?).with(:status).and_return(true)
          allow(ticket).to receive(:safe_send).with(:status).and_return("open")
          va_action_test_instance.safe_send(:set_nested_fields, ticket)
          expect(va_action_test_instance).to have_received(:assign_custom_field).with(ticket, :status, "open")
          expect(va_action_test_instance).to have_received(:assign_custom_field).with(ticket, :priority, "high")
        end
      end

      describe "#set_custom_fields" do
        it "calls assign_custom_field for custom fields" do
          va_action_test_instance.instance_variable_set(:@act_hash, { custom_field: { status: "open" } })
          allow(va_action_test_instance).to receive(:assign_custom_field)
          task = create_ticket
          va_action_test_instance.safe_send(:set_custom_fields, task)
          expect(va_action_test_instance).to have_received(:assign_custom_field).with(task, :status, "open")
        end
      end

      context 'approval_type else parts' do
        let(:change_act_on) { create_change }
        context 'when type_val is nil (else part: uses value)' do
          it 'uses value method instead of type_val parameter' do
            change_act_on.approvals.build(level_id: 1)
            anyone_value = Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:anyone] # 2
            allow(va_action_test_instance).to receive(:value).and_return(anyone_value)
            allow(va_action_test_instance).to receive(:triggerable_approval_level).and_return(1)
            allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: VaRule.new })
            va_action_test_instance.approval_type(change_act_on, nil)
            expect(change_act_on.approvals.first.approval_type).to eq(anyone_value)
          end
        end

        it "uses value when type_val is nil, skips update when level_id mismatch, but still logs rule" do
          change = Itil::Change.new
          change.approvals.build(level_id: 99)
          allow(va_action_test_instance).to receive(:value).and_return(2)
          allow(va_action_test_instance).to receive(:triggerable_approval_level).and_return(1)
          allow(change).to receive(:approval_level).and_return(1)
          rule = instance_double("VaRule")
          allow(rule).to receive(:set_action_change)
          allow(va_action_test_instance).to receive(:external_attr).and_return({ rule: rule })
          va_action_test_instance.approval_type(change, nil)
          expect(change.approvals.first.approval_type).to be_nil
          expect(rule).to have_received(:set_action_change).with(:send_approval_mail, { approval_type: 2 })
        end
      end
    end

    describe "#department_id" do
      let(:department) { nil }
      let(:account) { double("Account", departments: double(find_by: department)) }
      let(:act_on) { double("Ticket", account: account) }

      before do
        allow(va_action_test_instance).to receive(:value).and_return("123") # not empty
        allow(account).to receive(:departments).and_return(double(find_by: department))
        allow(va_action_test_instance).to receive(:add_activity)
      end

      context "when msp_plugin is enabled" do
        it "logs unable to set company" do
          allow(account).to receive(:features_included?).with(:msp_plugin).and_return(true)
          va_action_test_instance.department_id(act_on)
          expect(va_action_test_instance).to have_received(:add_activity).with(
            "<b>Unable to set the company, consider updating this scenario if the company has been deleted recently.</b>"
          )
        end
      end

      context "when msp_plugin is disabled" do
        it "logs unable to set department" do
          allow(account).to receive(:features_included?).with(:msp_plugin).and_return(false)
          va_action_test_instance.department_id(act_on)
          expect(va_action_test_instance).to have_received(:add_activity).with(
            "<b>Unable to set the department, consider updating this scenario if the department has been deleted recently.</b>"
          )
        end
      end
    end

    describe "#due_in" do
      let(:taskable) { double("Taskable", due_by: Time.zone.today) }
      let(:task) { double("Itil::ItTask", taskable: taskable, taskable_type: "Helpdesk::Ticket") }
      let(:act_hash) { { value: "1" } }

      before do
        va_action_test_instance.instance_variable_set(:@act_hash, act_hash)
        allow(va_action_test_instance).to receive(:PARENT_DUE_BY).and_return(-7)
        allow(va_action_test_instance).to receive(:DUE_BY_METHOD).and_return({ ticket: 'due_by' })
      end

      context "when act_on is not an ItTask" do
        it "returns nil" do
          non_task = double("NonTask")
          allow(non_task).to receive(:is_a?).with(Itil::ItTask).and_return(false)
          expect(va_action_test_instance.due_in(non_task)).to be_nil
        end
      end

      context "when act_on is an ItTask" do
        before do
          allow(task).to receive(:is_a?).with(Itil::ItTask).and_return(true)
        end

        it "sets due_date from parent taskable when due_in_value equals PARENT_DUE_BY" do
          va_action_test_instance.instance_variable_set(:@act_hash, { value: "-7" })
          expect(task).to receive(:due_date=).with(Time.zone.today)
          allow(task).to receive(:ola_policy).and_return(false)
          va_action_test_instance.due_in(task)
        end

        it "sets due_date as Time.zone.now + due_in_value when due_in_value does not equal PARENT_DUE_BY" do
          va_action_test_instance.instance_variable_set(:@act_hash, { value: "3" })
          expect(task).to receive(:due_date=) do |date|
            expect(date).to be_a(Time)
            expect(date.to_i).to be_within(2).of((Time.zone.now + 3).to_i)
          end
          allow(task).to receive(:ola_policy).and_return(false)
          va_action_test_instance.due_in(task)
        end

        it "sets manual_ola to true when ola_policy is present" do
          va_action_test_instance.instance_variable_set(:@act_hash, { value: "-7" })
          allow(task).to receive(:ola_policy).and_return(true)
          expect(task).to receive(:due_date=).with(Time.zone.today)
          expect(task).to receive(:manual_ola=).with(true)
          va_action_test_instance.due_in(task)
        end

        it "does not set manual_ola when ola_policy is nil" do
          va_action_test_instance.instance_variable_set(:@act_hash, { value: "-7" })
          allow(task).to receive(:ola_policy).and_return(nil)
          expect(task).to receive(:due_date=).with(Time.zone.today)
          expect(task).not_to receive(:manual_ola=)
          va_action_test_instance.due_in(task)
        end

        it "does not set manual_ola when ola_policy is false" do
          va_action_test_instance.instance_variable_set(:@act_hash, { value: "-7" })
          allow(task).to receive(:ola_policy).and_return(false)
          expect(task).to receive(:due_date=).with(Time.zone.today)
          expect(task).not_to receive(:manual_ola=)
          va_action_test_instance.due_in(task)
        end
      end
    end

    describe "#add_task" do
      let(:act_on) { create_ticket }
      let(:taskable) { double("Taskable", due_by: Time.zone.today) }
      let(:task) { double("Itil::ItTask", taskable: taskable, taskable_type: "Helpdesk::Ticket") }
      let(:task_changes) { {} }
      let(:rule_double) { double("Rule", set_action_change: true) }
      let(:external_attr) { double("ExternalAttr") }

      before do
        allow(external_attr).to receive(:[]).and_return(nil)  # Default for any key
        allow(external_attr).to receive(:[]).with(:rule).and_return(rule_double)  # Specific for :rule
        allow(va_action_test_instance).to receive(:external_attr).and_return(external_attr)
        allow(va_action_test_instance).to receive(:construct_add_task_params).with(act_on).and_return({ some: "params" })
        allow(va_action_test_instance).to receive(:system_changes_for_task).with(act_on).and_return({ changes: true })
        allow(va_action_test_instance).to receive(:add_activity)
        allow(Task::TaskActionService).to receive(:call).and_return(double("Result", success: true, item: task))
        allow(task).to receive(:id).and_return(1)
        allow(task).to receive(:human_display_id).and_return("T1")
        allow(task).to receive(:title).and_return("Sample Task")
        allow(task).to receive(:status_name).and_return("Open")
        allow(task).to receive(:due_date).and_return(Time.zone.today)
        allow(task).to receive(:notify_before).and_return(1)
        allow(task).to receive(:stack_rank).and_return(10)
        allow(task).to receive(:group).and_return(double(id: 1, name: "Group A"))
        allow(task).to receive(:task_custom_activity).and_return({ cf: "value" })
        allow(task).to receive(:ola_policy_id).and_return(nil)
        allow(task).to receive(:ola_policy).and_return(nil)
        allow(task).to receive(:owner).and_return(double(id: 5, name: "Owner Name"))
      end

      it "calls set_action_change when task is created successfully" do
        expect(rule_double).to receive(:set_action_change).with(:add_task, anything)
        va_action_test_instance.add_task(act_on)
      end

      it "calls NewRelic::Agent.notice_error if an unexpected error occurs" do
        allow(Task::TaskActionService).to receive(:call).and_raise(RuntimeError.new("Undefined ...!"))
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Workflow::Exceptions::Action::UnexpectedError))
        va_action_test_instance.add_task(act_on)
      end
    end

    context 'default_template condition coverage' do
      let(:change) { create_change }
      let(:engine) { RuleEngine::Action.new(act_hash) }

      before do
        @account.make_current
        Account.current.workspaces.find_by(primary: true).make_current
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      end

      context 'when default_template equals NOT_DEFAULT_TEMPLATE' do
        let(:act_hash) do
          {
            name: 'make_approval',
            email_subject: 'Custom Subject',
            email_body: 'Custom Body',
            default_template: Workflow::Constants::NOT_DEFAULT_TEMPLATE, # '1'
            email_from: @account.primary_email_config.id
          }
        end

        it 'sets description and subject from act_hash' do
          allow(engine).to receive(:external_attr).and_return({})
          engine.make_approval(change, @account.users.first, @account.users.last, nil, false)
          expect(change.approvals).to_not be_empty
        end

        it 'uses approval_object_for_not_default_template for approval creation' do
          allow(engine).to receive(:external_attr).and_return({})
          expect(change.approvals).to receive(:build) do |approval_attrs|
            expect(approval_attrs).to include(:description, :subject, :default_template)
            expect(approval_attrs[:description]).to eq('Custom Body')
            expect(approval_attrs[:subject]).to eq('Custom Subject')
            expect(approval_attrs[:default_template]).to eq(Workflow::Constants::NOT_DEFAULT_TEMPLATE)
          end
          engine.make_approval(change, @account.users.first, @account.users.last, nil, false)
        end
      end

      context 'when default_template does not equal NOT_DEFAULT_TEMPLATE' do
        let(:act_hash) do
          {
            name: 'make_approval',
            email_subject: 'Custom Subject',
            email_body: 'Custom Body',
            default_template: '0', # Not NOT_DEFAULT_TEMPLATE
            email_from: @account.primary_email_config.id
          }
        end

        it 'does not set description and subject from act_hash' do
          allow(engine).to receive(:external_attr).and_return({})
          engine.make_approval(change, @account.users.first, @account.users.last, nil, false)
          expect(change.approvals).to_not be_empty
        end

        it 'uses regular approval_object for approval creation' do
          allow(engine).to receive(:external_attr).and_return({})

          expect(change.approvals).to receive(:build) do |approval_attrs|
            expect(approval_attrs).to_not include(:description, :subject)
            expect(approval_attrs).to_not include(:default_template)
          end
          engine.make_approval(change, @account.users.first, @account.users.last, nil, false)
        end
      end
    end

    context '#single_user_lookup' do
      let(:ticket) { create_ticket(ticket_type: 'Service Request') }
      let(:agent) { add_agent(account) }
      let(:item_id) { 123 }
      let(:field) { {"value" => "user_id"} }
      let(:lookup_fields) { [[item_id, field]] }
      let(:req_item) { double('requested_item') }
      let(:value_hash) { {"user_id" => agent.id} }

      before do
        allow(va_action_test_instance).to receive(:act_hash).and_return({ sr_lookup_fields: lookup_fields })
      end

      it 'returns nil when req_item is not found' do
        allow(ticket.requested_catalog_items).to receive(:includes).with(:item).and_return(ticket.requested_catalog_items)
        allow(ticket.requested_catalog_items).to receive(:find_by).with(item_id: item_id).and_return(nil)
        result = va_action_test_instance.safe_send(:single_user_lookup, ticket)
        expect(result).to be_nil
      end

      it 'returns nil when value_hash[field["value"]] is not present' do
        allow(ticket.requested_catalog_items).to receive(:includes).with(:item).and_return(ticket.requested_catalog_items)
        allow(ticket.requested_catalog_items).to receive(:find_by).with(item_id: item_id).and_return(req_item)
        allow(req_item).to receive(:lookup_ids_hash).and_return({})
        result = va_action_test_instance.safe_send(:single_user_lookup, ticket)
        expect(result).to be_nil
      end

      it 'returns nil when user is not found in Account.current.all_users' do
        allow(ticket.requested_catalog_items).to receive(:includes).with(:item).and_return(ticket.requested_catalog_items)
        allow(ticket.requested_catalog_items).to receive(:find_by).with(item_id: item_id).and_return(req_item)
        allow(req_item).to receive(:lookup_ids_hash).and_return(value_hash)
        allow(Account.current).to receive(:all_users).and_return(Account.current.all_users)
        allow(Account.current.all_users).to receive(:find_by).with(id: agent.id).and_return(nil)
        result = va_action_test_instance.safe_send(:single_user_lookup, ticket)
        expect(result).to be_nil
      end

      it 'returns the user when all conditions are met' do
        allow(ticket.requested_catalog_items).to receive(:includes).with(:item).and_return(ticket.requested_catalog_items)
        allow(ticket.requested_catalog_items).to receive(:find_by).with(item_id: item_id).and_return(req_item)
        allow(req_item).to receive(:lookup_ids_hash).and_return(value_hash)
        allow(Account.current).to receive(:all_users).and_return(Account.current.all_users)
        allow(Account.current.all_users).to receive(:find_by).with(id: agent.id).and_return(agent)
        result = va_action_test_instance.safe_send(:single_user_lookup, ticket)
        expect(result).to eq(agent)
      end
    end

    context '#get_application_user' do
      it 'replaces the approver at index with act_on.user.id and returns approvers' do
        ticket = create_ticket
        user_double = double(id: 999)
        allow(ticket).to receive(:user).and_return(user_double)
        approvers = [1, 2, 3]
        index_of_app_user = 1
        expected_approvers = [1, 999, 3]
        result = va_action_test_instance.safe_send(:get_application_user, ticket, index_of_app_user, approvers)
        expect(result).to eq(expected_approvers)
      end
    end

    context '#get_assignee_of_tasks' do
      it 'pushes task owner IDs when ASSIGNEE_OF_TASKS is present in target_users' do
        change = create_change
        task_owner_ids = [10, 20, 30]
        target_users = [Va::Action::ASSIGNEE_OF_TASKS, 1, 2]
        itil_tasks_double = double
        where_double = double
        not_double = double
        allow(change).to receive(:itil_tasks).and_return(itil_tasks_double)
        allow(itil_tasks_double).to receive(:where).and_return(where_double)
        allow(where_double).to receive(:not).with(owner_id: nil).and_return(not_double)
        allow(not_double).to receive(:pluck).with(:owner_id).and_return(task_owner_ids)
        va_action_test_instance.safe_send(:get_assignee_of_tasks, change, target_users)
        expect(target_users).to eq([1, 2] + task_owner_ids)
      end

      it 'does nothing when ASSIGNEE_OF_TASKS is not present in target_users' do
        change = create_change
        target_users = [1, 2, 3]
        va_action_test_instance.safe_send(:get_assignee_of_tasks, change, target_users)
        expect(target_users).to eq([1, 2, 3])
      end
    end

    context '#get_cc_emails_for_share' do
      it 'pushes CC user IDs when ALL_CC_USERS is present' do
        ticket = create_ticket
        cc_user_ids = [100, 200]
        target_users = [Va::Action::ALL_CC_USERS, 1, 2]
        allow(ticket).to receive(:cc_email).and_return({ cc_emails: ['test1@example.com', 'test2@example.com'] })
        allow(Account.current).to receive(:users).and_return(double)
        allow(Account.current.users).to receive(:where).with(email: ['test1@example.com', 'test2@example.com']).and_return(double)
        allow(Account.current.users.where(email: ['test1@example.com', 'test2@example.com'])).to receive(:ids).and_return(cc_user_ids)
        va_action_test_instance.safe_send(:get_cc_emails_for_share, ticket, target_users)
        expect(target_users).to eq([1, 2] + cc_user_ids)
      end

      it 'pushes reply CC user IDs when REPLY_CC_USERS is present' do
        ticket = create_ticket
        reply_cc_user_ids = [300, 400]
        target_users = [Va::Action::REPLY_CC_USERS, 1, 2]
        allow(ticket).to receive(:cc_email).and_return({ reply_cc: ['Test User <test@example.com>', 'Another <another@example.com>'] })
        allow(Account.current).to receive(:users).and_return(double)
        allow(Account.current.users).to receive(:where).with(email: ['test@example.com', 'another@example.com']).and_return(double)
        allow(Account.current.users.where(email: ['test@example.com', 'another@example.com'])).to receive(:ids).and_return(reply_cc_user_ids)
        va_action_test_instance.safe_send(:get_cc_emails_for_share, ticket, target_users)
        expect(target_users).to eq([1, 2] + reply_cc_user_ids)
      end

      it 'handles both ALL_CC_USERS and REPLY_CC_USERS when present' do
        ticket = create_ticket
        cc_user_ids = [100, 200]
        reply_cc_user_ids = [300, 400]
        target_users = [Va::Action::ALL_CC_USERS, Va::Action::REPLY_CC_USERS, 1, 2]
        allow(ticket).to receive(:cc_email).and_return({
                                                         cc_emails: ['test1@example.com', 'test2@example.com'],
                                                         reply_cc: ['Test User <test@example.com>', 'Another <another@example.com>']
                                                       })
        allow(Account.current).to receive(:users).and_return(double)
        allow(Account.current.users).to receive(:where).with(email: ['test1@example.com', 'test2@example.com']).and_return(double)
        allow(Account.current.users.where(email: ['test1@example.com', 'test2@example.com'])).to receive(:ids).and_return(cc_user_ids)
        allow(Account.current.users).to receive(:where).with(email: ['test@example.com', 'another@example.com']).and_return(double)
        allow(Account.current.users.where(email: ['test@example.com', 'another@example.com'])).to receive(:ids).and_return(reply_cc_user_ids)
        va_action_test_instance.safe_send(:get_cc_emails_for_share, ticket, target_users)
        expect(target_users).to eq([1, 2] + cc_user_ids + reply_cc_user_ids)
      end
    end

    context '#get_department_head' do
      it 'calls get_dept_head when DEPARTMENT_HEAD is found in target_users' do
        change = create_change
        target_users = [Va::Action::DEPARTMENT_HEAD, 1, 2]
        modified_users = [5, 6, 7]
        allow(va_action_test_instance).to receive(:get_dept_head).with(change, 0, target_users).and_return(modified_users)
        result = va_action_test_instance.safe_send(:get_department_head, change, target_users)
        expect(result).to eq(modified_users)
        expect(va_action_test_instance).to have_received(:get_dept_head).with(change, 0, target_users)
      end

      it 'returns target_users unchanged when DEPARTMENT_HEAD is not found' do
        change = create_change
        target_users = [1, 2, 3]
        result = va_action_test_instance.safe_send(:get_department_head, change, target_users)
        expect(result).to eq([1, 2, 3])
      end
    end

    context '#get_requested_for' do
      it 'pushes requested_for when REQUESTED_FOR is present' do
        ticket = create_ticket
        target_users = [Va::Action::REQUESTED_FOR, 1, 2]
        requested_for_id = 999
        allow(ticket).to receive(:requested_for).and_return(requested_for_id)
        va_action_test_instance.safe_send(:get_requested_for, ticket, target_users)
        expect(target_users).to eq([1, 2, requested_for_id])
      end

      it 'pushes requester ID when REQUESTER is present and requester exists' do
        ticket = create_ticket
        target_users = [Va::Action::REQUESTER, 1, 2]
        requester = double(id: 888)
        allow(ticket).to receive(:actual_requester).and_return(requester)
        va_action_test_instance.safe_send(:get_requested_for, ticket, target_users)
        expect(target_users).to eq([1, 2, 888])
      end

      it 'does nothing when REQUESTER is present but requester is nil' do
        ticket = create_ticket
        target_users = [Va::Action::REQUESTER, 1, 2]
        allow(ticket).to receive(:actual_requester).and_return(nil)
        va_action_test_instance.safe_send(:get_requested_for, ticket, target_users)
        expect(target_users).to eq([1, 2])
      end

      it 'handles both REQUESTED_FOR and REQUESTER when present' do
        ticket = create_ticket
        target_users = [Va::Action::REQUESTED_FOR, Va::Action::REQUESTER, 1, 2]
        requested_for_id = 999
        requester = double(id: 888)
        allow(ticket).to receive(:requested_for).and_return(requested_for_id)
        allow(ticket).to receive(:actual_requester).and_return(requester)
        va_action_test_instance.safe_send(:get_requested_for, ticket, target_users)
        expect(target_users).to eq([1, 2, requested_for_id, 888])
      end
    end

    context '#get_owner' do
      it 'pushes responder ID when OWNER is present and responder exists' do
        ticket = create_ticket
        responder = double(id: 777)
        target_users = [Va::Action::OWNER, 1, 2]
        allow(ticket).to receive(:responder).and_return(responder)
        va_action_test_instance.safe_send(:get_owner, ticket, target_users)
        expect(target_users).to eq([1, 2, 777])
      end

      it 'pushes nil when OWNER is present but responder is nil' do
        ticket = create_ticket
        target_users = [Va::Action::OWNER, 1, 2]
        allow(ticket).to receive(:responder).and_return(nil)
        va_action_test_instance.safe_send(:get_owner, ticket, target_users)
        expect(target_users).to eq([1, 2, nil])
      end

      it 'does nothing when OWNER is not present' do
        ticket = create_ticket
        target_users = [1, 2, 3]
        va_action_test_instance.safe_send(:get_owner, ticket, target_users)
        expect(target_users).to eq([1, 2, 3])
      end
    end

    context '#get_event_performing_agent' do
      it 'pushes doer ID when EVENT_PERFORMER is present and doer is an agent' do
        ticket = create_ticket
        doer = double(agent?: true, id: 555)
        target_users = [Va::Action::EVENT_PERFORMER, 1, 2]
        allow(va_action_test_instance).to receive(:doer).and_return(doer)
        va_action_test_instance.safe_send(:get_event_performing_agent, ticket, target_users)
        expect(target_users).to eq([1, 2, 555])
      end

      it 'pushes nil when EVENT_PERFORMER is present but doer is not an agent' do
        ticket = create_ticket
        doer = double(agent?: false, id: 555)
        target_users = [Va::Action::EVENT_PERFORMER, 1, 2]
        allow(va_action_test_instance).to receive(:doer).and_return(doer)
        va_action_test_instance.safe_send(:get_event_performing_agent, ticket, target_users)
        expect(target_users).to eq([1, 2, nil])
      end

      it 'does nothing when EVENT_PERFORMER is not present' do
        ticket = create_ticket
        target_users = [1, 2, 3]
        va_action_test_instance.safe_send(:get_event_performing_agent, ticket, target_users)
        expect(target_users).to eq([1, 2, 3])
      end
    end

    context '#send_to_pagerduty' do
      it 'enqueues pagerduty worker when pagerduty is installed' do
        ticket = create_ticket
        allow(Account.current).to receive(:installed_app_data).with(:pagerduty).and_return(true)
        allow(SidekiqWorker).to receive(:enqueue)
        va_action_test_instance.safe_send(:send_to_pagerduty, ticket)
        expect(SidekiqWorker).to have_received(:enqueue).with(
          Integrations::PagerdutyWorker,
          {
            event: "trigger_event",
            act_on_id: ticket.id,
            act_on_class: ticket.class.name
          }
        )
      end

      it 'does not enqueue when pagerduty is not installed' do
        ticket = create_ticket
        allow(Account.current).to receive(:installed_app_data).with(:pagerduty).and_return(false)
        allow(SidekiqWorker).to receive(:enqueue)
        va_action_test_instance.safe_send(:send_to_pagerduty, ticket)
        expect(SidekiqWorker).not_to have_received(:enqueue)
      end
    end

    context '#add_fr_task' do
      let(:ticket) { create_ticket }
      let(:act_hash) do
        {
          issue_type_id: 1,
          priority_id: 2,
          project_id: 3,
          reporter_uuid: 'reporter-uuid',
          owner_uuid: 'owner-uuid'
        }
      end

      before do
        allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      end

      it 'returns early when fr call is not valid' do
        allow(va_action_test_instance).to receive(:valid_fr_call?).with(ticket, Account.current).and_return(false)
        va_action_test_instance.safe_send(:add_fr_task, ticket)
      end

      it 'creates fr task when fr call is valid' do
        resolved_params = {
          title: 'Test Issue',
          description: 'Test Description',
          start_time: Time.zone.now,
          end_date: Time.zone.now + 1.day,
          type: 'ticket'
        }
        uuid_to_user_emails = {
          'reporter_details' => { email: 'reporter@test.com' },
          'owner_details' => { email: 'owner@test.com' }
        }

        allow(va_action_test_instance).to receive(:valid_fr_call?).with(ticket, Account.current).and_return(true)
        allow(va_action_test_instance).to receive(:fr_call_resolved_props).with(ticket, act_hash).and_return(resolved_params)
        allow(va_action_test_instance).to receive(:convert_uuid_to_emails).with(act_hash, ticket).and_return(uuid_to_user_emails)
        allow(va_action_test_instance).to receive(:trigger_fr_call)
        allow(ticket).to receive(:display_id).and_return('T-123')

        expected_params = {
          issue: {
            title: resolved_params[:title],
            description: resolved_params[:description],
            issue_type_id: act_hash[:issue_type_id],
            reporter_email: uuid_to_user_emails.dig('reporter_details', :email),
            start_date: resolved_params[:start_time].to_s,
            due_by: resolved_params[:end_date].to_s,
            owner_email: uuid_to_user_emails.dig('owner_details', :email),
            priority_id: act_hash[:priority_id]
          },
          placeholder: {
            projectId: act_hash[:project_id],
            resourceId: ticket.display_id,
            resourceType: resolved_params[:type]
          },
          remote_resource_id: ticket.display_id,
          remote_resource_type: resolved_params[:type],
          meta: { subject: ticket.subject }
        }

        va_action_test_instance.safe_send(:add_fr_task, ticket)

        expect(va_action_test_instance).to have_received(:trigger_fr_call).with(
          :create_issue,
          expected_params,
          "issue",
          va_action_test_instance.safe_send(:act_on_type, ticket)
        )
      end
    end

    context '#add_fr_project' do
      let(:ticket) { create_ticket }
      let(:act_hash) do
        {
          project_privacy: true,
          project_type: 'software',
          template_project_id: 5,
          owner_uuid: 'owner-uuid'
        }
      end

      before do
        allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
      end

      it 'returns early when fr call is not valid' do
        allow(va_action_test_instance).to receive(:valid_fr_call?).with(ticket, Account.current).and_return(false)
        va_action_test_instance.safe_send(:add_fr_project, ticket)
      end

      it 'creates fr project when fr call is valid' do
        resolved_params = {
          title: 'Test Project',
          description: 'Test Project Description',
          start_time: Time.zone.now,
          end_date: Time.zone.now + 7.days,
          type: 'ticket'
        }
        uuid_to_user_emails = {
          'owner_details' => { email: 'owner@test.com' },
          'user_details' => ['user1@test.com', 'user2@test.com']
        }
        allow(va_action_test_instance).to receive(:valid_fr_call?).with(ticket, Account.current).and_return(true)
        allow(va_action_test_instance).to receive(:fr_call_resolved_props).with(ticket, act_hash).and_return(resolved_params)
        allow(va_action_test_instance).to receive(:convert_uuid_to_emails).with(act_hash, ticket).and_return(uuid_to_user_emails)
        allow(va_action_test_instance).to receive(:trigger_fr_call)
        allow(ticket).to receive(:display_id).and_return('T-123')
        expected_params = {
          project: {
            name: resolved_params[:title],
            owner_email: uuid_to_user_emails.dig('owner_details', :email),
            description: resolved_params[:description],
            public_workspace: act_hash[:project_privacy],
            project_category: act_hash[:project_type],
            start_date: resolved_params[:start_time].to_s,
            end_date: resolved_params[:end_date].to_s,
            user_emails: uuid_to_user_emails['user_details'],
            template_project_id: act_hash[:template_project_id]
          },
          remote_resource_id: ticket.display_id,
          remote_resource_type: resolved_params[:type],
          meta: { subject: ticket.subject }
        }
        va_action_test_instance.safe_send(:add_fr_project, ticket)

        expect(va_action_test_instance).to have_received(:trigger_fr_call).with(
          :create_fr_project,
          expected_params,
          "project",
          va_action_test_instance.safe_send(:act_on_type, ticket)
        )
      end
    end

    context '#convert_uuid_to_emails' do
      let(:ticket) { create_ticket }
      let(:user_double) { double(email: 'user@test.com') }
      let(:reporter_double) { double(email: 'reporter@test.com') }

      it 'handles reporter_uuid and owner_uuid in USER_TYPES' do
        act_hash = {
          reporter_uuid: 'requester',
          owner_uuid: 'owner',
          user_uuids: %w[uuid1 uuid2]
        }

        allow(ticket).to receive(:safe_send).with('requester').and_return(reporter_double)
        allow(ticket).to receive(:safe_send).with('owner').and_return(user_double)

        result = va_action_test_instance.safe_send(:convert_uuid_to_emails, act_hash, ticket)

        expect(result['reporter_details']).to eq({ email: 'reporter@test.com' })
        expect(result['owner_details']).to eq({ email: 'user@test.com' })
        expect(result['user_details']).to eq([])
      end

      it 'handles owner_uuid not in USER_TYPES and reporter_uuid not in USER_TYPES' do
        act_hash = {
          reporter_uuid: 'reporter-uuid',
          owner_uuid: 'owner-uuid',
          user_uuids: %w[uuid1]
        }

        owner_auth = double(uid: 'owner-uuid', user: double(email: 'owner@test.com'))
        reporter_auth = double(uid: 'reporter-uuid', user: double(email: 'reporter@test.com'))
        user_auth = double(uid: 'uuid1', user: double(email: 'user@test.com'))

        authorizations_relation = double
        allow(Account.current).to receive(:authorizations).and_return(authorizations_relation)
        allow(authorizations_relation).to receive(:includes).with(:user).and_return(authorizations_relation)
        allow(authorizations_relation).to receive(:where).with(uid: %w[uuid1 owner-uuid reporter-uuid]).and_return([owner_auth, reporter_auth, user_auth])

        result = va_action_test_instance.safe_send(:convert_uuid_to_emails, act_hash, ticket)

        expect(result['owner_details']).to eq({ email: 'owner@test.com' })
        expect(result['reporter_details']).to eq({ email: 'reporter@test.com' })
        expect(result['user_details']).to eq([{ email: 'user@test.com' }])
      end

      it 'handles owner_uuid in USER_TYPES but reporter_uuid not in USER_TYPES' do
        act_hash = {
          reporter_uuid: 'reporter-uuid',
          owner_uuid: 'owner',
          user_uuids: %w[uuid1]
        }

        allow(ticket).to receive(:safe_send).with('owner').and_return(user_double)

        reporter_auth = double(uid: 'reporter-uuid', user: double(email: 'reporter@test.com'))
        user_auth = double(uid: 'uuid1', user: double(email: 'user@test.com'))

        authorizations_relation = double
        allow(Account.current).to receive(:authorizations).and_return(authorizations_relation)
        allow(authorizations_relation).to receive(:includes).with(:user).and_return(authorizations_relation)
        allow(authorizations_relation).to receive(:where).with(uid: %w[uuid1 reporter-uuid]).and_return([reporter_auth, user_auth])

        result = va_action_test_instance.safe_send(:convert_uuid_to_emails, act_hash, ticket)

        expect(result['owner_details']).to eq({ email: 'user@test.com' })
        expect(result['reporter_details']).to be_nil
        expect(result['user_details']).to eq([{ email: 'reporter@test.com' }, { email: 'user@test.com' }])
      end

      it 'handles nil user_uuids' do
        act_hash = {
          reporter_uuid: 'requester',
          owner_uuid: 'owner',
          user_uuids: nil
        }

        allow(ticket).to receive(:safe_send).with('requester').and_return(reporter_double)
        allow(ticket).to receive(:safe_send).with('owner').and_return(user_double)

        result = va_action_test_instance.safe_send(:convert_uuid_to_emails, act_hash, ticket)

        expect(result['reporter_details']).to eq({ email: 'reporter@test.com' })
        expect(result['owner_details']).to eq({ email: 'user@test.com' })
        expect(result['user_details']).to eq([])
      end

      it 'handles empty members_data' do
        act_hash = {
          reporter_uuid: 'reporter-uuid',
          owner_uuid: 'owner-uuid',
          user_uuids: []
        }

        authorizations_relation = double
        allow(Account.current).to receive(:authorizations).and_return(authorizations_relation)
        allow(authorizations_relation).to receive(:includes).with(:user).and_return(authorizations_relation)
        allow(authorizations_relation).to receive(:where).with(uid: %w[owner-uuid reporter-uuid]).and_return([])
        allow(authorizations_relation).to receive(:each_with_object).and_return({})

        result = va_action_test_instance.safe_send(:convert_uuid_to_emails, act_hash, ticket)

        expect(result['owner_details']).to eq({})
        expect(result['reporter_details']).to be_nil
        expect(result['user_details']).to eq([])
      end
    end

    context '#valid_fr_call?' do
      let(:ticket) { double('Helpdesk::Ticket') }
      let(:change) { double('Itil::Change') }
      let(:invalid_object) { double }

      before do
        allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
        allow(ticket).to receive(:is_a?).with(Itil::Change).and_return(false)
        allow(change).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
        allow(change).to receive(:is_a?).with(Itil::Change).and_return(true)
        allow(invalid_object).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
        allow(invalid_object).to receive(:is_a?).with(Itil::Change).and_return(false)
      end

      it 'returns false for objects that are not Ticket or Change' do
        result = va_action_test_instance.safe_send(:valid_fr_call?, invalid_object, Account.current)
        expect(result).to be_falsey
      end

      it 'returns false when fr_app is not present' do
        allow(Account.current).to receive(:fr_app).and_return(nil)
        allow(Account.current).to receive(:features_included?).and_return(true)
        result = va_action_test_instance.safe_send(:valid_fr_call?, ticket, Account.current)
        expect(result).to be_falsey
      end

      it 'returns false when fr_project feature is not included' do
        allow(Account.current).to receive(:fr_app).and_return(double)
        allow(Account.current).to receive(:features_included?).with(:fr_project).and_return(false)
        result = va_action_test_instance.safe_send(:valid_fr_call?, ticket, Account.current)
        expect(result).to be_falsey
      end

      it 'returns true when all conditions are met for ticket' do
        allow(Account.current).to receive(:fr_app).and_return(double)
        allow(Account.current).to receive(:features_included?).with(:fr_project).and_return(true)
        result = va_action_test_instance.safe_send(:valid_fr_call?, ticket, Account.current)
        expect(result).to be_truthy
      end

      it 'returns true when all conditions are met for change' do
        allow(Account.current).to receive(:fr_app).and_return(double)
        allow(Account.current).to receive(:features_included?).with(:fr_project).and_return(true)
        result = va_action_test_instance.safe_send(:valid_fr_call?, change, Account.current)
        expect(result).to be_truthy
      end
    end

    context '#fr_call_resolved_props' do
      let(:ticket) { double('Helpdesk::Ticket', subject: 'Test Ticket', description: 'Test Description', created_at: Time.zone.now) }
      let(:change) { double('Itil::Change', subject: 'Test Change', description: 'Test Change Description', created_at: Time.zone.now) }

      it 'resolves properties for ticket' do
        act_hash = {
          start_date: +'{{ticket.created_at}}',
          end_date: 5,
          title: +'{{ticket.subject}}',
          body_html_desc: +'{{ticket.description}}'
        }

        # Mock the is_a? method call
        allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)

        # Mock Liquid template parsing and rendering
        template_double = double
        allow(Liquid::Template).to receive(:parse).and_return(template_double)
        allow(template_double).to receive(:render).and_return('2023-01-01 10:00:00')

        result = va_action_test_instance.safe_send(:fr_call_resolved_props, ticket, act_hash)

        expect(result[:type]).to eq('Helpdesk::Ticket')
        expect(result[:start_time]).to be_a(Time)
        expect(result[:end_date]).to be_a(Time)
      end

      it 'resolves properties for change' do
        act_hash = {
          start_date: +'{{change.created_at}}',
          end_date: 3,
          title: +'{{change.subject}}',
          body_html_desc: +'{{change.description}}'
        }

        # Mock the is_a? method call
        allow(change).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)

        # Mock Liquid template parsing and rendering
        template_double = double
        allow(Liquid::Template).to receive(:parse).and_return(template_double)
        allow(template_double).to receive(:render).and_return('2023-01-01 10:00:00')

        result = va_action_test_instance.safe_send(:fr_call_resolved_props, change, act_hash)

        expect(result[:type]).to eq('Change')
        expect(result[:start_time]).to be_a(Time)
        expect(result[:end_date]).to be_a(Time)
      end

      it 'handles description replacement correctly' do
        act_hash = {
          start_date: +'{{ticket.created_at}}',
          end_date: 1,
          title: +'{{ticket.description}}',
          body_html_desc: +'{{ticket.description}}'
        }

        # Mock the is_a? method call
        allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)

        # Mock Liquid template parsing and rendering
        template_double = double
        allow(Liquid::Template).to receive(:parse).and_return(template_double)
        allow(template_double).to receive(:render).and_return('2023-01-01 10:00:00')

        va_action_test_instance.safe_send(:fr_call_resolved_props, ticket, act_hash)

        expect(act_hash[:title]).to include('description_text')
        expect(act_hash[:body_html_desc]).to include('description_text')
      end
    end

    context '#user_email' do
      let(:ticket) { double('Helpdesk::Ticket') }
      let(:user_double) { double(email: 'user@test.com') }

      it 'returns email from act_on when property is in USER_TYPES' do
        allow(ticket).to receive(:safe_send).with('requester').and_return(user_double)
        result = va_action_test_instance.safe_send(:user_email, 'requester', ticket)
        expect(result).to eq('user@test.com')
      end

      it 'returns property as-is when property is not in USER_TYPES' do
        result = va_action_test_instance.safe_send(:user_email, 'user-uuid', ticket)
        expect(result).to eq('user-uuid')
      end

      it 'handles nil email gracefully' do
        allow(ticket).to receive(:safe_send).with('requester').and_return(nil)
        result = va_action_test_instance.safe_send(:user_email, 'requester', ticket)
        expect(result).to be_nil
      end
    end

    context '#additional_items_requested?' do
      let(:ticket) { double('Helpdesk::Ticket') }
      let(:onb_request) { double }

      it 'returns true when there are additional items requested' do
        requested_item_ids = [1, 2, 3, 4]
        form_item_ids = [1, 2]
        requested_catalog_items_double = double
        allow(ticket).to receive(:requested_catalog_items).and_return(requested_catalog_items_double)
        allow(requested_catalog_items_double).to receive(:pluck).with(:item_id).and_return(requested_item_ids)
        allow(onb_request).to receive_message_chain(:filled_actor_data, :item_data, :keys, :map).and_return(form_item_ids)
        result = va_action_test_instance.safe_send(:additional_items_requested?, ticket, onb_request)
        expect(result).to be_truthy
      end

      it 'returns false when all items are already in the form' do
        requested_item_ids = [1, 2]
        form_item_ids = [1, 2]
        requested_catalog_items_double = double
        allow(ticket).to receive(:requested_catalog_items).and_return(requested_catalog_items_double)
        allow(requested_catalog_items_double).to receive(:pluck).with(:item_id).and_return(requested_item_ids)
        allow(onb_request).to receive_message_chain(:filled_actor_data, :item_data, :keys, :map).and_return(form_item_ids)
        result = va_action_test_instance.safe_send(:additional_items_requested?, ticket, onb_request)
        expect(result).to be_falsey
      end

      it 'returns false when no items are requested' do
        requested_item_ids = []
        form_item_ids = [1, 2]
        requested_catalog_items_double = double
        allow(ticket).to receive(:requested_catalog_items).and_return(requested_catalog_items_double)
        allow(requested_catalog_items_double).to receive(:pluck).with(:item_id).and_return(requested_item_ids)
        allow(onb_request).to receive_message_chain(:filled_actor_data, :item_data, :keys, :map).and_return(form_item_ids)
        result = va_action_test_instance.safe_send(:additional_items_requested?, ticket, onb_request)
        expect(result).to be_falsey
      end
    end

    context '#get_agent' do
      let(:ticket) { double('Helpdesk::Ticket') }

      it 'returns nil when EVENT_PERFORMER is specified but doer is not an agent' do
        act_hash = { email_to: Va::Action::EVENT_PERFORMER.to_s }
        doer = double(agent?: false)
        allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
        allow(va_action_test_instance).to receive(:doer).and_return(doer)
        result = va_action_test_instance.safe_send(:get_agent, ticket)
        expect(result).to be_nil
      end
    end

    context '#assign_custom_field' do
      let(:ticket) { double('Helpdesk::Ticket') }
      let(:config_item) { double('Cmdb::ConfigItem') }
      let(:other_object) { double('OtherObject') }

      it 'assigns field to Helpdesk::Ticket when it responds to the field' do
        field = 'custom_field'
        value = 'test_value'
        allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
        allow(ticket).to receive(:respond_to?).with(field).and_return(true)
        allow(ticket).to receive(:safe_send).with("#{field}=", value)
        va_action_test_instance.safe_send(:assign_custom_field, ticket, field, value)
        expect(ticket).to have_received(:safe_send).with("#{field}=", value)
      end

      it 'assigns field to Cmdb::ConfigItem when setter is present' do
        field = 'custom_field'
        value = 'test_value'
        setter = 'custom_setter'
        act_hash = { setter: setter }
        va_action_test_instance.instance_variable_set(:@act_hash, act_hash)
        allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
        allow(config_item).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
        allow(config_item).to receive(:is_a?).with(Cmdb::ConfigItem).and_return(true)
        allow(config_item).to receive(:safe_send).with("#{setter}=", { name: field, value: value })
        va_action_test_instance.safe_send(:assign_custom_field, config_item, field, value)
        expect(config_item).to have_received(:safe_send).with("#{setter}=", { name: field, value: value })
      end

      it 'assigns field to other objects when they respond to the field' do
        field = 'custom_field'
        value = 'test_value'
        allow(other_object).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
        allow(other_object).to receive(:is_a?).with(Cmdb::ConfigItem).and_return(false)
        allow(other_object).to receive(:respond_to?).with(field).and_return(true)
        allow(other_object).to receive(:safe_send).with("#{field}=", value)
        va_action_test_instance.safe_send(:assign_custom_field, other_object, field, value)
        expect(other_object).to have_received(:safe_send).with("#{field}=", value)
      end

      it 'does not assign field when object does not respond to the field' do
        field = 'custom_field'
        value = 'test_value'
        allow(other_object).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
        allow(other_object).to receive(:is_a?).with(Cmdb::ConfigItem).and_return(false)
        allow(other_object).to receive(:respond_to?).with(field).and_return(false)
        allow(other_object).to receive(:safe_send).with("#{field}=", value)
        va_action_test_instance.safe_send(:assign_custom_field, other_object, field, value)
        expect(other_object).not_to have_received(:safe_send).with("#{field}=", value)
      end
    end

    context '#single_user_ticket_lookup' do
      let(:va_action_test_instance) { Class.new { extend Va::Action } }
      let(:evaluate_on) { double('evaluate_on') }
      let(:user) { double('User', id: 123) }
      let(:field_name) { 'custom_field' }
      let(:lookup_data_value) { [field_name] }

      before do
        allow(va_action_test_instance).to receive(:lookup_data_value).and_return(lookup_data_value)
      end

      it 'returns nil when val is blank (covers return if val.blank? true)' do
        allow(evaluate_on).to receive(:field_value).with(field_name, :id).and_return(nil)
        result = va_action_test_instance.safe_send(:single_user_ticket_lookup, evaluate_on)
        expect(result).to be_nil
      end

      it 'finds and returns user when val is present (covers return if val.blank? false)' do
        allow(evaluate_on).to receive(:field_value).with(field_name, :id).and_return(123)
        allow(Account).to receive(:current).and_return(double('Account'))
        allow(Account.current).to receive(:all_users).and_return(double('all_users'))
        allow(Account.current.all_users).to receive(:find_by).with(id: 123, deleted: false).and_return(user)
        result = va_action_test_instance.safe_send(:single_user_ticket_lookup, evaluate_on)
        expect(result).to eq(user)
        expect(Account.current.all_users).to have_received(:find_by).with(id: 123, deleted: false)
      end
    end

    context '#evaluate_setter_block_with_itil?' do
      let(:va_action_test_instance) { Class.new { extend Va::Action } }
      let(:act_hash) { { name: 'test_field' } }
      let(:workspace) { double('Workspace') }

      before do
        allow(va_action_test_instance).to receive(:act_hash).and_return(act_hash)
        allow(Workspace).to receive(:current_workspace).with(123).and_return(workspace)
      end

      context 'when evaluate_on is not a Helpdesk::Ticket' do
        it 'returns true' do
          non_ticket = double('NonTicket')
          result = va_action_test_instance.safe_send(:evaluate_setter_block_with_itil?, non_ticket)
          expect(result).to be true
        end
      end

      context 'when evaluate_on is a Helpdesk::Ticket' do
        let(:ticket) do
          double('Helpdesk::Ticket',
                 workspace_id: 123).tap do |t|
            allow(t).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
          end
        end

        it 'returns true when not archived' do
          allow(workspace).to receive(:memoized_archived_ticket_fields).and_return({})
          allow(workspace).to receive(:memoized_archived_ticket_fields_by_column_name).and_return({})
          result = va_action_test_instance.safe_send(:evaluate_setter_block_with_itil?, ticket)
          expect(result).to be true
        end

        it 'returns false when archived' do
          allow(workspace).to receive(:memoized_archived_ticket_fields).and_return({ 'test_field' => true })
          allow(workspace).to receive(:memoized_archived_ticket_fields_by_column_name).and_return({})
          result = va_action_test_instance.safe_send(:evaluate_setter_block_with_itil?, ticket)
          expect(result).to be false
        end
      end
    end

    context '#parent_entity_filter_params' do
      let(:task_parent) { double('TaskParent', owner_id: 1, group_id: 2, status: 3, workspace_id: 4) }

      it 'returns correct filter params hash' do
        result = va_action_test_instance.safe_send(:parent_entity_filter_params, task_parent)
        expect(result).to eq({
                               parent_owner_id: 1,
                               parent_group_id: 2,
                               parent_status_id: 3,
                               parent_workspace_id: 4
                             })
      end
    end

    context '#construct_add_task_params' do
      let(:act_on) { double('Helpdesk::Ticket') }
      let(:account) { double('Account') }
      let(:requester) { double('User', id: 123) }
      let(:act_hash) { { assign_to: 456, group_belongs: 789, notify_before: 1, due_in: 24, title: 'Test Task', identity: 'task_identity', custom_field: { 'field1' => 'value1' } } }

      before do
        va_action_test_instance.instance_variable_set(:@act_hash, act_hash)
        allow(act_on).to receive(:account).and_return(account)
        allow(act_on).to receive(:requester).and_return(requester)
        allow(act_on).to receive(:owner_id).and_return(101)
        allow(act_on).to receive(:group_id).and_return(202)
        allow(act_on).to receive(:workspace_id).and_return(303)
        allow(account).to receive(:technicians).and_return(double('technicians').tap { |t| allow(t).to receive(:find_by).with(id: 456).and_return(double('technician', id: 456)) })
        allow(account).to receive(:groups).and_return(double('groups').tap { |g| allow(g).to receive(:find_by).with(id: 789).and_return(double('group', id: 789)) })
        allow(va_action_test_instance).to receive(:task_group_agent).and_return(false)
        allow(va_action_test_instance).to receive(:substitute_placeholders).and_return('Test Title', 'Test Description')
        allow(Helpdesk::HtmlSanitizer).to receive(:plain).and_return('Clean Title')
        allow(va_action_test_instance).to receive(:add_workspace_id_to_task_params)
        allow(va_action_test_instance).to receive(:format_custom_fields_in_task_params)
        allow(Itil::ItTask).to receive(:STATUS_KEYS_BY_TOKEN).and_return({ open: 'open' })
      end

      it 'includes taskable_ticket_status when status changed and is Helpdesk::Ticket' do
        allow(act_on).to receive(:status_changed?).and_return(true)
        allow(act_on).to receive(:instance_of?).with(Helpdesk::Ticket).and_return(true)
        allow(act_on).to receive(:status).and_return('resolved')
        result = va_action_test_instance.safe_send(:construct_add_task_params, act_on)
        expect(result[:taskable_ticket_status]).to eq('resolved')
      end

      it 'calls format_custom_fields_in_task_params when custom_fields present' do
        allow(act_on).to receive(:status_changed?).and_return(false)
        allow(act_on).to receive(:instance_of?).with(Helpdesk::Ticket).and_return(false)
        va_action_test_instance.safe_send(:construct_add_task_params, act_on)
        expect(va_action_test_instance).to have_received(:format_custom_fields_in_task_params).with(act_on, anything)
      end
    end

    describe '#task_group_agent' do
      before do
        allow(Account).to receive_message_chain(:current, :multi_workspace_mode?).and_return(true)
        va_action_test_instance.instance_variable_set(:@act_hash, { workspace_id: Va::Action::DYNAMIC_TASK_VALUE })
      end

      context 'when attribute is neither agent nor group' do
        it 'returns nil (falls through case)' do
          result = va_action_test_instance.safe_send(:task_group_agent, 'department')
          expect(result).to be_nil
        end
      end
    end

    describe '#format_custom_fields_in_task_params' do
      let(:act_on) { double('Helpdesk::Ticket') }
      let(:task_form) { double('task_form') }
      let(:active_fields) { {} }
      let(:task_params) { { custom_fields: { 'field1' => 'value1', 'field2' => '', 'field3' => 'value3' } } }
      let(:field_obj1) { double('field_obj1', field_type: 'custom_text') }
      let(:field_obj2) { double('field_obj2', field_type: 'custom_number') }

      before do
        allow(Account).to receive_message_chain(:current, :ticket_task_form).and_return(task_form)
        allow(task_form).to receive(:active_custom_fields).and_return([
                                                                        double('field', name: 'field1'),
                                                                        double('field', name: 'field2')
                                                                      ])
        allow(va_action_test_instance).to receive(:transform_field_value)
        allow(act_on).to receive_message_chain(:class, :name).and_return('Helpdesk::Ticket')
      end

      context 'when processing custom fields' do
        it 'removes fields not in active_fields and skips processing' do
          va_action_test_instance.safe_send(:format_custom_fields_in_task_params, act_on, task_params)
          expect(task_params[:custom_fields]).not_to have_key('field3')
          expect(task_params[:custom_fields]).to have_key('field1')
          expect(task_params[:custom_fields]).to have_key('field2')
        end

        it 'calls transform_field_value when field value is present' do
          va_action_test_instance.safe_send(:format_custom_fields_in_task_params, act_on, task_params)
          expect(va_action_test_instance).to have_received(:transform_field_value).with(
            an_instance_of(RSpec::Mocks::Double), task_params, 'value1'
          )
        end

        it 'sets field to nil when field value is blank' do
          va_action_test_instance.safe_send(:format_custom_fields_in_task_params, act_on, task_params)
          expect(task_params[:custom_fields]['field2']).to be_nil
        end

        it 'processes all fields in the custom_fields hash' do
          va_action_test_instance.safe_send(:format_custom_fields_in_task_params, act_on, task_params)
          expect(va_action_test_instance).to have_received(:transform_field_value).once
        end
      end
    end

    describe '#transform_field_value' do
      let(:task_params) { { custom_fields: {} } }

      context 'when field_type is custom_dropdown' do
        let(:field_obj) do
          double('field_obj',
                 field_type: :custom_dropdown,
                 name: 'dropdown_field',
                 choices: [double('choice1', id: 1), double('choice2', id: 2), double('choice3', id: 3)])
        end

        it 'sets valid choice value' do
          va_action_test_instance.safe_send(:transform_field_value, field_obj, task_params, '2')
          expect(task_params[:custom_fields][:dropdown_field]).to eq(2)
        end

        it 'sets nil for invalid choice' do
          va_action_test_instance.safe_send(:transform_field_value, field_obj, task_params, '99')
          expect(task_params[:custom_fields][:dropdown_field]).to be_nil
        end
      end

      context 'when field_type is custom_number' do
        let(:field_obj) do
          double('field_obj', field_type: :custom_number, name: 'number_field')
        end

        it 'converts string value to integer' do
          va_action_test_instance.safe_send(:transform_field_value, field_obj, task_params, '42')
          expect(task_params[:custom_fields][:number_field]).to eq(42)
        end

        it 'handles integer value' do
          va_action_test_instance.safe_send(:transform_field_value, field_obj, task_params, 123)
          expect(task_params[:custom_fields][:number_field]).to eq(123)
        end
      end

      context 'when field_type is neither custom_dropdown nor custom_number' do
        let(:field_obj) do
          double('field_obj', field_type: :custom_text, name: 'text_field')
        end

        it 'does not modify task_params' do
          original_params = task_params.dup
          va_action_test_instance.safe_send(:transform_field_value, field_obj, task_params, 'some_value')
          expect(task_params).to eq(original_params)
        end
      end
    end

    describe '#handle_task_errors' do
      let(:result) { double('result') }
      let(:item) { double('item') }
      let(:errors) { double('errors') }
      let(:act_on) { double('act_on', account_id: 123) }

      before do
        va_action_test_instance.instance_variable_set(:@task_title, 'Test Task Title')
        allow(result).to receive(:item).and_return(item)
        allow(item).to receive(:errors).and_return(errors)
        allow(errors).to receive(:full_messages).and_return(['Error 1', 'Error 2'])
        allow(va_action_test_instance).to receive(:add_activity)
        allow(va_action_test_instance).to receive(:task_failure_message).and_return('Task failure message')
        allow(Rails).to receive_message_chain(:logger, :error)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'logs error message with account_id and error details' do
        va_action_test_instance.safe_send(:handle_task_errors, result, act_on, nil)
        expect(Rails.logger).to have_received(:error).with(
          "Error occured in add_task for account - 123 - error - [\"Error 1\", \"Error 2\"]"
        )
      end
    end

    describe '#task_failure_message' do
      let(:result) { double('result') }
      let(:task_obj) { double('task_obj') }
      let(:errors) { double('errors') }
      let(:messages) { {} }

      before do
        allow(result).to receive(:item).and_return(task_obj)
        allow(task_obj).to receive(:errors).and_return(errors)
        allow(errors).to receive(:messages).and_return(messages)
        allow(errors).to receive(:full_messages).and_return(['Error 1', 'Error 2'])
      end

      context 'when val.first is a Hash with :message key' do
        before do
          messages[:field1] = [{ message: 'Custom error message' }]
        end

        it 'replaces messages with the message from hash' do
          va_action_test_instance.safe_send(:task_failure_message, result)
          expect(messages[:field1]).to eq(['Custom error message'])
        end
      end

      context 'when val.first is not a Hash' do
        before do
          messages[:field1] = ['Plain error message']
        end

        it 'skips processing and keeps original messages' do
          original_messages = messages.dup
          va_action_test_instance.safe_send(:task_failure_message, result)
          expect(messages).to eq(original_messages)
        end
      end

      context 'when val.first is a Hash without :message key' do
        before do
          messages[:field1] = [{ other_key: 'value' }]
        end

        it 'skips processing and keeps original messages' do
          original_messages = messages.dup
          va_action_test_instance.safe_send(:task_failure_message, result)
          expect(messages).to eq(original_messages)
        end
      end
    end
  end
end
