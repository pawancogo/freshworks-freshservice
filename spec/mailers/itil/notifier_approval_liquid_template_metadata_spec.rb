# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::Notifier, type: :mailer do
  include Itil::ChangeHelper
  include Itil::ApprovalHelper
  include SolutionsHelper
  include UsersHelper
  include Catalog::ItemHelper
  include TicketHelper
  include Itil::ApprovalsMicroserviceHelper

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

  # Covers Itil::Notifier multi-portal Liquid kwargs: approval_liquid_template_metadata,
  # contract_* liquid_opts, notify_approval_process / requester / member paths, and PO mails.
  describe 'approval_liquid_template_metadata and multi-portal liquid_opts' do
    let(:primary_ws) { @account.workspaces.find_by(primary: true) || @account.workspaces.order(:id).first }
    let(:mailer_requester) { add_new_user(@account, language: 'en') }

    before do
      @account.make_current
      primary_ws&.make_current
    end

    describe '.approval_liquid_template_metadata' do
      it 'returns {} without calling fetch for unsupported record types' do
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with('resolve_template_metadata', anything, anything)
        out = described_class.send(:approval_liquid_template_metadata, Object.new, recipient: @agent, resolution_type: :task_fulfiller)
        expect(out).to eq({})
      end

      it 'delegates to PlaceholderMethods.fetch for Pom::PurchaseOrder' do
        po = Pom::PurchaseOrder.new(
          name: 'PO spec',
          po_number: 'PO-SPEC-1',
          account_id: @account.id,
          workspace_id: primary_ws.display_id,
          user_id: @agent.id,
          currency_code: 'USD'
        )
        allow(po).to receive(:workspace).and_return(primary_ws)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          @agent,
          hash_including(resolution_type: :task_fulfiller, workspace: primary_ws, entity: po)
        ).and_return({})
        described_class.send(:approval_liquid_template_metadata, po, recipient: @agent, resolution_type: :task_fulfiller)
      end

      it 'delegates to PlaceholderMethods.fetch for Cmdb::ContractRenewal' do
        approver = add_new_user(@account)
        contract = Cmdb::Contract.new(
          name: 'Contract spec',
          contract_id: "CN-#{SecureRandom.hex(4)}",
          contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease],
          account_id: @account.id,
          workspace_id: primary_ws.display_id
        )
        allow(contract).to receive(:display_id).and_return(101)
        allow(contract).to receive(:workspace).and_return(primary_ws)
        renewal = Cmdb::ContractRenewal.new(
          account_id: @account.id,
          requester_id: mailer_requester.id,
          approver_id: approver.id,
          status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending],
          history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current]
        )
        renewal.define_singleton_method(:contract) { contract }
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          approver,
          hash_including(resolution_type: :task_fulfiller, workspace: primary_ws, entity: renewal)
        ).and_return({})
        described_class.send(:approval_liquid_template_metadata, renewal, recipient: approver, resolution_type: :task_fulfiller)
      end

      it 'delegates to PlaceholderMethods.fetch for Helpdesk::Ticket' do
        ticket = create_ticket(requester_id: mailer_requester.id, responder_id: @agent.id)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          @agent,
          hash_including(
            resolution_type: :task_fulfiller,
            workspace: ticket.workspace,
            entity: ticket,
            requester: ticket.requester,
            source_portal: ticket.try(:source_portal)
          )
        ).and_return({})
        described_class.send(:approval_liquid_template_metadata, ticket, recipient: @agent, resolution_type: :task_fulfiller)
      end

      it 'delegates to PlaceholderMethods.fetch for Itil::Change' do
        change = create_change(requester_id: mailer_requester.id)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          @agent,
          hash_including(
            resolution_type: :recipient,
            workspace: change.workspace,
            entity: change,
            requester: change.requester
          )
        ).and_return({})
        described_class.send(:approval_liquid_template_metadata, change, recipient: @agent, resolution_type: :recipient)
      end
    end

    describe 'contract_submit_notification and contract_approval_notification' do
      let(:notification_template) do
        instance_double(
          EmailNotification,
          get_agent_template: ['Subject {{service_desk_name}}', 'Body {{contract.display_id}}']
        )
      end

      def build_unsaved_contract_renewal_for_mailer(approver:, requester: nil)
        requester ||= approver
        contract = Cmdb::Contract.new(
          name: "Contract #{SecureRandom.hex(3)}",
          contract_id: "CN-#{SecureRandom.hex(6)}",
          contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease],
          account_id: @account.id,
          workspace_id: primary_ws.display_id
        )
        allow(contract).to receive(:display_id).and_return(rand(1_000..9_999))
        renewal = Cmdb::ContractRenewal.new(
          account_id: @account.id,
          requester_id: requester.id,
          approver_id: approver.id,
          status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending],
          history_type: Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current]
        )
        renewal.define_singleton_method(:contract) { contract }
        allow(contract).to receive(:workspace).and_return(primary_ws)
        renewal
      end

      it 'passes liquid metadata from approval_liquid_template_metadata when multiple_portals_itsm_enabled? (submit)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        approver = add_new_user(@account)
        renewal = build_unsaved_contract_renewal_for_mailer(approver: approver, requester: mailer_requester)
        allow(renewal).to receive(:approver).and_return(approver)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          approver,
          hash_including(resolution_type: :task_fulfiller, workspace: primary_ws, entity: renewal)
        ).at_least(:once).and_return({})
        described_class.contract_submit_notification(renewal, notification_template)
      end

      it 'passes liquid metadata from approval_liquid_template_metadata when multiple_portals_itsm_enabled? (approval)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        approver = add_new_user(@account)
        renewal = build_unsaved_contract_renewal_for_mailer(approver: approver, requester: mailer_requester)
        allow(renewal).to receive(:requester).and_return(mailer_requester)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          mailer_requester,
          hash_including(resolution_type: :recipient, workspace: primary_ws, entity: renewal)
        ).at_least(:once).and_return({})
        described_class.contract_approval_notification(renewal, notification_template, 'approved')
      end

      it 'does not resolve template metadata when multiple_portals_itsm_enabled? is false (submit)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        approver = add_new_user(@account)
        renewal = build_unsaved_contract_renewal_for_mailer(approver: approver, requester: mailer_requester)
        allow(renewal).to receive(:approver).and_return(approver)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with('resolve_template_metadata', anything, anything)
        described_class.contract_submit_notification(renewal, notification_template)
      end

      it 'does not resolve template metadata when multiple_portals_itsm_enabled? is false (approval)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        approver = add_new_user(@account)
        renewal = build_unsaved_contract_renewal_for_mailer(approver: approver, requester: mailer_requester)
        allow(renewal).to receive(:requester).and_return(mailer_requester)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with('resolve_template_metadata', anything, anything)
        described_class.contract_approval_notification(renewal, notification_template, 'approved')
      end
    end

    describe 'notify_approval_process, notify_approval_to_requester, notify_approval_member, notify_approval_member_for_non_default_template' do
      let(:change_approvable) { create_change(requester_id: mailer_requester.id) }

      it 'loads liquid_opts via approval_liquid_template_metadata when multiple_portals_itsm_enabled? (notify_approval_process)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        agent = add_new_user(@account, language: 'es-LA')
        approval = create_approval(approvable: change_approvable, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 1)
        allow_any_instance_of(Itil::Change).to receive(:responder).and_return(agent)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          agent,
          hash_including(
            resolution_type: :task_fulfiller,
            workspace: change_approvable.workspace,
            entity: change_approvable,
            requester: change_approvable.requester
          )
        ).at_least(:once).and_return({})
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(
            :notify_approval_process,
            EmailNotification::CHANGE_APPROVED_OR_REJECTED,
            change_approvable,
            approval
          )
        end
      end

      it 'loads liquid_opts via approval_liquid_template_metadata when multiple_portals_itsm_enabled? (notify_approval_to_requester)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        requester = add_new_user(@account, language: 'nl')
        change = create_change(requester_id: requester.id)
        approval = create_approval(approvable: change, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], level_id: 1)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          requester,
          hash_including(
            resolution_type: :recipient,
            workspace: change.workspace,
            entity: change,
            requester: requester
          )
        ).at_least(:once).and_return({})
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(
            :notify_approval_to_requester,
            EmailNotification::CHANGE_APPROVED_OR_REJECTED,
            change,
            approval
          )
        end
      end

      it 'loads template_metadata via approval_liquid_template_metadata when multiple_portals_itsm_enabled? (notify_approval_member)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        service_request_item = create_service_request(requester_id: mailer_requester.id)
        dummy_approval = create_service_request_approval(
          approvable: service_request_item,
          status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
        )
        member = dummy_approval.member
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          member,
          hash_including(
            resolution_type: :task_fulfiller,
            workspace: service_request_item.workspace,
            entity: service_request_item,
            requester: service_request_item.requester
          )
        ).at_least(:once).and_return({})
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(
            :notify_approval_member,
            EmailNotification::SERVICE_REQUEST_APPROVAL,
            dummy_approval,
            dummy_approval.email_content,
            nil,
            dummy_approval.from
          )
        end
      end

      it 'loads template_metadata via approval_liquid_template_metadata when multiple_portals_itsm_enabled? (notify_approval_member_for_non_default_template)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(CloudAdapter::Storage).to receive(:store)
        ticket = create_ticket(requester_id: mailer_requester.id, responder_id: @agent.id)
        approval = create_service_request_approval(
          approvable: ticket,
          status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
          member_id: @agent.id
        )
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          approval.member,
          hash_including(
            resolution_type: :task_fulfiller,
            workspace: ticket.workspace,
            entity: ticket,
            requester: ticket.requester
          )
        ).at_least(:once).and_return({})
        allow_any_instance_of(Mail::Message).to receive(:deliver_custom).and_return(true)
        described_class.notify_approval_member_for_non_default_template(
          approval,
          EmailNotification::SERVICE_REQUEST_APPROVAL,
          nil,
          +'<p>Hello {{service_desk_name}}</p>',
          +'Subject {{service_desk_name}}',
          nil
        )
      end
    end

    describe 'purchase_order_overdue_notification and purchase_order_sr_notification' do
      let(:po) do
        p = Pom::PurchaseOrder.new(
          name: 'PO mailer spec',
          po_number: "PO-#{SecureRandom.hex(4)}",
          account_id: @account.id,
          workspace_id: primary_ws.display_id,
          user_id: @agent.id,
          currency_code: 'USD'
        )
        allow(p).to receive(:workspace).and_return(primary_ws)
        p
      end
      let(:e_notification) do
        instance_double(
          EmailNotification,
          get_agent_template: ['Subject {{service_desk_name}}', 'Body {{purchaseorder.po_number}}']
        )
      end

      before do
        allow(described_class).to receive(:get_notification).and_return(e_notification)
        allow(User).to receive(:find).and_call_original
        allow(User).to receive(:find).with(@agent.id).and_return(@agent)
      end

      it 'loads liquid_opts via approval_liquid_template_metadata when multiple_portals_itsm_enabled? (overdue)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          @agent,
          hash_including(resolution_type: :task_fulfiller, workspace: primary_ws, entity: po)
        ).at_least(:once).and_return({})
        Sidekiq::Testing.inline! { described_class.purchase_order_overdue_notification(po) }
      end

      it 'loads liquid_opts via approval_liquid_template_metadata when not multiple_portals_itsm_enabled? (overdue)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch).with('resolve_template_metadata', anything, anything)
        Sidekiq::Testing.inline! { described_class.purchase_order_overdue_notification(po) }
      end

      it 'loads liquid_opts via approval_liquid_template_metadata when multiple_portals_itsm_enabled? (sr_notification)' do
        allow_any_instance_of(Account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        sr = create_ticket(requester_id: mailer_requester.id, responder_id: @agent.id)
        notification_type = Itil::EmailNotificationConstants::PURCHASE_ORDER_ASSOCIATED_TO_SR
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          @agent,
          hash_including(resolution_type: :task_fulfiller, workspace: primary_ws, entity: po)
        ).at_least(:once).and_return({})
        Sidekiq::Testing.inline! do
          described_class.purchase_order_sr_notification(po, sr, notification_type)
        end
      end
    end
  end

  context 'when account is in itsm mode' do
    before do
      @account.main_portal.make_current
    end

    describe 'solution article mailers and Email::PortalResolver' do
      let(:resolved_portal) do
        instance_double(
          Portal,
          id: 99_001,
          full_url: 'https://resolved-portal-mail-spec.example',
          name: 'Resolved Service Desk',
          host: 'resolved-portal-mail-spec.example',
          url_protocol: 'https'
        )
      end

      def build_article_in_approval_folder
        folder_for_approvals = create_folder(category_id: create_category.id, approval_settings: {
          approver_ids: [@agent.id],
          approval_type: 1
        })
        create_article(
          title: Faker::Lorem.sentence(word_count: 3),
          description: Faker::Lorem.sentence(word_count: 3),
          folder_id: folder_for_approvals.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1
        )
      end

      it 'article_approval_notification resolves recipient portal and embeds URL' do
        article = build_article_in_approval_folder
        create_approval_for_article(article)
        approval = article.approvals.first
        expect(Email::PortalResolver).to receive(:resolve).with(
          hash_including(
            resolution_type: :task_fulfiller,
            recipient: approval.member,
            workspace: article.workspace
          )
        ).and_return(resolved_portal)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_approval_notification, approval)
        end
        body = @mock_smtp.delivered_mails.first.body.raw_source
        expect(body).to include("#{resolved_portal.full_url}/a/solutions/articles/#{article.id}?approval=1")
      end

      it 'article_approval_member_delegatee resolves portal for the delegatee' do
        article = build_article_in_approval_folder
        create_approval_for_article(article)
        delegatee_user = add_test_agent(@account)
        approval = article.approvals.first
        approval.delegatee_id = delegatee_user.id
        approval.save(validate: false)
        expect(Email::PortalResolver).to receive(:resolve).with(
          hash_including(
            resolution_type: :task_fulfiller,
            recipient: approval.delegatee,
            workspace: article.workspace
          )
        ).and_return(resolved_portal)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_approval_member_delegatee, approval)
        end
        body = @mock_smtp.delivered_mails.first.body.raw_source
        expect(body).to include("#{resolved_portal.full_url}/a/solutions/articles/#{article.id}?approval=1")
      end

      it 'notify_article_approval_process resolves portal for the article owner' do
        article = build_article_in_approval_folder
        create_approval_for_article(article)
        expect(Email::PortalResolver).to receive(:resolve).with(
          hash_including(
            resolution_type: :task_fulfiller,
            recipient: article.user,
            workspace: article.workspace
          )
        ).and_return(resolved_portal)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:notify_article_approval_process, article)
        end
        body = @mock_smtp.delivered_mails.first.body.raw_source
        expect(body).to include("#{resolved_portal.full_url}/a/solutions/articles/#{article.id}?approval=1")
      end

      it 'article_review_date_reminder_mail resolves portal for the article owner' do
        params = {
          title: Faker::Lorem.sentence(word_count: 3),
          description: Faker::Lorem.sentence(word_count: 3),
          folder_id: @account.folders.first.id,
          user_id: @agent.id,
          status: 2,
          art_type: 1
        }
        article = create_article(params)
        expect(Email::PortalResolver).to receive(:resolve).with(
          hash_including(
            resolution_type: :task_fulfiller,
            recipient: article.user,
            workspace: article.workspace
          )
        ).and_return(resolved_portal)
        Sidekiq::Testing.inline! do
          described_class.send_with_sidekiq(:article_review_date_reminder_mail, article)
        end
        body = @mock_smtp.delivered_mails.first.body.raw_source
        expect(body).to include("#{resolved_portal.full_url}/a/solutions/articles/#{article.id}?review=1")
      end
    end
  end
end
