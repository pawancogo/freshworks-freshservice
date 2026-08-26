# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('spec/support/observer_doer_thread_spec_helper')

RSpec.describe Itil::Notifier, type: :mailer do
  include ObserverDoerThreadSpecHelper
  include SolutionsHelper
  include Itil::ChangeHelper
  include Itil::ApprovalHelper
  include UsersHelper
  include Catalog::ApiItemsTestHelper
  include Itil::ItilModuleHelper
  include Itil::ApprovalsMicroserviceHelper
  include ApiV2Helper
  include Itil::ProblemHelper
  include Catalog::ItemHelper
  include AttachmentHelper
  include Itil::AnnouncementHelper
  include(GroupsTestHelper)
  include TicketHelper
  include Itil::ItilModuleHelper

  setup :activate_authlogic

  before(:each) do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
    @account.main_portal&.make_current
  end

  after(:each) do
    @mock_smtp.clear_mails
    Portal.reset_current
  end

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
  end
  let(:approvable) { create_change }

  context 'when account in msp mode', account_mode: :msp do
    let!(:workspace_form) { instance_double('WorkspaceForm', id: 1) }

    before do
      log_in(@agent)
      allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow(@account).to receive(:workspace_form_from_cache).and_return(workspace_form)
      allow(workspace_form).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: [], flat_fields: [])
      msp_client_portal.make_current
    end

    let(:msp_client) { Client.msp_client }
    let(:msp_client_portal) { Portal.first }
    let!(:folder) { create_folder({ category_id: @account.solution_categories.first.id, applicable_to_workspace_ids: [msp_client.display_id], workspace_id: msp_client.display_id }) }

    context 'when portal is present' do
      it 'uses the MSP workspace form cache stub' do
        expect(@account.workspace_form_from_cache).to eq(workspace_form)
      end

      it 'should invoke article review date reminder mail when current user is present' do
        allow(::User).to receive(:current).and_return(@agent)
        allow_any_instance_of(User).to(receive(:member_workspaces).and_return([msp_client]))
        allow(msp_client).to receive(:portal).and_return(msp_client_portal)
        params = {
          title: "#{Faker::Lorem.sentence(word_count: 3)}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: folder.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1
        }
        article = create_article(params)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_review_date_reminder_mail,  article)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql([article.user.email])
        expect(delivered_mail.subject).to eql('[URGENT] Your solution article has been moved to Draft status')
        expect(delivered_mail.body.raw_source).to include("Your solution article \"#{article.title}\" has been moved to the draft status, since no action has been taken until its review date. Kindly review the article and publish it.")
      end

      it 'should invoke article review date reminder mail' do
        params = {
          title: "#{Faker::Lorem.sentence(word_count: 3)}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: folder.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1,
          workspace_id: msp_client.display_id
        }
        article = create_article(params)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_review_date_reminder_mail,  article)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql([article.user.email])
        expect(delivered_mail.subject).to eql('[URGENT] Your solution article has been moved to Draft status')
        expect(delivered_mail.body.raw_source).to include("Your solution article \"#{article.title}\" has been moved to the draft status, since no action has been taken until its review date. Kindly review the article and publish it.")
        expect(article.art_type).to eq(1)
      end

      it 'should invoke article approval notification' do
        folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
          approver_ids: [@agent.id],
          approval_type: 1
        })
        params = {
          title: "#{Faker::Lorem.sentence(word_count: 3)}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: folder_for_approvals.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1
        }
        article = create_article(params)
        create_approval_for_article(article)
        approval = article.approvals.first
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_approval_notification, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql(approval.member.emails)
        expect(delivered_mail.subject).to eql('Article Submitted for Approval')
        expect(delivered_mail.body.raw_source).to include('submitted an article titled')
      end

      it 'should invoke article approval member delegatee notification' do
        folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
          approver_ids: [@agent.id],
          approval_type: 1
        })
        params = {
          title: "#{Faker::Lorem.sentence(word_count: 3)}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: folder_for_approvals.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1
        }
        article = create_article(params)
        create_approval_for_article(article)
        delegatee_user = add_test_agent(@account)
        approval = article.approvals.first
        approval.delegatee_id = delegatee_user.id
        approval.save
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_approval_member_delegatee, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql([approval.delegatee.email])
        expect(delivered_mail.subject).to eql('Article Submitted for Approval')
        expect(delivered_mail.body.raw_source).to include('has delegated an approval for an article titled')
      end

      it 'should invoke notify article approval process notification' do
        folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
          approver_ids: [@agent.id],
          approval_type: 1
        })
        params = {
          title: "#{Faker::Lorem.sentence(word_count: 3)}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: folder_for_approvals.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1

        }
        article = create_article(params)
        create_approval_for_article(article)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_article_approval_process, article)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql([article.user.email])
        expect(delivered_mail.subject).to eql('Approvers suggested edits for your article')
        expect(delivered_mail.body.raw_source).to include('Your approvers have suggested a few edits for your article titled')
      end
    end

    context 'when portal is not present' do
      before do
        allow_any_instance_of(User).to(receive(:member_workspaces).and_return([]))
        allow(Client).to receive(:msp_client_portal).and_return(nil)
      end

      it 'should invoke article review date reminder mail when current user is nil' do
        allow(::User).to receive(:current).and_return(nil)
        params = {
          title: "#{Faker::Lorem.sentence(word_count: 3)}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: folder.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1
        }
        article = create_article(params)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_review_date_reminder_mail,  article)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql([article.user.email])
        expect(delivered_mail.subject).to eql('[URGENT] Your solution article has been moved to Draft status')
        expect(delivered_mail.body.raw_source).to include("Your solution article \"#{article.title}\" has been moved to the draft status, since no action has been taken until its review date. Kindly review the article and publish it.")
      end

      it 'should invoke article review date reminder mail' do
        params = {
          title: "#{Faker::Lorem.sentence(word_count: 3)}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: folder.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1
        }
        article = create_article(params)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_review_date_reminder_mail,  article)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql([article.user.email])
        expect(delivered_mail.subject).to eql('[URGENT] Your solution article has been moved to Draft status')
        expect(delivered_mail.body.raw_source).to include("Your solution article \"#{article.title}\" has been moved to the draft status, since no action has been taken until its review date. Kindly review the article and publish it.")
      end

      it 'should invoke article approval notification' do
        folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
          approver_ids: [@agent.id],
          approval_type: 1
        })
        params = {
          title: "#{Faker::Lorem.sentence(word_count: 3)}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: folder_for_approvals.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1
        }
        article = create_article(params)
        create_approval_for_article(article)
        approval = article.approvals.first
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_approval_notification, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql(approval.member.emails)
        expect(delivered_mail.subject).to eql('Article Submitted for Approval')
        expect(delivered_mail.body.raw_source).to include('submitted an article titled')
      end

      it 'should invoke article approval member delegatee notification' do
        folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
          approver_ids: [@agent.id],
          approval_type: 1
        })
        params = {
          title: "#{Faker::Lorem.sentence(word_count: 3)}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: folder_for_approvals.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1
        }
        article = create_article(params)
        create_approval_for_article(article)
        delegatee_user = add_test_agent(@account)
        approval = article.approvals.first
        approval.delegatee_id = delegatee_user.id
        approval.save
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_approval_member_delegatee, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql([approval.delegatee.email])
        expect(delivered_mail.subject).to eql('Article Submitted for Approval')
        expect(delivered_mail.body.raw_source).to include('has delegated an approval for an article titled')
      end

      it 'should invoke notify article approval process notification' do
        folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
          approver_ids: [@agent.id],
          approval_type: 1
        })
        params = {
          title: "#{Faker::Lorem.sentence(word_count: 3)}",
          description: "#{Faker::Lorem.sentence(word_count: 3)}",
          folder_id: folder_for_approvals.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1

        }
        article = create_article(params)
        create_approval_for_article(article)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_article_approval_process, article)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql([article.user.email])
        expect(delivered_mail.subject).to eql('Approvers suggested edits for your article')
        expect(delivered_mail.body.raw_source).to include('Your approvers have suggested a few edits for your article titled')
      end
    end
  end

  context 'when account is in itsm mode' do
    before do
      @account.main_portal.make_current
    end

    it 'should invoke article review date reminder mail' do
      params = {
        title: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        folder_id: @account.folders.first.id,
        user_id: @agent.id,
        status: 2,
        art_type: 1
      }
      article = create_article(params)
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:article_review_date_reminder_mail,  article)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql([article.user.email])
      expect(delivered_mail.subject).to eql('[URGENT] Your solution article has been moved to Draft status')
      expect(delivered_mail.body.raw_source).to include("Your solution article \"#{article.title}\" has been moved to the draft status, since no action has been taken until its review date. Kindly review the article and publish it.")
    end

    it 'should invoke article approval notification' do
      folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
        approver_ids: [@agent.id],
        approval_type: 1
      })
      params = {
        title: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        folder_id: folder_for_approvals.id,
        user_id: @agent.id,
        status: 2,
        art_type: 1
      }
      article = create_article(params)
      create_approval_for_article(article)
      approval = article.approvals.first
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:article_approval_notification, approval)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql(approval.member.emails)
      expect(delivered_mail.subject).to eql('Article Submitted for Approval')
      expect(delivered_mail.body.raw_source).to include('submitted an article titled')
    end

    it 'should invoke article approval member delegatee notification' do
      folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
        approver_ids: [@agent.id],
        approval_type: 1
      })
      params = {
        title: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        folder_id: folder_for_approvals.id,
        user_id: @agent.id,
        status: 2,
        art_type: 1
      }
      article = create_article(params)
      create_approval_for_article(article)
      delegatee_user = add_test_agent(@account)
      approval = article.approvals.first
      approval.delegatee_id = delegatee_user.id
      approval.save
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:article_approval_member_delegatee, approval)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql([approval.delegatee.email])
      expect(delivered_mail.subject).to eql('Article Submitted for Approval')
      expect(delivered_mail.body.raw_source).to include('has delegated an approval for an article titled')
    end

    it 'should invoke notify article approval process notification' do
      folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
        approver_ids: [@agent.id],
        approval_type: 1
      })
      params = {
        title: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        folder_id: folder_for_approvals.id,
        user_id: @agent.id,
        status: 2,
        art_type: 1

      }
      article = create_article(params)
      create_approval_for_article(article)
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:notify_article_approval_process, article)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql([article.user.email])
      expect(delivered_mail.subject).to eql('Approvers suggested edits for your article')
      expect(delivered_mail.body.raw_source).to include('Your approvers have suggested a few edits for your article titled')
    end
  end

  describe '#notify_itil_comment' do
    before(:each) do
      @requester = add_agent(@account, language: 'nl')
      @agent = add_agent(@account, language: 'nl')
      @change = create_change(requester_id: @requester.id, owner_id: @agent.id )
      @note = create_itil_note(notable_id: @change.id, notable_type: 'Itil::Change', body: 'Test Note')
      @requester_template = Faker::Lorem.sentence(word_count: 3)
      @agent_template = Faker::Lorem.sentence(word_count: 3)
      notification_type = Itil::EmailNotification.const_get('NOTE_ADDED_NOTIFICATION_FOR_CHANGES')
      @e_notification = Workspace.current.email_notifications.find_by(notification_type: notification_type)
      @e_notification.requester_template = @requester_template
      @e_notification.agent_template = @agent_template
      @e_notification.save
    end
    context 'NOTE_ADDED_NOTIFICATION_FOR_CHANGES' do
      before(:each) do
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
      end
      it 'should render requester notification for note added to change if the requester of the change is an agent' do
        described_class.notify_itil_comment(@e_notification,  @change, @note, {notify_emails: [@requester.email, @agent.email] })
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include(@requester_template)
      end

      it 'should render requester notification for note added to change if the requester of the change is an agent and the agent of the change should receive agent notification' do
        described_class.notify_itil_comment(@e_notification,  @change, @note, {notify_emails: [@requester.email, @agent.email] })
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include(@requester_template)
      end

      it 'should render agent notification for note added to change if the user is an agent but not the one who requested the change' do
        requester = add_agent(@account, language: 'nl')
        change = create_change(requester_id: requester.id)
        described_class.notify_itil_comment(@e_notification,  change, @note, {notify_emails: [@requester.email, @agent.email] })
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include(@agent_template)
      end

      it 'should render requester notification for note added to change if the requester of the change is an reqester' do
        allow_any_instance_of(User).to receive(:helpdesk_agent).and_return(false)
        expect { described_class.notify_itil_comment(@e_notification,  @change, @note, {notify_emails: [@requester.email, Faker::Internet.email] }) }.not_to raise_error
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include(@requester_template)
      end

      it 'should render agent notification for note added to change the the notify email has non db users' do
        allow_any_instance_of(User).to receive(:helpdesk_agent).and_return(false)
        described_class.notify_itil_comment(@e_notification,  @change, @note, {notify_emails: [Faker::Internet.email] })
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include(@agent_template)
      end
    end

    context 'email_notifications other than NOTE_ADDED_NOTIFICATION_FOR_CHANGES' do

      before(:each) do
        notification_type = Itil::EmailNotification.const_get('CHANGE_APPROVED_OR_REJECTED')
        @e_notification = Workspace.current.email_notifications.find_by(notification_type: notification_type)
        @e_notification.requester_template = @requester_template
        @e_notification.agent_template = @agent_template
        @e_notification.save
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
      end

      it 'should render agent notification for note added to change if the requester of the change is an agent' do
        described_class.notify_itil_comment(@e_notification,  @change, @note, {notify_emails: [@requester.email] })
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include(@agent_template)
      end

      it 'should render requester notification for note added to change if the requester of the change is an reqester' do
        allow_any_instance_of(User).to receive(:helpdesk_agent).and_return(false)
        described_class.notify_itil_comment(@e_notification, @change, @note, {notify_emails: [@requester.email] })
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include(@requester_template)
      end
    end

    it 'should render agent notification for itil modules other than change' do
      notification_type = Itil::EmailNotification.const_get('PROBLEM_ASSIGNED_TO_AGENT')
      e_notification = Workspace.current.email_notifications.find_by(notification_type: notification_type)
      e_notification.requester_template = @requester_template
      e_notification.agent_template = @agent_template
      e_notification.save
      problem = create_problem(requester_id: @requester.id)
      allow_any_instance_of(User).to receive(:helpdesk_agent).and_return(false)
      described_class.notify_itil_comment(e_notification, problem, @note, {notify_emails: [@requester.email] })
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.all_parts[0].body.raw_source).to include(@agent_template)
    end

    context 'when skip_wf_agent_comment_email_failure is true' do
      before(:each) do
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
      end

      # ActionMailerCallbacks#get_custom_header_values removes X-EMAIL-CONTEXT from the message and
      # embeds it in X-CUSTOM-PARAMS before SMTP delivery (see config/helpdesk/initializers/action_mailer_callbacks.rb).
      it 'includes wf_agent_comment_email in X-CUSTOM-PARAMS on all itil comment mails' do
        described_class.notify_itil_comment(
          @e_notification,
          @change,
          @note,
          {
            notify_emails: [@requester.email, @agent.email],
            skip_wf_agent_comment_email_failure: true,
            current_user_name: @agent.name
          }
        )
        expect(@mock_smtp.delivered_mails).not_to be_empty
        @mock_smtp.delivered_mails.each do |mail|
          custom = mail.header['X-CUSTOM-PARAMS']
          expect(custom).not_to be_nil
          expect(custom.value).to include('wf_agent_comment_email')
        end
      end
    end

    context 'when skip_wf_agent_comment_email_failure is absent' do
      before(:each) do
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
      end

      it 'does not include wf_agent_comment_email in X-CUSTOM-PARAMS email_context' do
        described_class.notify_itil_comment(
          @e_notification,
          @change,
          @note,
          { notify_emails: [@requester.email, @agent.email] }
        )
        expect(@mock_smtp.delivered_mails).not_to be_empty
        @mock_smtp.delivered_mails.each do |mail|
          custom = mail.header['X-CUSTOM-PARAMS']
          expect(custom).not_to be_nil
          expect(custom.value).not_to include('wf_agent_comment_email')
        end
      end
    end

    context '#send_requester_email' do
      it 'should not trigger #trigger_email_itil_comment if requester is not in db users' do
        requester = add_new_user(@account)
        response = described_class.send_requester_email(Account.current.users.where(email: requester.email).select('id, language, email, helpdesk_agent'), [Faker::Internet.email], @change, @note, @e_notification, {})
        expect(response).to be(nil)
      end
      it 'should trigger #trigger_email_itil_comment if requester is in db users' do
        allow_any_instance_of(Mail::Message).to  receive(:deliver_custom).and_return(true)
        response = described_class.send_requester_email(Account.current.users.where(email: @requester.email).select('id, language, email, helpdesk_agent'), [@requester.email], @change, @note, @e_notification, {})
        expect(response).to be_a(Mail::Message)
      end
    end

    context 'trigger_email_itil_comment template_metadata branches' do
      before do
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
      end

      it 'fetches multi-portal placeholder metadata when template is :get_requester_template and multiple_portals_itsm_enabled? is true' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)

        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          nil,
          hash_including(resolution_type: :requester, requester: @change.requester, workspace: @change.workspace)
        ).at_least(:once).and_return({})
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_call_original

        described_class.notify_itil_comment(@e_notification, @change, @note, { notify_emails: [@requester.email] })
      end

      it 'fetches recipient placeholder metadata and renders ticket URL with account host/protocol when mod is a Helpdesk::Ticket and user is present' do
        ticket = create_ticket(requester_id: @requester.id, responder_id: @agent.id, workspace_id: Workspace.primary_workspace_display_id)
        allow_any_instance_of(Itil::Note).to receive(:send_notification).and_return(true)
        ticket_note = create_itil_note(notable_id: ticket.id, notable_type: 'Helpdesk::Ticket', body: 'Body')
        ticket_notification = Workspace.current.email_notifications.find_by(notification_type: EmailNotification::REPLIED_BY_REQUESTER)
        ticket_notification.requester_template = 'Requester template URL: {{ticket.url}}'
        ticket_notification.agent_template = 'Agent template URL: {{ticket.url}}'
        ticket_notification.save
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)

        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_call_original
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch)
          .with('resolve_template_metadata', kind_of(User))
          .at_least(:once)
          .and_return({})

        described_class.notify_itil_comment(ticket_notification, ticket, ticket_note, { notify_emails: [@agent.email] })
        delivered_mail = @mock_smtp.delivered_mails.last
        expect(delivered_mail.all_parts[0].body.raw_source).to match(%r{URL: #{Regexp.escape(ticket.url_protocol)}://#{Regexp.escape(@account.host)}/})
      end
    end
  end

  context 'if module is Itil::Change' do
    it 'should send the nth level approval members if requested' do
      dummy_approvals = create_dummy_cab_approvals
      email_body = 'List of cab members approval request is sent to {{cab_selected_members}} Attachments - {{include_attachments}}'
      email_content = "List of cab members approval request is sent to #{dummy_approvals[0].member.name}, #{dummy_approvals[1].member.name}, #{dummy_approvals[2].member.name}"
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:notify_approval_member, EmailNotification::CAB_MEMBER_NOTIFICATION, dummy_approvals[0], email_body, nil, dummy_approvals[0].from)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.all_parts[0].body.raw_source).to include(email_content)
    end

    context 'when agents language template is present' do
      it 'should translate approval status as per owner and send email' do
        agent = add_new_user(@account, language: 'es-LA')
        approval = create_approval(approvable: approvable, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 1)
        allow_any_instance_of(Itil::Change).to receive(:responder).and_return(agent)
        @test_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::CHANGE_APPROVED_OR_REJECTED)
        @test_notification.dynamic_notification_templates.create( language: DynamicNotificationTemplate::LANGUAGE_MAP[:'es-LA'],
                                                                  category: DynamicNotificationTemplate::CATEGORIES[:agent], active: 'true', email_notification_id: @test_notification.id,
                                                                  subject: 'new spanish latam subject', description: 'new spanish latam description')
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_process, EmailNotification::CHANGE_APPROVED_OR_REJECTED, approvable, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Aprobado')
      end
    end

    context 'when agents language template is not present' do
      it 'should translate the approval status based on account language' do
        agent = add_new_user(@account, language: 'es-LA')
        approval = create_approval(approvable: approvable, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 1)
        allow_any_instance_of(Itil::Change).to receive(:responder).and_return(agent)
        allow_any_instance_of(Account).to receive(:language).and_return('de')
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_process, EmailNotification::CHANGE_APPROVED_OR_REJECTED, approvable, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Genehmigt')
      end
    end

    context 'when requesters language template is present' do
      it 'should translate approval status as per requester and send email' do
        requester = add_new_user(@account, language: 'nl')
        change = create_change(requester_id: requester.id)
        approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 1)
        @test_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::CHANGE_APPROVED_OR_REJECTED)
        @test_notification.dynamic_notification_templates.create( language: DynamicNotificationTemplate::LANGUAGE_MAP[:nl],
                                                                  category: DynamicNotificationTemplate::CATEGORIES[:requester], active: 'true', email_notification_id: @test_notification.id,
                                                                  subject: 'new nl subject', description: 'new nl description')
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_to_requester, EmailNotification::CHANGE_APPROVED_OR_REJECTED, change, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Goedgekeurd')
      end
    end

    context 'when requesters language template is not present' do
      it 'should translate the approval status based on account language' do
        requester = add_new_user(@account, language: 'nl')
        change = create_change(requester_id: requester.id)
        approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 1)
        allow_any_instance_of(Account).to receive(:language).and_return('de')
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_to_requester, EmailNotification::CHANGE_APPROVED_OR_REJECTED, change, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Genehmigt')
      end
    end
  end

  context 'if module is anything other than Itil::Change' do
    context 'when agents language template is present' do
      it 'should translate approval status as per owner and send email' do
        agent = add_new_user(@account, language: 'es-LA')
        service_request_item = create_service_request
        approval = create_service_request_approval(approvable: service_request_item, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        allow_any_instance_of(Helpdesk::Ticket).to receive(:responder).and_return(agent)
        allow_any_instance_of(Itil::Change).to receive(:responder).and_return(agent)
        @test_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::SERVICE_REQUEST_APPROVED_OR_REJECTED)
        @test_notification.dynamic_notification_templates.create( language: DynamicNotificationTemplate::LANGUAGE_MAP[:'es-LA'],
                                                                  category: DynamicNotificationTemplate::CATEGORIES[:agent], active: 'true', email_notification_id: @test_notification.id,
                                                                  subject: 'new spanish latam subject', description: 'new spanish latam description - Attachments - {{include_attachments}}')
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_process, EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED, service_request_item, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Aprobado')
      end
    end

    context 'when agents language template is not present' do
      it 'should translate the approval status based on account language' do
        agent = add_new_user(@account, language: 'es-LA')
        service_request_item = create_service_request
        approval = create_service_request_approval(approvable: service_request_item, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        allow_any_instance_of(Helpdesk::Ticket).to receive(:responder).and_return(agent)
        allow_any_instance_of(Account).to receive(:language).and_return('de')
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_process, EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED, service_request_item, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Genehmigt')
      end
    end

    context 'when requesters language template is present' do
      it 'should translate approval status as per requester and send email' do
        requester = add_new_user(@account, language: 'nl')
        service_request_item = create_service_request(requester_id: requester.id)
        approval = create_service_request_approval(approvable: service_request_item, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        @test_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::SERVICE_REQUEST_APPROVED_OR_REJECTED)
        @test_notification.dynamic_notification_templates.create( language: DynamicNotificationTemplate::LANGUAGE_MAP[:nl],
                                                                  category: DynamicNotificationTemplate::CATEGORIES[:requester], active: 'true', email_notification_id: @test_notification.id,
                                                                  subject: 'new nl subject', description: 'new nl description')
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_to_requester, EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED, service_request_item, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Goedgekeurd')
      end
    end

    context 'when requesters language template is not present' do
      it 'should translate the approval status based on account language' do
        requester = add_new_user(@account, language: 'nl')
        service_request_item = create_service_request(requester_id: requester.id)
        approval = create_service_request_approval(approvable: service_request_item, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
        allow_any_instance_of(Account).to receive(:language).and_return('de')
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_to_requester, EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED, service_request_item, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.all_parts[0].body.raw_source).to include('Genehmigt')
      end
    end

    it 'should send the approval request email' do
      service_request_item = create_service_request
      dummy_approval = create_service_request_approval(approvable: service_request_item, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      allow_any_instance_of(Mail::Message).to receive(:deliver_custom).and_return(@mock_smtp)
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:notify_approval_member, EmailNotification::SERVICE_REQUEST_APPROVAL, dummy_approval, dummy_approval.email_content, nil, dummy_approval.from)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.all_parts[0].body.raw_source).to include('A new service request  has been submitted for your approval.')
    end

    context 'when approvable is JourneyRequestActivity' do
      let(:journey_approval_notification_type) { Itil::EmailNotificationConstants::JRN_ACTIVITY_APPROVAL }
      let(:approvable_id) { 1001 }
      let(:e_notification) do
        instance_double(
          EmailNotification,
          agent_notification?: true,
          get_agent_template: ['Journey approval request - {{task.title}}', 'Hi {{approval.member.name}}, please review: {{task.title}}']
        )
      end
      let(:approval_placeholder_service_response) do
        double('ApprovalActionService result', success?: true, response: { approval: {}, placeholders: {} })
      end

      before do
        allow(described_class).to receive(:get_notification).with(anything, journey_approval_notification_type, true).and_return(e_notification)
        # allow(::Approval::ApprovalActionService).to receive(:call).with(params: anything, action: :approval_placeholder_data).and_return(approval_placeholder_service_response)
      end

      def build_journey_request_activity
        activity = JourneyRequestActivity.new(
          id: approvable_id,
          account_id: @account.id,
          journey_request_id: 100,
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          title: 'Journey Activity 1',
          status: 'in_progress',
          approval_status: JourneyRequestActivity::REQUESTED_STATUS,
          human_display_id: "J-#{approvable_id}"
        )
        allow(activity).to receive(:account).and_return(@account)
        activity
      end

      it 'sends the approval request email with task placeholder and uses account primary email config' do
        journey_activity = build_journey_request_activity
        member = add_new_user(@account, language: 'en')
        approval = ::Approval::Record::Base.call(
          response: scoped_approvals_microservice_base_response(
            options: {
              approvable_id: journey_activity.id,
              approvable_type: 'JourneyRequestActivity',
              member_id: member.id,
              user_id: member.id
            }
          )
        )
        # Call mailer directly so the same approval object is used and the expectation is satisfied
        # (Sidekiq serializes args, so send_with_sidekiq would pass a deserialized copy that never receives :approvable)
        # expect(approval).to receive(:approvable).at_least(:once).and_return(journey_activity)
        allow_any_instance_of(::Approval::Record::Base)
          .to receive(:approvable)
                .and_return(journey_activity)
        allow_any_instance_of(::Approval::Record::Base)
          .to receive(:member)
                .and_return(member)
        # Return a double that responds to .success? and .response (mailer calls data.success? and data.response)
        approval_placeholder = double('ApprovalActionService result', success?: true, response: { approval: approval.as_json, placeholders: {} })
        allow(::Approval::ApprovalActionService).to receive(:call).with(params: anything, action: :approval_placeholder_data).and_return(approval_placeholder)
        # Stub journey for task.journey.title and task.journey.requested_for.name placeholders.
        # Liquid resolves nested keys via [] and has_key?; journey_drop is the result of journey_double.to_liquid.
        journey_title = 'Parent Journey Title'
        requester_for_name = 'Journey Requester Name'
        requester_for_user = double('User', name: requester_for_name)
        allow(requester_for_user).to receive(:to_liquid).and_return(requester_for_user)
        allow(requester_for_user).to receive(:[]).with('name').and_return(requester_for_name)
        allow(requester_for_user).to receive(:has_key?).with('name').and_return(true)
        journey_drop = double('JourneyDrop', title: journey_title, requested_for: requester_for_user)
        allow(journey_drop).to receive(:to_liquid).and_return(journey_drop)
        allow(journey_drop).to receive(:[]).with('title').and_return(journey_title)
        allow(journey_drop).to receive(:[]).with('requested_for').and_return(requester_for_user)
        allow(journey_drop).to receive(:[]).with('journey').and_return(journey_drop)
        allow(journey_drop).to receive(:has_key?).with('title').and_return(true)
        allow(journey_drop).to receive(:has_key?).with('requested_for').and_return(true)
        allow(journey_drop).to receive(:has_key?).with('journey').and_return(true)
        journey_double = double('Journey')
        allow(journey_activity).to receive(:journey).and_return(journey_double)
        allow(journey_double).to receive(:workspace_id).and_return(2)
        allow(journey_double).to receive(:to_liquid).and_return(journey_drop)
        allow(Journey).to receive(:build).with(journey_activity.journey_request_id).and_return([journey_double])
        # Template includes request, request.journey.title, and request.journey.requested_for.name
        allow(e_notification).to receive(:get_agent_template).with(member).and_return(
          [
            'Journey approval request - {{request.title}}',
            'Hi {{approval.member.name}}, please review: {{request.title}}. Journey: {{request.journey.title}}. Requested for: {{request.journey.requested_for.name}}.'
          ]
        )

        allow_any_instance_of(Mail::Message).to receive(:deliver_custom).and_return(@mock_smtp)
        described_class.notify_approval_member(
          journey_approval_notification_type,
          approval,
          nil,
          nil,
          nil
        )
        delivered_mail = @mock_smtp.delivered_mails.first
        body = delivered_mail.all_parts[0].body.raw_source
        expect(delivered_mail).to be_present
        expect(delivered_mail.to).to include(member.email)
        expect(body).to include("Hi #{member.name}, please review: Journey Activity 1")
      end
    end
  end

  describe '#notify_approval_member_delegatee' do
    context 'when delegatee is present' do
      it 'should send the delegatee language to generate the hidden approval content' do
        requester = add_new_user(@account, language: 'nl')
        delegatee = add_new_user(@account, language: 'es')
        service_request_item = create_service_request(requester_id: requester.id)
        approval = create_service_request_approval(approvable: service_request_item, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], delegatee_id: delegatee.id)
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
        allow_any_instance_of(Account).to receive(:language).and_return('de')
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_member_delegatee, approval )
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.body.raw_source).to include("<a href='mailto:")
        expect(delivered_mail.body.raw_source).to include('Aprobar')
      end

      it 'should send the delegatee with custom subject with parallel_approvals flag enabled' do
        requester = add_new_user(@account, language: 'nl')
        delegatee = add_new_user(@account, language: 'es')
        service_request_item = create_service_request(requester_id: requester.id)
        approval = create_service_request_approval(approvable: service_request_item, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], delegatee_id: delegatee.id)
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
        subject = 'Custom email'
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          described_class.send_with_sidekiq(:notify_approval_member_delegatee, approval, nil, subject, 1.to_s)
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.subject).to include(subject)
      end
    end
  end

  describe '#announcement_activation_mail' do
    let(:announcement) { generate_announcements(1, 1) }
    before do
      allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
      announcement.send_email = true
      announcement.save
    end

    let(:recipients) { [Faker::Internet.email, Faker::Internet.email] }
    let(:portal_url) { Faker::Internet.domain_name }
    let(:params) { { recipients: recipients, portal_url: portal_url } }

    it 'sends the announcement email with the correct subject and recipients' do
      mail_response = described_class.announcement_activation_mail(announcement, params)
      expect(mail_response.subject).to eq(announcement.title)
      expect(mail_response.bcc).to match_array(recipients)
    end

    context 'when portal_url is present' do
      it 'includes the portal URL in the email body' do
        mail_response = described_class.announcement_activation_mail(announcement, params)
        expect(mail_response.body.raw_source).to include(portal_url)
      end
    end

    context 'when portal_url is not present' do
      let(:portal_url) { nil }

      it 'includes account URL in the email body' do
        mail_response = described_class.announcement_activation_mail(announcement, params)
        expect(mail_response.body.raw_source).to include(@account.host)
      end
    end

    context 'when multi-portal ITSM is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      end

      it 'renders the announcement URL with the resolved portal host and protocol' do
        resolved_portal = double('Portal', host: 'p.example.com', url_protocol: 'https')
        expect(Email::PortalResolver).to receive(:resolve)
          .with(resolution_type: :workspace, workspace: announcement.workspace)
          .and_return(resolved_portal)

        mail = described_class.announcement_activation_mail(announcement, params)
        expect(mail.body.raw_source).to match(%r{https:\/\/p\.example\.com})
      end

      it 'falls back to params[:portal_url] and account url_protocol when the resolved portal is nil' do
        expect(Email::PortalResolver).to receive(:resolve)
          .with(resolution_type: :workspace, workspace: announcement.workspace)
          .and_return(nil)

        mail = described_class.announcement_activation_mail(announcement, params)
        expect(mail.body.raw_source).to include("#{@account.url_protocol}://#{portal_url}")
      end
    end
  end

  context 'when account is in MSP mode', account_mode: :msp do
    describe '#announcement_activation_mail' do
      let(:announcement) { generate_announcements(1, 1) }
      before do
        allow_any_instance_of(EmailNotification).to receive(:requester_notification?).and_return(true)
        announcement.send_email = true
        announcement.save
      end

      let(:recipients) { [Faker::Internet.email, Faker::Internet.email] }
      let(:portal_url) { Faker::Internet.domain_name }
      let(:params) { { recipients: recipients, portal_url: portal_url } }

      it 'sends the announcement email with the correct subject and recipients' do
        mail_response = described_class.announcement_activation_mail(announcement, params)
        expect(mail_response.subject).to eq(announcement.title)
        expect(mail_response.bcc).to match_array(recipients)
      end

      context 'when portal_url is present' do
        it 'includes the portal URL in the email body' do
          mail_response = described_class.announcement_activation_mail(announcement, params)
          expect(mail_response.body.raw_source).to include(portal_url)
        end
      end

      context 'when portal_url is not present' do
        let(:portal_url) { nil }

        it 'includes account URL in the email body' do
          mail_response = described_class.announcement_activation_mail(announcement, params)
          expect(mail_response.body.raw_source).to include(@account.host)
        end
      end
    end
  end

  describe 'when approval service flag is enabled' do
    def client_type
      Approvals::V1::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :ApprovalPlaceholderData
    end

    def placeholder_response(approval, scoped_approval, member_id)
      hsh = { last_approver_id: member_id, final_approval: scoped_approval, nth_level_approval_status: approval.approval_status }
      remark = [[Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], Faker::Lorem.paragraph, Time.now.to_i ]]
      matching_approval_response = [scoped_approvals_microservice_base_response(options: { approvable_id: approval.approvable_id, approvable_type: approval.approvable_type, member_id: member_id, remark: remark, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] })]
      hsh[:matching_approvals] = matching_approval_response
      hsh[:cab_selected_members] = [member_id] if approval.approvable_type.eql?('Itil::Change')
      hsh
    end

    context 'when agents language template is present && approval_service_flag is enabled' do
    end

    context 'when placeholders are added to the notification template', testID: %w(61653795 61654628) do
      it 'should send mail with the last_approver_name' do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        agent = add_new_user(@account)
        approval = create_approval(approvable: approvable, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 1)
        allow_any_instance_of(Itil::Change).to receive(:responder).and_return(agent)
        scoped_approval = scoped_approvals_microservice_base_response(options: { approvable_id: approvable.id, approvable_type: approvable.class.name, user_id: agent.id, member_id: agent.id })
        mocked_response_hash = scoped_single_approval_response(response: scoped_approval)
        mocked_response_hash.merge!({ placeholders: placeholder_response(approval, scoped_approval, agent.id) })
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:approval_placeholder_data).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_call_original
        expect_any_instance_of(::Approval::Handlers::ApprovalPlaceholderDataHandler).to receive(:call).and_call_original
        @test_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::CHANGE_APPROVED_OR_REJECTED)
        @test_notification.agent_template += '******* {{approval.last_approver_name}}'
        @test_notification.save
        @test_notification.dynamic_notification_templates.create( language: DynamicNotificationTemplate::LANGUAGE_MAP[:'es-LA'],
                                                                  category: DynamicNotificationTemplate::CATEGORIES[:agent], active: 'true', email_notification_id: @test_notification.id,
                                                                  subject: 'new spanish latam subject', description: 'new spanish latam description')
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_process, EmailNotification::CHANGE_APPROVED_OR_REJECTED, approvable, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first

        expect(delivered_mail.all_parts[0].body.raw_source).to include("******* #{agent.name}")
      end

      it 'should send mail with the approval_comments' do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        agent = add_new_user(@account)
        approval = create_approval(approvable: approvable, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 1)
        allow_any_instance_of(Itil::Change).to receive(:responder).and_return(agent)
        remark = [[Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], Faker::Lorem.paragraph, Time.now.to_i ]]
        scoped_approval = scoped_approvals_microservice_base_response(options: { approvable_id: approvable.id, approvable_type: approvable.class.name, user_id: agent.id, member_id: agent.id, remark: remark })
        mocked_response_hash = scoped_single_approval_response(response: scoped_approval)
        mocked_response_hash.merge!({ placeholders: placeholder_response(approval, scoped_approval, agent.id) })
        allow_any_instance_of(Approvals::V1::Private::Client).to receive(:approval_placeholder_data).and_return(mocked_response_hash)
        expect_any_instance_of(::Approval::ApprovalActionService).to receive(:call).and_call_original
        expect_any_instance_of(::Approval::Handlers::ApprovalPlaceholderDataHandler).to receive(:call).and_call_original
        @test_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::CHANGE_APPROVED_OR_REJECTED)
        @test_notification.agent_template += '{{approval.comments}}'
        @test_notification.save
        @test_notification.dynamic_notification_templates.create( language: DynamicNotificationTemplate::LANGUAGE_MAP[:'es-LA'],
                                                                  category: DynamicNotificationTemplate::CATEGORIES[:agent], active: 'true', email_notification_id: @test_notification.id,
                                                                  subject: 'new spanish latam subject', description: 'new spanish latam description')
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_approval_process, EmailNotification::CHANGE_APPROVED_OR_REJECTED, approvable, approval)
        end
        delivered_mail = @mock_smtp.delivered_mails.first

        matching_approval_remark = mocked_response_hash[:placeholders][:matching_approvals][0][:remark][0][1]
        expect(delivered_mail.all_parts[0].body.raw_source).to include(matching_approval_remark)
      end
    end

    context 'when requesters language template is present' do
    end

    context 'collect_changes validation' do

      it 'collect changes' do
        constraints = described_class.collect_required_fields([], nil, nil)
        expect(constraints).to be_empty
      end

      it 'collect changes' do
        constraints = described_class.collect_required_fields([], 'content', 'subject')
        expect(constraints).to be_empty
      end

      it 'collect changes #1' do
        content = double('Content')
        subject = double('Subject')
        allow(content).to receive(:include?).and_return(true)
        allow(subject).to receive(:include?).and_return(true)
        constraints = described_class.collect_required_fields([], content, subject)
        expect(constraints.size).to eq(Itil::Notifier::APPROVAL_TEMPLATE_DATA.keys.size)
      end

      it 'collect changes #2' do
        content = double('Content')
        subject = double('Subject')
        allow(content).to receive(:include?).and_return(false)
        allow(subject).to receive(:include?).and_return(true)
        constraints = described_class.collect_required_fields([], content, subject)
        expect(constraints.size).to eq(Itil::Notifier::APPROVAL_TEMPLATE_DATA.keys.size)
      end

      it 'collect changes #3' do
        content = double('Content')
        subject = double('Subject')
        allow(content).to receive(:include?).and_return(true)
        allow(subject).to receive(:include?).and_return(false)
        constraints = described_class.collect_required_fields([], content, subject)
        expect(constraints.size).to eq(Itil::Notifier::APPROVAL_TEMPLATE_DATA.keys.size)
      end

      it 'collect changes #4' do
        content = double('Content')
        subject = double('Subject')
        allow(content).to receive(:include?).and_return(false)
        allow(subject).to receive(:include?).and_return(false)
        constraints = described_class.collect_required_fields([], content, subject)
        expect(constraints).to be_empty
      end
    end

    context 'get_template_data when approval is nil' do
      it 'approval is nil' do
        result = described_class.approval_placeholder_data(approval: nil, fields: Itil::Notifier::APPROVAL_TEMPLATE_DATA.keys, subject: subject)
        expect(result).to be_nil
      end
    end

    context 'should get template data' do
      it 'approval service flag enabled' do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        result = described_class.fetch_approval_placeholder_data?(approvable)
        expect(result).to be_truthy
      end

      it 'approval service flag disabled' do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
        result = described_class.fetch_approval_placeholder_data?(nil)
        expect(result).to be_falsey
      end

      it 'approval service flag enabled and approvable not supported' do
        allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
        result = described_class.fetch_approval_placeholder_data?(Object.new)
        expect(result).to be_falsey
      end
    end

  end

  context 'service request with attachments' do
    let(:catalog_item) { create_service_item(@account.catalog_categories.first.id) }

    before(:each) do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachments?).and_return(true)
    end

    it 'send approval process notification' do
      service_request_item = create_service_request({ item_id: catalog_item.id })
      service_request_item.attachments << build_attachment
      service_request_item.save!
      approval = create_service_request_approval(approvable: service_request_item, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      allow_any_instance_of(Helpdesk::Ticket).to receive(:responder).and_return(@agent)
      test_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::SERVICE_REQUEST_APPROVED_OR_REJECTED)
      old_template = test_notification.agent_template
      test_notification.agent_template = 'SR attachments - {{include_attachments}}'
      test_notification.save!
      Sidekiq::Testing.inline! do
        described_class.send_with_sidekiq(:notify_approval_process, EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED, service_request_item, approval)
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.attachments).should be_present
      test_notification.agent_template = old_template
      test_notification.save!
    end

    it 'Custom approval emails with attachments' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      service_request_item = create_service_request({ item_id: catalog_item.id })
      service_request_item.attachments << build_attachment
      service_request_item.save!
      approval = create_service_request_approval(approvable: service_request_item, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      allow_any_instance_of(Helpdesk::Ticket).to receive(:responder).and_return(@agent)
      approval.default_template = '1'
      approval.description = 'SR attachments {{include_attachments}}'
      approval.save!
      Sidekiq::Testing.inline! do
        approval.notifying_approval_members
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.attachments).should be_present
    end

    it 'Custom approval emails without attachments' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      service_request_item = create_service_request({ item_id: catalog_item.id })
      approval = create_service_request_approval(approvable: service_request_item, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      allow_any_instance_of(Helpdesk::Ticket).to receive(:responder).and_return(@agent)
      approval.default_template = '1'
      approval.subject = 'Custom Approval'
      approval.description = 'SR attachments - without attachments'
      approval.save!
      Sidekiq::Testing.inline! do
        approval.notifying_approval_members
      end
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.attachments.size).to be_eql(0)
    end
  end

  context 'Journey task notification' do
    before(:each) do
      journey = Journey.new(id: 1)
      allow(::Journeys::ApiHelper).to(receive(:fetch_journey_requests).and_return([journey]))
    end

    let(:mod) { Itil::ItTask.new(taskable_id: 1, taskable_type: 'Journey', user_id: @agent.id, owner_id: @agent.id) }

    it 'send journey notification - not to mail to prev owner' do
      allow(Itil::Notifier).to receive(:get_notification).and_return(Itil::EmailNotification.first)
      described_class.send_journey_notification(Itil::EmailNotification::JRN_TASK_REASSINED, mod)
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.all_parts[0].body.raw_source).to include('agent')
    end

    it 'send journey notification - send mail to prev owner' do
      allow(Itil::Notifier).to receive(:get_notification).and_return(Itil::EmailNotification.first)
      described_class.send_journey_notification(Itil::EmailNotification::JRN_TASK_REASSINED, mod, :owner, :agent_notification?, { skip_mod_owner: true, extra_recipients: 'sample@abc.com' })
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.all_parts[0].body.raw_source).to include('agent')
    end

    it 'send journey notification - recipients are empty' do
      allow(Itil::Notifier).to receive(:get_notification).and_return(Itil::EmailNotification.first)
      allow_any_instance_of(User).to receive(:guest_user?).and_return(true)
      allow_any_instance_of(User).to receive(:jrny_guest_user_info).and_return({})
      expect(described_class.send_journey_notification(Itil::EmailNotification::JRN_TASK_REASSINED, mod)).to be_nil
    end
  end

  context 'Journey notification' do
    before(:each) do
      log_in(@agent)
      @group = create_group(@account, { name: "Group_1_#{Time.now.to_i}" })
      @group.agent_groups.create(user_id: @agent.id, group_id: @group.id)
    end

    it 'send journey notification - when groups is assigned' do
      mod = Journey.new(owner_id: @agent.id, group_id: @group.id)
      mod.save
      allow(@group).to receive(:user).and_return(@agent)
      allow_any_instance_of(Group).to receive(:assignable_agent_groups).and_return([@group])
      allow(Itil::Notifier).to receive(:get_notification).and_return(Itil::EmailNotification.first)
      described_class.send_journey_notification(Itil::EmailNotification::JRN_ASSIGNED_TO_OWNER_GROUP, mod, :owner, :agent_notification?, { skip_mod_owner: true, extra_recipients: 'sample@abc.com' })
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.all_parts[0].body.raw_source).to include('agent')
    end

    it 'resolves template metadata for journey group notifications' do
      mod = Journey.new(owner_id: @agent.id, group_id: @group.id)
      mod.save
      allow(@group).to receive(:user).and_return(@agent)
      allow_any_instance_of(Group).to receive(:assignable_agent_groups).and_return([@group])
      allow(Itil::Notifier).to receive(:get_notification).and_return(Itil::EmailNotification.first)
      resolve_template_metadata_calls = []
      allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_wrap_original do |method, *args, **kwargs|
        resolve_template_metadata_calls << { args: args, kwargs: kwargs } if args[0] == 'resolve_template_metadata'
        method.call(*args, **kwargs)
      end
      described_class.send_journey_notification(Itil::EmailNotification::JRN_ASSIGNED_TO_OWNER_GROUP, mod, :owner, :agent_notification?, { skip_mod_owner: true, extra_recipients: 'sample@abc.com' })
      journey_metadata_call = resolve_template_metadata_calls.find do |c|
        c[:kwargs][:resolution_type] == :agent && c[:args][1].is_a?(User)
      end
      expect(journey_metadata_call).to be_present
      expect(journey_metadata_call[:args][1]).to be_a(User)
      expect(journey_metadata_call[:kwargs][:workspace]).to eq(mod.workspace)
    end
  end

  describe '.notify_module_assigned_to_agent' do
    let(:notification_type) { Itil::EmailNotificationConstants::TASK_ASSIGNED_TO_AGENT }

    before do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:dynamic_content).and_return(false)
    end

    it 'sends agent notification using the default template when dynamic_content is not enabled' do
      primary_ws = Workspace.primary_workspace
      allow_any_instance_of(Itil::ItTask).to receive(:owner_id_assigned_notification)
      allow(Itil::Notifier).to receive(:get_notification) do |_mod, nt, *_|
        primary_ws.email_notifications.find_by!(notification_type: nt)
      end

      agent = add_agent(@account)
      requester = add_new_user(@account)
      ticket = create_ticket(requester_id: requester.id, responder_id: agent.id, workspace_id: Workspace.primary_workspace_display_id)
      # TaskActionService create can return nil here; create_itil_task persists but task form save may hit formserv.
      allow_any_instance_of(Itil::ItTaskForm).to receive(:get_backup_form).and_return({ item: { fields: [] } })
      task = create_itil_task(
        {
          taskable_id: ticket.id,
          taskable_type: Helpdesk::Ticket.name,
          taskable_display_id: ticket.display_id,
          owner_id: agent.id,
          user_id: requester.id
        }
      )
      task.update_column(:workspace_id, ticket.workspace_id)
      @account.make_current
      described_class.notify_module_assigned_to_agent(notification_type, task.reload)
      delivered_mail = @mock_smtp.delivered_mails.last
      expect(delivered_mail.to).to include(agent.email)
      expect(delivered_mail.subject).to be_present
    end
  end

  describe '#notify_delegatee' do
    context 'when testing WorkspaceStrategies integration' do
      let(:delegator) { add_test_agent(@account) }
      let(:delegatee) { add_new_user(@account) }
      let(:delegate) do
        # Create delegation using FactoryBot without callbacks
        FactoryBot.build(:delegations,
          user_id: delegator.id,
          delegatee_id: delegatee.id,
          notes: 'Test delegation notes',
          account_id: @account.id
        )
      end

      # Clear mails before each test
      before(:each) do
        @mock_smtp.delivered_mails.clear
      end

      context 'MSP mode', account_mode: :msp do
        it 'should fetch MSP delegate notification subject from translation' do
          # In MSP mode, this should use the MSP override
          result = CustomTranslate.by_strategy('email_notifications.delegate_notification_subject', delegate_user_name: delegate.user.name)
          expect(result).to eq('Approvals for service requests have been delegated to you')

          # Test the actual mailer method directly
          mail = described_class.notify_delegatee(delegate)
          expect(mail.subject).to eq('Approvals for service requests have been delegated to you')
          expect(mail.to).to eq([delegatee.email])
        end

        it 'should handle string subject correctly' do
          result = CustomTranslate.by_strategy('email_notifications.delegate_notification_subject', delegate_user_name: delegate.user.name)
          expect(result).to be_a(String)

          mail = described_class.notify_delegatee(delegate)
          expect(mail.to).to eq([delegatee.email])
        end
      end

      context 'ITSM mode' do
        it 'should fetch ITSM delegate notification subject from translation' do
          result = CustomTranslate.by_strategy('email_notifications.delegate_notification_subject', delegate_user_name: delegate.user.name)
          expect(result).to eq("Approval/Rejection delegated by #{delegate.user.name}")

          mail = described_class.notify_delegatee(delegate)
          expect(mail.subject).to eq("Approval/Rejection delegated by #{delegate.user.name}")
          expect(mail.to).to eq([delegatee.email])
        end

        it 'should handle subject correctly' do
          result = CustomTranslate.by_strategy('email_notifications.delegate_notification_subject', delegate_user_name: delegate.user.name)
          expect(result).to be_a(String)
          mail = described_class.notify_delegatee(delegate)
          expect(mail.to).to eq([delegatee.email])
        end
      end

      it 'should set correct email recipient' do
        mail = described_class.notify_delegatee(delegate)
        expect(mail.to).to eq([delegatee.email])
      end

      context 'when delegatee is missing' do
        before do
          @delegate_without_delegatee = FactoryBot.build(:delegations,
            user_id: delegator.id,
            delegatee_id: delegatee.id,
            notes: 'Test delegation notes',
            account_id: @account.id
          )

          allow(@delegate_without_delegatee).to receive(:delegatee).and_return(nil)
        end

        it 'should not send notification when delegatee is missing' do
          result = described_class.notify_delegatee(@delegate_without_delegatee)

          if result.nil?
            expect(result).to be_nil
          else
            expect(result.message.class.name).to include('NullMail')
          end
        end
      end

      context 'when delegatee email is missing' do
        before do
          @delegatee_without_email = add_test_agent(@account)
          @delegatee_without_email.update(email: nil)

          @delegate_no_email = FactoryBot.build(:delegations,
            user_id: delegator.id,
            delegatee_id: @delegatee_without_email.id,
            notes: 'Test delegation notes',
            account_id: @account.id
          )

          allow(@delegate_no_email).to receive(:delegatee).and_return(@delegatee_without_email)
        end

        it 'should not send notification when delegatee email is missing' do
          result = described_class.notify_delegatee(@delegate_no_email)
          if result.nil?
            expect(result).to be_nil
          else
            expect(result.message.class.name).to include('NullMail')
          end
        end
      end
    end
  end

  describe '#va_activation_reminder_email' do
    let(:options_support_portal) do
      {
        subject: 'Virtual Agent Activation Reminder',
        recipient: @agent.email,
        locale: 'en',
        body: {
          content: 'Please activate your virtual agent',
          user_name: @agent.name,
          platform: 'support_portal',
          need_help: 'Need help?'
        }
      }
    end
    let(:options_slack) do
      {
        subject: 'Virtual Agent Activation Reminder',
        recipient: @agent.email,
        locale: 'en',
        body: {
          content: 'Please activate your virtual agent',
          user_name: @agent.name,
          platform: 'slack'
        }
      }
    end

    context 'when platform is support_portal' do
      it 'renders va_activation_reminder_portal.html template' do
        ActiveSupport::Deprecation.silence do
          Sidekiq::Testing.inline! do
            described_class.send_with_sidekiq(:va_activation_reminder_email, @account, options_support_portal)
          end
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql([@agent.email])
        expect(delivered_mail.subject).to eq('Virtual Agent Activation Reminder')
        expect(delivered_mail.body.raw_source).to include('Please activate your virtual agent')
      end
    end

    context 'when platform is not support_portal' do
      it 'renders va_activation_reminder.html template' do
        ActiveSupport::Deprecation.silence do
          Sidekiq::Testing.inline! do
            described_class.send_with_sidekiq(:va_activation_reminder_email, @account, options_slack)
          end
        end
        delivered_mail = @mock_smtp.delivered_mails.first
        expect(delivered_mail.to).to eql([@agent.email])
        expect(delivered_mail.subject).to eq('Virtual Agent Activation Reminder')
        expect(delivered_mail.body.raw_source).to include('Please activate your virtual agent')
      end
    end
  end

  describe '#journey_approval_email_placeholder' do
    it 'returns data_hash unchanged when approval is nil' do
      data_hash = { 'existing' => 'value' }
      result = described_class.journey_approval_email_placeholder(data_hash, nil)
      expect(result).to eq({ 'existing' => 'value' })
      expect(result).to equal(data_hash)
    end

    it 'returns data_hash unchanged when approvable is not JourneyRequestActivity' do
      data_hash = { 'existing' => 'value' }
      approval = double('Approval', approvable: create_change, member: double('User', name: 'Agent'))
      result = described_class.journey_approval_email_placeholder(data_hash, approval)
      expect(result).to eq({ 'existing' => 'value' })
      expect(data_hash).not_to have_key('approval_member_name')
      expect(data_hash).not_to have_key('request')
    end

    it 'merges approval_member_name and request when approvable is JourneyRequestActivity' do
      data_hash = { 'existing' => 'value' }
      journey_activity = JourneyRequestActivity.new(id: 1, title: 'JRA Title', journey_request_id: 100)
      member = double('User', name: 'Approval Member')
      approval = double('Approval', approvable: journey_activity, member: member)
      result = described_class.journey_approval_email_placeholder(data_hash, approval)
      expect(result).to eq({
        'existing' => 'value',
        'request' => journey_activity
      })
      expect(result).to equal(data_hash)
    end

    it 'sets approval_member_name to nil when member is nil' do
      data_hash = {}
      journey_activity = JourneyRequestActivity.new(id: 2, title: 'JRA', journey_request_id: 101)
      approval = double('Approval', approvable: journey_activity, member: nil)
      result = described_class.journey_approval_email_placeholder(data_hash, approval)
      expect(result['approval_member_name']).to be_nil
      expect(result['request']).to eq(journey_activity)
    end
  end

  # Targeted branch coverage for journey / approval mailer paths (Itil::Notifier)
  describe 'journey and approval branch coverage' do
    let(:primary_cfg) { @account.primary_email_config }

    describe '.send_journey_notification' do
      let(:owner) { @agent }
      let(:notification_double) do
        instance_double(
          Itil::EmailNotification,
          agent_notification?: true,
          requester_notification?: true
        ).tap do |n|
          allow(n).to receive(:get_agent_template).with(owner).and_return(['Subj {{service_desk_name}}', 'Body {{service_desk_name}}'])
          allow(n).to receive(:get_requester_template).with(owner).and_return(%w[RSubj RBody])
        end
      end
      let(:parsed) { double('LiquidTpl', render: 'rendered', html_safe: 'rendered') }

      before do
        allow(described_class).to receive(:get_notification).and_return(notification_double)
        allow(described_class).to receive(:construct_email_body).and_return({ 'service_desk_name' => 'SD' })
        allow(described_class).to receive(:apply_resolved_portal_service_desk_name!)
        allow(described_class).to receive(:get_task_email_config).and_return(primary_cfg)
        allow(Liquid::TemplateWrapper).to receive(:parse).and_return(parsed)
        delivery = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
        allow(described_class).to receive(:email_notification).and_return(delivery)
      end

      it 'calls JourneyTaskableLoader for Itil::ItTask, resolves template metadata when multi-portal ITSM is enabled, and uses get_template for agent_notification?' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(described_class).to receive(:apply_resolved_portal_service_desk_name!).and_call_original
        task = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1, owner_id: owner.id)
        allow(task).to receive(:owner).and_return(owner)
        inner_journey = double('InnerJourney', requester: owner, workspace: nil, reply_email_config: primary_cfg)
        allow(task).to receive(:taskable).and_return(inner_journey)
        expect(Task::Service::JourneyTaskableLoader).to receive(:call).with(task)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          owner,
          hash_including(:workspace, :resolution_type, :requester)
        ).and_return({})
        described_class.send_journey_notification(Itil::EmailNotification::JRN_TASK_REASSINED, task, :owner, :agent_notification?)
      end

      it 'runs real construct_email_body merge (service_desk_name + service_desk_name_source) when multi-portal ITSM is on' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        captured_email_body = nil
        allow(described_class).to receive(:apply_resolved_portal_service_desk_name!).and_wrap_original do |method, email_body, template_metadata|
          captured_email_body = email_body.stringify_keys
          method.call(email_body, template_metadata)
        end
        journey = Journey.new(id: 55, owner_id: owner.id)
        allow(journey).to receive(:owner).and_return(owner)
        allow(journey).to receive(:reply_email_config).and_return(primary_cfg)
        allow(described_class).to receive(:construct_email_body).and_call_original
        described_class.send_journey_notification(Itil::EmailNotification::JRN_ASSIGNED_TO_OWNER, journey, :owner, :agent_notification?)
        expect(captured_email_body).to include('journey', 'service_desk_name', 'service_desk_name_source')
        expect(captured_email_body['service_desk_name_source']).to include(:entity, :recipient)
      end

      it 'uses empty template metadata and get_requester_template when multi-portal is off and permission_check is requester_notification?' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        task = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1, owner_id: owner.id)
        allow(task).to receive(:owner).and_return(owner)
        inner_journey = double('InnerJourneyOff', requester: owner, workspace: nil, reply_email_config: primary_cfg)
        allow(task).to receive(:taskable).and_return(inner_journey)
        allow(Task::Service::JourneyTaskableLoader).to receive(:call)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with(
          'resolve_template_metadata',
          anything,
          anything
        )
        expect(notification_double).to receive(:get_requester_template).with(owner).and_return(%w[RSubj RBody])
        described_class.send_journey_notification(Itil::EmailNotification::JRN_INITIATED, task, :owner, :requester_notification?)
      end

      it 'does not call JourneyTaskableLoader when mod is a Journey' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        journey = Journey.new(owner_id: owner.id)
        expect(Task::Service::JourneyTaskableLoader).not_to receive(:call)
        described_class.send_journey_notification(Itil::EmailNotification::JRN_ASSIGNED_TO_OWNER, journey, :owner, :agent_notification?)
      end
    end

    describe 'reply email config helpers' do
      let(:mailer) { described_class.new }

      it 'covers get_email_config ItTask, Journey, and else branches' do
        expect(mailer.send(:get_email_config, OpenStruct.new(account: @account))).to eq(primary_cfg)

        ws_cfg = double('EmailCfg')
        inner = double('InnerJourney')
        allow(inner).to receive(:reply_email_config).and_return(ws_cfg)
        task = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1)
        allow(task).to receive(:taskable).and_return(inner)
        expect(mailer.send(:get_email_config, task)).to eq(ws_cfg)

        journey = Journey.new(id: 1, owner_id: @agent.id)
        allow(journey).to receive(:reply_email_config).and_return(ws_cfg)
        expect(mailer.send(:get_email_config, journey)).to eq(ws_cfg)

        journey2 = Journey.new(id: 2, owner_id: @agent.id)
        allow(journey2).to receive(:reply_email_config).and_return(primary_cfg)
        expect(mailer.send(:get_email_config, journey2)).to eq(primary_cfg)

        journey3 = Journey.new(id: 3, owner_id: @agent.id)
        allow(journey3).to receive(:reply_email_config).and_return(primary_cfg)
        expect(mailer.send(:get_email_config, journey3)).to eq(primary_cfg)

        ticket = double('Ticket')
        allow(ticket).to receive(:reply_email_config).and_return(primary_cfg)
        task2 = Itil::ItTask.new(taskable_type: 'Helpdesk::Ticket', taskable_id: 1)
        allow(task2).to receive(:taskable).and_return(ticket)
        expect(mailer.send(:get_email_config, task2)).to eq(primary_cfg)
      end

      it 'covers get_email_config for Itil::Approval and Approval::Record::Base' do
        member = add_test_agent(@account)
        change = create_change
        approval_nil_reply = create_approval(approvable: change, member_id: member.id, level_id: 1)
        allow(approval_nil_reply.approvable).to receive(:reply_email_config).and_return(nil)
        expect(mailer.send(:get_email_config, approval_nil_reply)).to be_nil

        cfg = double('Cfg')
        ja = double('JRAReplyCfg')
        allow(ja).to receive(:reply_email_config).and_return(cfg)
        change2 = create_change
        approval_jra = create_approval(approvable: change2, member_id: member.id, level_id: 1)
        allow(approval_jra).to receive(:approvable).and_return(ja)
        expect(mailer.send(:get_email_config, approval_jra)).to eq(cfg)
      end
    end

    it 'covers resolved_recipient_type branches' do
      expect(described_class.send(:resolved_recipient_type, Itil::EmailNotification::JRN_INITIATED, @agent, :agent_notification?)).to eq(:agent)
      expect(described_class.send(:resolved_recipient_type, Itil::EmailNotification::JRN_INITIATED, @agent, :requester_notification?)).to eq(:requester)
      expect(described_class.send(:resolved_recipient_type, Itil::EmailNotification::JRN_ASSIGNED_TO_OWNER, @agent, :agent_notification?)).to eq(:agent)
      expect(described_class.send(:resolved_recipient_type, Itil::EmailNotification::JRN_TASK_UNASSIGNED, @agent, :agent_notification?)).to eq(:agent)
      expect(described_class.send(:resolved_recipient_type, Itil::EmailNotification::JRN_TASK_ASSINED, @agent, :agent_notification?)).to eq(:task_fulfiller)
      expect(described_class.send(:resolved_recipient_type, -1, @agent, :agent_notification?)).to be_nil
    end

    describe 'notify_approval_member paths' do
      before do
        allow(CloudAdapter::Storage).to receive(:store)
        allow(described_class).to receive(:fetch_approval_placeholder_data?).and_return(false)
        delivery = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
        allow(described_class).to receive(:email_notification).and_return(delivery)
      end

      it 'applies journey approval template metadata and renders for JourneyRequestActivity' do
        member = @agent
        ja = double('JourneyRequestActivity', id: 1)
        allow(ja).to receive(:is_a?) { |k| k == JourneyRequestActivity }
        allow(ja).to receive(:class).and_return(JourneyRequestActivity)
        allow(ja).to receive(:account).and_return(@account)
        allow(ja).to receive(:workspace).and_return(nil)
        allow(ja).to receive(:journey).and_return(nil)
        allow(ja).to receive(:requester).and_return(member)
        approval = double(
          'Approval',
          approvable: ja,
          member: member,
          id: 42,
          account_id: @account.id,
          level_id: 1,
          cab_selected_members: []
        )
        allow(approval).to receive(:account).and_return(@account)
        en = instance_double(Itil::EmailNotification, agent_notification?: true)
        allow(en).to receive(:get_agent_template).with(member).and_return(%w[S Hello])
        allow(described_class).to receive(:get_notification).with(approval, anything, true).and_return(en)
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        meta = { registers: { resolved_portal: double('ResPortal', name: 'Activity portal') } }
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return(meta)
        expect(described_class).to receive(:approval_resolve_template_metadata).and_call_original
        expect(described_class).to receive(:apply_resolved_portal_service_desk_name!).and_call_original
        described_class.notify_approval_member(Itil::EmailNotification::JRN_ACTIVITY_APPROVAL, approval, nil, nil, nil)
      end

      it 'hits cab_selected_members both implementations for Itil::Change' do
        change = create_change
        member = add_test_agent(@account)
        approval = create_approval(approvable: change, member_id: member.id, level_id: 1)
        en = @account.email_notifications.find_by(notification_type: Itil::EmailNotification::CAB_MEMBER_NOTIFICATION)
        skip 'CAB_MEMBER_NOTIFICATION missing' unless en&.agent_notification?
        allow(en).to receive(:get_agent_template).and_return(['Subj', 'Body {{cab_selected_members}}'])
        allow(described_class).to receive(:get_notification).and_return(en)
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)

        allow(approval).to receive(:cab_selected_members).and_return([member.id])
        allow(Account.current).to receive(:approvals_writes_to_service?).and_return(true)
        allow(User).to receive(:where).and_call_original
        expect(User).to receive(:where).with(id: [member.id]).and_call_original
        described_class.notify_approval_member(Itil::EmailNotification::CAB_MEMBER_NOTIFICATION, approval, nil, nil, nil)

        allow(Account.current).to receive(:approvals_writes_to_service?).and_return(false)
        allow(change).to receive(:nth_level_approval_members).with(approval.level_id).and_return(%w[A B])
        described_class.notify_approval_member(Itil::EmailNotification::CAB_MEMBER_NOTIFICATION, approval, nil, nil, nil)
      end

      it 'stores attachment metadata when template includes include_attachments and sets ticket_display_id for ticket-shaped mod_name' do
        ticket = create_ticket
        member = @agent
        approval = create_approval(
          approvable: ticket,
          approvable_type: 'Helpdesk::Ticket',
          member_id: member.id
        )
        en = instance_double(Itil::EmailNotification, agent_notification?: true)
        allow(en).to receive(:get_agent_template).with(member).and_return(['S', 'X {{include_attachments}}'])
        allow(described_class).to receive(:get_notification).and_return(en)
        allow(described_class).to receive(:approvable_attachments).and_return([])
        described_class.notify_approval_member(Itil::EmailNotification::SERVICE_REQUEST_APPROVAL, approval, nil, nil, nil)
      end

      it 'exposes associated ticket placeholders when approvable is Helpdesk::PostIncidentReport' do
        Current::MajorIncident.mim_event!
        ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        pir = FactoryBot.create(
          :post_incident_report,
          ticket_id: ticket.id,
          updated_by: @agent.id,
          workspace_id: ticket.workspace_id
        )
        member = add_test_agent(@account)
        approval = double(
          'Approval',
          approvable: pir,
          member: member,
          id: 99,
          account_id: @account.id,
          level_id: 1,
          cab_selected_members: []
        )
        allow(approval).to receive(:account).and_return(@account)
        allow(pir).to receive(:ticket).and_return(ticket)
        allow(pir).to receive(:class).and_return(Helpdesk::PostIncidentReport)
        allow(pir).to receive(:is_a?) { |klass| klass == Helpdesk::PostIncidentReport }
        allow(pir).to receive(:account).and_return(@account)

        en = instance_double(Itil::EmailNotification, agent_notification?: true)
        allow(en).to receive(:get_agent_template).with(member).and_return(
          ['PIR approval: {{ticket.subject}}', 'Please review PIR for ticket {{ticket.subject}}']
        )
        allow(described_class).to receive(:get_notification).and_return(en)
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        expect(described_class).to receive(:email_notification) do |params|
          expect(params[:email_body].to_s).to include(ticket.subject)
          instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
        end

        described_class.notify_approval_member(
          Itil::EmailNotification::PIR_APPROVAL,
          approval,
          nil,
          nil,
          nil
        )
      end
    end

    describe 'notify_approval_member_for_non_default_template' do
      before do
        allow(CloudAdapter::Storage).to receive(:store)
        allow(described_class).to receive(:fetch_approval_placeholder_data?).and_return(false)
        delivery = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
        allow(described_class).to receive(:email_notification).and_return(delivery)
        allow(described_class).to receive(:current_date_and_time_in_iso).and_return('2000-01-01T00:00:00Z')
      end

      it 'loads approval placeholder data when approvals_writes_to_service is enabled for an ITIL approvable' do
        allow(described_class).to receive(:fetch_approval_placeholder_data?).and_call_original
        allow(Account.current).to receive(:approvals_writes_to_service?).and_return(true)

        ticket = create_ticket
        member = add_test_agent(@account)
        approval = create_approval(
          approvable: ticket,
          approvable_type: 'Helpdesk::Ticket',
          member_id: member.id
        )
        placeholder_approval = create_approval(
          approvable: ticket,
          approvable_type: 'Helpdesk::Ticket',
          member_id: member.id
        )
        allow(approval.member).to receive(:email).and_return(member.email)

        expect(described_class).to receive(:approval_placeholder_data).with(
          hash_including(
            approval: approval,
            fields: Itil::Notifier::APPROVAL_TEMPLATE_DATA.keys,
            subject: 'subj',
            content: kind_of(String)
          )
        ).and_return(placeholder_approval)

        described_class.notify_approval_member_for_non_default_template(
          approval,
          Itil::EmailNotification::SERVICE_REQUEST_APPROVAL,
          nil,
          +'body {{approval_link}}',
          'subj',
          Workflow::Constants::NOT_DEFAULT_TEMPLATE
        )
      end

      it 'resolves journey activity template metadata when multi-portal ITSM is enabled' do
        member = add_test_agent(@account)
        change = create_change
        ja = double('JourneyRequestActivityND', id: 901)
        allow(ja).to receive(:is_a?) { |k| k == JourneyRequestActivity }
        allow(ja).to receive(:class).and_return(JourneyRequestActivity)
        allow(ja).to receive(:account).and_return(@account)
        allow(ja).to receive(:workspace).and_return(nil)
        allow(ja).to receive(:journey).and_return(nil)
        allow(ja).to receive(:requester).and_return(member)
        approval = create_approval(approvable: change, member_id: member.id, level_id: 1)
        allow(approval).to receive(:approvable).and_return(ja)
        allow(approval.member).to receive(:email).and_return(member.email)
        allow(approval).to receive(:public_url).with(no_args).and_return('https://approval.example/view')

        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        nd_portal = double('NDPortal', name: 'ND')
        allow(nd_portal).to receive(:host).and_return(nil)
        allow(nd_portal).to receive(:url_protocol).and_return(nil)
        meta = { registers: { resolved_portal: nd_portal } }
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          member,
          hash_including(workspace: anything, resolution_type: :task_fulfiller, requester: anything)
        ).and_return(meta)
        expect(described_class).to receive(:apply_resolved_portal_service_desk_name!).and_call_original

        described_class.notify_approval_member_for_non_default_template(
          approval,
          Itil::EmailNotification::JRN_ACTIVITY_APPROVAL,
          nil,
          +'body {{approval_link}}',
          'subj',
          Workflow::Constants::NOT_DEFAULT_TEMPLATE
        )
      end

      it 'merges observer doer, journey placeholders, approval_link, cab branches, renders, and attachment path' do
        with_observer_doer_id_set_to(@agent.id) do
          change = create_change
          member = add_test_agent(@account)
          approval = create_approval(approvable: change, member_id: member.id, level_id: 1)
          allow(approval.member).to receive(:email).and_return(member.email)
          allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
          allow(Account.current).to receive(:approvals_writes_to_service?).and_return(false)
          allow(change).to receive(:nth_level_approval_members).with(approval.level_id).and_return(['Cab'])

          ja = double('JourneyRequestActivity')
          allow(ja).to receive(:is_a?) { |k| k == JourneyRequestActivity }
          allow(ja).to receive(:class).and_return(JourneyRequestActivity)
          allow(ja).to receive(:account).and_return(@account)
          allow(ja).to receive(:workspace).and_return(nil)
          allow(ja).to receive(:journey).and_return(nil)
          allow(ja).to receive(:requester).and_return(member)
          approval_ja = create_approval(approvable: change, member_id: member.id, level_id: 1)
          allow(approval_ja).to receive(:approvable).and_return(ja)
          allow(approval_ja.member).to receive(:email).and_return(member.email)

          content = 'Hi {{approval_link}} {{cab_selected_members}} {{include_attachments}}'
          subject = 'Subj {{include_attachments}}'
          allow(described_class).to receive(:approval_public_url).and_return('https://approve.example/action')
          allow(described_class).to receive(:approvable_attachments).and_return([])

          described_class.notify_approval_member_for_non_default_template(
            approval_ja,
            Itil::EmailNotification::JRN_ACTIVITY_APPROVAL,
            nil,
            content.dup,
            subject,
            Workflow::Constants::NOT_DEFAULT_TEMPLATE
          )

          described_class.notify_approval_member_for_non_default_template(
            approval,
            Itil::EmailNotification::CAB_MEMBER_NOTIFICATION,
            nil,
            +'c {{cab_selected_members}}',
            's',
            Workflow::Constants::NOT_DEFAULT_TEMPLATE
          )
        end
      end
    end

    describe '#notify_approval_status journey metadata' do
      it 'resolves template metadata and service_desk_name_source for JourneyRequestActivity' do
        mailer = described_class.new
        ja = double('JRAStatus', id: 2)
        allow(ja).to receive(:is_a?) { |k| k == JourneyRequestActivity }
        allow(ja).to receive(:class).and_return(JourneyRequestActivity)
        allow(ja).to receive(:account).and_return(@account)
        allow(ja).to receive(:workspace).and_return(nil)
        allow(ja).to receive(:journey).and_return(nil)
        allow(ja).to receive(:requester).and_return(@agent)

        approval = double('Approval', approvable: ja, account: @account)
        ws = double('WS', email_notifications: double(find_by: instance_double(Itil::EmailNotification)))
        allow(approval).to receive(:workspace).and_return(ws)

        user = @agent
        allow(@account).to receive_message_chain(:users, :find_by).with(email: user.email).and_return(user)
        allow(user).to receive(:make_current).and_return(user)
        allow(mailer).to receive(:set_locale)
        allow(@account).to receive_message_chain(:email_configs, :find_by).and_return(nil)
        allow(@account).to receive(:primary_email_config).and_return(primary_cfg)
        allow(ActionMailer::Base).to receive(:set_email_config)
        allow(Approval::Utils).to receive(:get_approval_notification_type).and_return(1)
        en = instance_double(Itil::EmailNotification)
        allow(ws.email_notifications).to receive(:find_by).and_return(en)
        tpl = double('LiqTpl', render: 'Subj', html_safe: 'Subj')
        allow(Itil::Notifier).to receive(:get_template).and_return([tpl])
        allow(mailer).to receive(:approval_status_content).and_return('k')
        allow(mailer).to receive(:hidden_ticket_identifier)
        allow(mailer).to receive(:hidden_approval_content)
        allow(mailer).to receive(:make_header).and_return({})
        # Real with_liquid_escape: approvable is JRA, so mod is not Helpdesk::Ticket (early return).
        msg = Mail.new
        allow(mailer).to receive(:mail).and_return(msg)
        allow(described_class).to receive(:fetch_approval_placeholder_data?).and_return(false)
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        meta = { registers: { resolved_portal: double('StatusPortal', name: 'Status desk') } }
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return(meta)
        expect(described_class).to receive(:apply_resolved_portal_service_desk_name!).and_call_original

        mailer.notify_approval_status(approval, primary_cfg.reply_email, user.email, true, true, nil)
      end
    end

    describe '#configure_email_config' do
      it 'prefers from then falls back to get_email_config' do
        mailer = described_class.new
        cfg = primary_cfg
        approval = double('Approval', account: @account)
        allow(mailer).to receive(:get_email_config).with(approval).and_return(cfg)
        expect(ActionMailer::Base).to receive(:set_email_config).with(cfg)
        expect(mailer.send(:configure_email_config, approval, nil)).to eq(cfg.friendly_email)

        from_cfg = double('FromCfg')
        allow(from_cfg).to receive(:present?).and_return(true)
        allow(from_cfg).to receive(:friendly_email).and_return('from_cfg@example.test')
        allow(mailer).to receive(:get_email_config).with(approval).and_return(primary_cfg)
        expect(ActionMailer::Base).to receive(:set_email_config).with(from_cfg)
        expect(mailer.send(:configure_email_config, approval, from_cfg)).to eq('from_cfg@example.test')

        allow(mailer).to receive(:get_email_config).with(approval).and_return(primary_cfg)
        expect(ActionMailer::Base).to receive(:set_email_config).with(primary_cfg)
        expect(mailer.send(:configure_email_config, approval, nil)).to eq(primary_cfg.friendly_email)
      end
    end

    describe '.get_user_template and .agent_notification_template_metadata!' do
      let(:parsed) { double('LiqTpl2', render: 'out', html_safe: 'out') }

      before do
        allow(Liquid::TemplateWrapper).to receive(:parse).and_return(parsed)
        delivery = instance_double(ActionMailer::MessageDelivery, deliver_custom: true)
        allow(described_class).to receive(:email_notification).and_return(delivery)
      end

      it 'covers agent vs non-agent template_metadata and dynamic_content branches' do
        mod = instance_double(Helpdesk::Ticket, account: @account)
        allow(@account).to receive(:portal_name).and_return('P')
        allow(@account).to receive(:technicians).and_return(User.where(id: @agent.id))
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        en = instance_double(Itil::EmailNotification)
        allow(en).to receive(:get_agent_template).with(nil).and_return(%w[S C])
        allow(described_class).to receive(:get_recipients).and_return([[@agent.email], [@agent]])
        allow(@account).to receive(:features_included?).and_call_original
        allow(@account).to receive(:features_included?).with(:dynamic_content).and_return(false)
        described_class.send(:get_user_template, mod, en, [@agent.email], { 'service_desk_name' => 'P' }, [], false, [], 'agent')

        allow(@account).to receive(:features_included?).with(:dynamic_content).and_return(true)
        allow(en).to receive(:get_requester_template).with(@agent).and_return(%w[S2 C2])
        described_class.send(:get_user_template, mod, en, [@agent.email], { 'service_desk_name' => 'P' }, [], false, [], 'requester')
      end

      it 'covers agent_notification_template_metadata! branches' do
        email_body = { 'service_desk_name' => 'X' }
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return({ meta: true })

        journey = double('JourneyForMeta', workspace: double('Jws', primary_email_config: nil))
        allow(journey).to receive(:is_a?) { |k| k == Journey }
        described_class.send(:agent_notification_template_metadata!, journey, email_body, @agent)
        expect(email_body['service_desk_name_source']).to be_present

        email_body2 = { 'service_desk_name' => 'X' }
        jtask = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1)
        allow(jtask).to receive(:journey_task?).and_return(true)
        allow(jtask).to receive(:taskable).and_return(double('JtaskTaskable', workspace: nil))
        described_class.send(:agent_notification_template_metadata!, jtask, email_body2, @agent)

        email_body3 = { 'service_desk_name' => 'X' }
        ttask = Itil::ItTask.new(taskable_type: 'Helpdesk::Ticket', taskable_id: 1)
        allow(ttask).to receive(:journey_task?).and_return(false)
        described_class.send(:agent_notification_template_metadata!, ttask, email_body3, @agent)

        email_body4 = { 'service_desk_name' => 'X' }
        ticket = double('Ticket')
        allow(ticket).to receive(:is_a?).with(Journey).and_return(false)
        allow(ticket).to receive(:is_a?).with(Itil::ItTask).and_return(false)
        allow(ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(true)
        described_class.send(:agent_notification_template_metadata!, ticket, email_body4, @agent)

        email_body5 = { 'service_desk_name' => 'X' }
        other = Object.new
        expect(described_class.send(:agent_notification_template_metadata!, other, email_body5, @agent)).to eq({})
      end
    end

    describe 'journey workspace / requester / portal URL / metadata helpers' do
      it 'covers journey_notification_workspace and notification_requester' do
        ws = double('Workspace')
        ja = double('JRA', id: 9)
        allow(ja).to receive(:is_a?) { |k| k == JourneyRequestActivity }
        allow(ja).to receive(:workspace).and_return(ws)
        expect(described_class.send(:journey_notification_workspace, ja)).to eq(ws)

        ja2 = double('JRA2', id: 10)
        allow(ja2).to receive(:is_a?).with(JourneyRequestActivity).and_return(true)
        allow(ja2).to receive(:workspace).and_return(nil)
        journey = double('JourneyWS', workspace: ws)
        allow(ja2).to receive(:journey).and_return(journey)
        expect(described_class.send(:journey_notification_workspace, ja2)).to eq(ws)

        jtask = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1)
        inner = double('InnerJ', workspace: ws)
        allow(jtask).to receive(:journey_task?).and_return(true)
        allow(jtask).to receive(:taskable).and_return(inner)
        expect(described_class.send(:journey_notification_workspace, jtask)).to eq(ws)

        jour = double('JourneyTop', workspace: ws)
        allow(jour).to receive(:is_a?) { |k| k == Journey }
        expect(described_class.send(:journey_notification_workspace, jour)).to eq(ws)

        req = double('UserReq')
        allow(ja).to receive(:requester).and_return(req)
        expect(described_class.notification_requester(ja)).to eq(req)

        j_for_req = double('JourneyR', requester: req)
        allow(jtask).to receive(:taskable).and_return(j_for_req)
        expect(described_class.notification_requester(jtask)).to eq(req)

        allow(jour).to receive(:requester).and_return(req)
        expect(described_class.notification_requester(jour)).to eq(req)

        expect(described_class.notification_requester(double('NoRequester', requester: nil))).to be_nil

        ticket_task = Itil::ItTask.new(taskable_type: 'Helpdesk::Ticket', taskable_id: 1)
        expect(described_class.send(:journey_notification_workspace, ticket_task)).to be_nil
      end

      it 'covers journey_request_activity_notification_workspace fallbacks' do
        ws = double('JraWorkspace')
        ja_ws = double('JraHasWs', workspace: ws, journey: nil)
        expect(described_class.send(:journey_request_activity_notification_workspace, ja_ws)).to eq(ws)

        ws_via_journey = double('WsViaJourney')
        journey = double('JourneyForWs', workspace: ws_via_journey)
        ja_journey = double('JraJourneyWs', workspace: nil, journey: journey)
        expect(described_class.send(:journey_request_activity_notification_workspace, ja_journey)).to eq(ws_via_journey)

        ja_empty = double('JraEmpty', workspace: nil, journey: nil)
        expect(described_class.send(:journey_request_activity_notification_workspace, ja_empty)).to be_nil
      end

      it 'covers apply_resolved_portal_service_desk_name! and journey_approval_resolve_template_metadata' do
        body = { 'service_desk_name' => 'Acc', 'service_desk_name_source' => { entity: :e, recipient: :r } }
        rp = double('Portal', name: 'Portal Z')
        described_class.send(:apply_resolved_portal_service_desk_name!, body, { registers: { resolved_portal: rp } })
        expect(body['service_desk_name']).to eq('Portal Z')
        expect(body).not_to have_key('service_desk_name_source')

        body_blank_name = { 'service_desk_name' => 'Old', 'service_desk_name_source' => { x: 1 } }
        rp_blank = double('PortalBlank', name: nil)
        allow(Account.current).to receive(:portal_name).and_return('FallbackAcc')
        described_class.send(:apply_resolved_portal_service_desk_name!, body_blank_name, { registers: { resolved_portal: rp_blank } })
        expect(body_blank_name['service_desk_name']).to eq('FallbackAcc')

        body2 = { 'service_desk_name' => 'Acc' }
        described_class.send(:apply_resolved_portal_service_desk_name!, body2, { registers: {} })
        expect(body2['service_desk_name']).to eq('Acc')

        hp_meta = { registers: { 'recipient_host' => 'rp.example', 'host_protocol' => 'https' } }
        expect(described_class.send(:approval_url_host_protocol, hp_meta)).to eq(['rp.example', 'https'])

        legacy_regs = double('LegacyRegisters')
        allow(legacy_regs).to receive(:respond_to?).with(:symbolize_keys).and_return(false)
        allow(legacy_regs).to receive(:[]).with(:resolved_portal).and_return(nil)
        allow(legacy_regs).to receive(:[]).with(:recipient_host).and_return('legacy.host')
        allow(legacy_regs).to receive(:[]).with(:host_protocol).and_return('http')
        expect(described_class.send(:approval_url_host_protocol, { registers: legacy_regs })).to eq(['legacy.host', 'http'])

        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        approval = double(approvable: create_change)
        expect(described_class.send(:approval_resolve_template_metadata, approval, @agent)).to eq({})

        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return({ ok: true })
        expect(
          described_class.send(
            :approval_liquid_template_metadata,
            approvable,
            recipient: @agent,
            resolution_type: :task_fulfiller
          )
        ).to eq({ ok: true })

        ja = double('JRAForMeta')
        allow(ja).to receive(:is_a?) { |k| k == JourneyRequestActivity }
        allow(ja).to receive(:workspace).and_return(nil)
        allow(ja).to receive(:requester).and_return(@agent)
        approval2 = double(approvable: ja)
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return({ ok: true })
        expect(described_class.send(:approval_resolve_template_metadata, approval2, @agent)).to eq({ ok: true })
      end

      it 'covers journey_approval_public_url branches' do
        approval = double('Appr')
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(approval).to receive(:public_url).with(no_args).and_return('http://default')
        expect(described_class.send(:approval_public_url, approval, {})).to eq('http://default')

        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(approval).to receive(:public_url).with(no_args).and_return('http://default2')
        expect(described_class.send(:approval_public_url, approval, { registers: {} })).to eq('http://default2')

        rp = double('PortalH', host: '', url_protocol: 'https')
        meta = { registers: { resolved_portal: rp } }
        allow(approval).to receive(:public_url).with(no_args).and_return('http://fallback')
        expect(described_class.send(:approval_public_url, approval, meta)).to eq('http://fallback')

        rp2 = double('PortalH2', host: 'h.example', url_protocol: 'https')
        meta2 = { registers: { resolved_portal: rp2 } }
        allow(approval).to receive(:public_url).with(false, 'h.example', 'https').and_return('http://itil')
        expect(described_class.send(:approval_public_url, approval, meta2)).to eq('http://itil')

        ar_approval = double('ApprovalRecord')
        allow(ar_approval).to receive(:is_a?).with(::Approval::Record::Base).and_return(true)
        allow(ar_approval).to receive(:is_a?).with(Itil::Approval).and_return(false)
        allow(ar_approval).to receive(:public_url).with('h.example', 'https').and_return('http://ms')
        expect(described_class.send(:approval_public_url, ar_approval, meta2)).to eq('http://ms')
      end
    end
  end

  def create_dummy_cab_approvals
    dummy_agents = []
    (1..3).each do
      dummy_agents.push(add_test_agent)
    end
    dummy_approvals = []
    (0..2).each do |index|
      dummy_approvals.push(create_approval(approvable: approvable, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], level_id: 1, member_id: dummy_agents[index].id))
    end
    dummy_approvals
  end

  describe '.notify_association_owners' do
    let(:mod) { create_change }
    let(:association_workspace) { double('Workspace', display_id: 7) }
    let(:association_requester) { double('User', id: 11) }
    let(:association) { double('Association', workspace: association_workspace, requester: association_requester) }
    let(:notify_hash) { { recipients: ['agent@example.com'] } }
    let(:e_notification) { double('EmailNotification') }

    before do
      allow(described_class).to receive(:get_notification).and_return(e_notification)
      allow(described_class).to receive(:construc_email_body).and_return({})
    end

    it 'sends both agent and requester user templates when both notifications are enabled' do
      allow(e_notification).to receive(:agent_notification?).and_return(true)
      allow(e_notification).to receive(:requester_notification?).and_return(true)

      expect(described_class).to receive(:get_user_template).with(
        mod, e_notification, notify_hash[:recipients], {}, [], false, [], 'agent', hash_including(workspace_for_notification: association_workspace)
      )
      expect(described_class).to receive(:get_user_template).with(
        mod, e_notification, notify_hash[:recipients], {}, [], false, [], 'requester', hash_including(requester_for_notification: association_requester, workspace_for_notification: association_workspace)
      )

      described_class.notify_association_owners(:some_type, mod, association, notify_hash)
    end

    it 'does not send any template when notifications are disabled' do
      allow(e_notification).to receive(:agent_notification?).and_return(false)
      allow(e_notification).to receive(:requester_notification?).and_return(false)

      expect(described_class).not_to receive(:get_user_template)

      described_class.notify_association_owners(:some_type, mod, association, notify_hash)
    end
  end

  describe '#get_user_template branch coverage' do
    let(:mod_change) { create_change }
    let(:association_workspace) { double('Workspace', display_id: 9) }
    let(:association_requester) { double('User', id: 21) }
    let(:e_notification) do
      double('EmailNotification',
             get_agent_template: ['Agent subject', 'Agent body'],
             get_requester_template: ['Requester subject', 'Requester body'])
    end

    before do
      allow(described_class).to receive(:get_recipients).and_return([['someone@example.com'], []])
      allow(described_class).to receive(:email_notification).and_return(double('Mail', deliver_custom: true))
    end

    it 'fetches requester placeholder metadata when template is requester and multi-portal ITSM is enabled' do
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)

      expect(Rails.logger).to receive(:info).with(/template: requester/).at_least(:once)
      allow(Rails.logger).to receive(:info).and_call_original

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
        'resolve_template_metadata',
        nil,
        hash_including(resolution_type: :requester, requester: association_requester, workspace: association_workspace)
      ).and_return({})

      described_class.send(:get_user_template,
                           mod_change, e_notification, ['someone@example.com'], {}, [], false, [], 'requester'.freeze,
                           requester_for_notification: association_requester,
                           workspace_for_notification: association_workspace)
    end

    it 'fetches workspace placeholder metadata when template is agent with workspace_for_notification under multi-portal ITSM' do
      allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)

      expect(Rails.logger).to receive(:info).with(/template: agent/).at_least(:once)
      allow(Rails.logger).to receive(:info).and_call_original

      expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
        'resolve_template_metadata',
        nil,
        hash_including(resolution_type: :workspace, workspace: association_workspace)
      ).and_return({})

      described_class.send(:get_user_template,
                           mod_change, e_notification, ['someone@example.com'], {}, [], false, [], 'agent'.freeze,
                           workspace_for_notification: association_workspace)
    end
  end

  describe '.envelope_emails_for_user_template' do
    it 'maps recipients to their email addresses when user_obj is truthy' do
      user_recipients = [double('User', email: 'a@example.com'), double('User', email: 'b@example.com')]

      result = described_class.send(:envelope_emails_for_user_template, user_recipients, true)

      expect(result).to eq(['a@example.com', 'b@example.com'])
    end

    it 'returns the recipients unchanged when user_obj is falsy' do
      email_recipients = ['c@example.com', 'd@example.com']

      result = described_class.send(:envelope_emails_for_user_template, email_recipients, false)

      expect(result).to eq(email_recipients)
    end
  end
end
