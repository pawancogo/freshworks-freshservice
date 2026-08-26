# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('spec/support/observer_doer_thread_spec_helper')

# Precise line coverage for the multi-portal ITSM journey/approval paths in
# Itil::Notifier. Kept in a dedicated file so ownership and targeted coverage
# stay clean alongside the broader notifier_spec.rb.
RSpec.describe Itil::Notifier, type: :mailer do
  include ObserverDoerThreadSpecHelper
  include Itil::ChangeHelper
  include Itil::ApprovalHelper
  include UsersHelper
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

  describe 'precise line coverage for journey/approval multi-portal paths' do
    let(:owner_pc) { @agent }
    let(:primary_cfg_pc) { @account.primary_email_config }
    let(:parsed_pc) { double('LiqTpl', render: 'out', html_safe: 'out') }
    let(:delivery_pc) { instance_double(ActionMailer::MessageDelivery, deliver_custom: true) }

    before do
      allow(Liquid::TemplateWrapper).to receive(:parse).and_return(parsed_pc)
      allow(described_class).to receive(:email_notification).and_return(delivery_pc)
    end

    # Lines 42, 43, 50, 51, 53, 56 — send_journey_notification template_metadata and email_body handling
    describe '.send_journey_notification' do
      let(:notification_dbl) do
        instance_double(Itil::EmailNotification, agent_notification?: true, requester_notification?: true).tap do |n|
          allow(n).to receive(:get_agent_template).with(owner_pc).and_return(%w[Subj Body])
          allow(n).to receive(:get_requester_template).with(owner_pc).and_return(%w[RSubj RBody])
        end
      end

      before do
        allow(described_class).to receive(:get_notification).and_return(notification_dbl)
      end

      it 'invokes PlaceholderMethods.fetch on multi-portal ITSM (lines 42, 43)' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        journey = Journey.new(id: 101, owner_id: owner_pc.id)
        ws_email_ns = double('EmailNs')
        ws = double('WS', email_notifications: ws_email_ns, primary_email_config: 'replyEmail')
        allow(journey).to receive(:workspace).and_return(ws)
        allow(journey).to receive(:owner).and_return(owner_pc)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          owner_pc,
          hash_including(:workspace, :resolution_type, :requester)
        ).and_return({ registers: {} })

        expect(described_class).to receive(:email_notification).with(
          hash_including(
            from: 'replyEmail',
            mod: journey,
            recipients: [owner_pc.email], # Extract the email from the user object
            email_body: kind_of(String),
            subject: kind_of(String)
          )
        ).and_return(delivery_pc)
        described_class.send_journey_notification(Itil::EmailNotification::JRN_ASSIGNED_TO_OWNER, journey, :owner, :agent_notification?)
      end

      it 'uses empty template_metadata when multi-portal ITSM is disabled (lines 50, 51)' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).not_to receive(:fetch)
        journey = Journey.new(id: 102, owner_id: owner_pc.id)
        allow(journey).to receive(:owner).and_return(owner_pc)
        expect(described_class).to receive(:email_notification).with(
          hash_including(
            from: Account.current.primary_email_config,
            mod: journey,
            recipients: [owner_pc.email],
            email_body: kind_of(String),
            subject: kind_of(String)
          )
        ).and_return(delivery_pc)
        described_class.send_journey_notification(Itil::EmailNotification::JRN_ASSIGNED_TO_OWNER, journey, :owner, :agent_notification?)
      end

      it 'merges service_desk_name_source and applies resolved portal (lines 53, 56)' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(described_class).to receive(:construct_email_body).and_call_original
        captured_body = nil
        allow(described_class).to receive(:apply_resolved_portal_service_desk_name!).and_wrap_original do |m, body, md|
          captured_body = body.dup
          m.call(body, md)
        end
        journey = Journey.new(id: 103, owner_id: owner_pc.id)
        allow(journey).to receive(:owner).and_return(owner_pc)
        expect(described_class).to receive(:email_notification).with(
          hash_including(
            from: Account.current.primary_email_config,
            mod: journey,
            recipients: [owner_pc.email],
            email_body: kind_of(String),
            subject: kind_of(String)
          )
        ).and_return(delivery_pc)
        described_class.send_journey_notification(Itil::EmailNotification::JRN_ASSIGNED_TO_OWNER, journey, :owner, :agent_notification?)
        expect(captured_body).to include('service_desk_name_source')
      end
    end

    # Lines 101, 102, 103, 105, 107 — resolved_recipient_type
    describe '.resolved_recipient_type' do
      it 'returns :agent for JOURNEY_INITIATOR_NOTIFICATIONS with agent_notification? (lines 101, 102)' do
        expect(described_class.send(:resolved_recipient_type, Itil::EmailNotification::JRN_INITIATED, @agent, :agent_notification?)).to eq(:agent)
      end

      it 'returns :requester for JOURNEY_INITIATOR_NOTIFICATIONS with requester_notification? (lines 101, 103)' do
        expect(described_class.send(:resolved_recipient_type, Itil::EmailNotification::JRN_INITIATED, @agent, :requester_notification?)).to eq(:requester)
      end

      it 'returns :agent for JOURNEY_AGENT_RECIPIENT_NOTIFICATIONS (line 105)' do
        expect(described_class.send(:resolved_recipient_type, Itil::EmailNotification::JRN_ASSIGNED_TO_OWNER, @agent, :agent_notification?)).to eq(:agent)
      end

      it 'returns :task_fulfiller for JOURNEY_STAKEHOLDER_NOTIFICATIONS (line 107)' do
        expect(described_class.send(:resolved_recipient_type, Itil::EmailNotification::JRN_TASK_ASSINED, @agent, :agent_notification?)).to eq(:task_fulfiller)
      end
    end

    # Line 486 — notify_approval_member service_desk_name_source assignment for JourneyRequestActivity
    it 'sets service_desk_name_source in notify_approval_member when approvable is JourneyRequestActivity (line 486)' do
      allow(CloudAdapter::Storage).to receive(:store)
      allow(described_class).to receive(:fetch_approval_placeholder_data?).and_return(false)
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
      allow(en).to receive(:get_agent_template).with(member).and_return(%w[S B])
      allow(described_class).to receive(:get_notification).with(approval, anything, true).and_return(en)
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return({ registers: {} })
      captured_hash = nil
      allow(described_class).to receive(:apply_resolved_portal_service_desk_name!).and_wrap_original do |m, dh, md|
        captured_hash = dh.dup
        m.call(dh, md)
      end
      described_class.notify_approval_member(Itil::EmailNotification::JRN_ACTIVITY_APPROVAL, approval, nil, nil, nil)
      expect(captured_hash['service_desk_name_source']).to include(entity: ja, recipient: member)
    end

    # Lines 524, 525, 526, 527, 528 — notify_approval_member_for_non_default_template
    it 'computes member_user, template_metadata, service_desk_name_source, apply_resolved_portal, approval_link (lines 524-528)' do
      allow(CloudAdapter::Storage).to receive(:store)
      allow(described_class).to receive(:fetch_approval_placeholder_data?).and_return(false)
      allow(described_class).to receive(:current_date_and_time_in_iso).and_return('2000-01-01T00:00:00Z')
      member = add_test_agent(@account)
      change = create_change
      ja = double('JRANonDefault', id: 777)
      allow(ja).to receive(:is_a?) { |k| k == JourneyRequestActivity }
      allow(ja).to receive(:class).and_return(JourneyRequestActivity)
      allow(ja).to receive(:account).and_return(@account)
      allow(ja).to receive(:workspace).and_return(nil)
      allow(ja).to receive(:journey).and_return(nil)
      allow(ja).to receive(:requester).and_return(member)
      approval = create_approval(approvable: change, member_id: member.id, level_id: 1)
      allow(approval).to receive(:approvable).and_return(ja)
      allow(approval.member).to receive(:email).and_return(member.email)

      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      rp = double('ResPortalND', name: 'ND Portal', host: nil, url_protocol: nil)
      allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return({ registers: { resolved_portal: rp } })

      captured_metadata = nil
      captured_hash = nil
      allow(described_class).to receive(:apply_resolved_portal_service_desk_name!).and_wrap_original do |m, dh, md|
        captured_hash = dh.dup
        captured_metadata = md
        m.call(dh, md)
      end
      allow(described_class).to receive(:approval_public_url).and_return('https://approve.example/x')

      described_class.notify_approval_member_for_non_default_template(
        approval,
        Itil::EmailNotification::JRN_ACTIVITY_APPROVAL,
        nil,
        +'body {{approval_link}}',
        'subj',
        Workflow::Constants::NOT_DEFAULT_TEMPLATE
      )

      expect(captured_hash['service_desk_name_source']).to include(entity: ja, recipient: member)
      expect(captured_metadata[:registers][:resolved_portal]).to eq(rp)
    end

    # Lines 594, 595, 596 — notify_approval_status journey metadata flow
    it 'resolves template metadata, sets service_desk_name_source and applies resolved portal (lines 594-596)' do
      mailer = described_class.new
      ja = double('JRAStatus', id: 9)
      allow(ja).to receive(:is_a?) { |k| k == JourneyRequestActivity }
      allow(ja).to receive(:class).and_return(JourneyRequestActivity)
      allow(ja).to receive(:account).and_return(@account)
      allow(ja).to receive(:workspace).and_return(nil)
      allow(ja).to receive(:journey).and_return(nil)
      allow(ja).to receive(:requester).and_return(@agent)

      approval = double('Approval', approvable: ja, account: @account)
      en = instance_double(Itil::EmailNotification)
      ws_email_ns = double('EmailNs')
      allow(ws_email_ns).to receive(:find_by).and_return(en)
      ws = double('WS', email_notifications: ws_email_ns)
      allow(approval).to receive(:workspace).and_return(ws)

      user = @agent
      allow(@account).to receive_message_chain(:users, :find_by).with(email: user.email).and_return(user)
      allow(user).to receive(:make_current).and_return(user)
      allow(mailer).to receive(:set_locale)
      allow(@account).to receive_message_chain(:email_configs, :find_by).and_return(nil)
      allow(@account).to receive(:primary_email_config).and_return(primary_cfg_pc)
      allow(ActionMailer::Base).to receive(:set_email_config)
      allow(Approval::Utils).to receive(:get_approval_notification_type).and_return(1)

      tpl = double('LiqTpl', render: 'S', html_safe: 'S')
      allow(Itil::Notifier).to receive(:get_template).and_return([tpl])
      allow(mailer).to receive(:approval_status_content).and_return('k')
      allow(mailer).to receive(:hidden_ticket_identifier)
      allow(mailer).to receive(:hidden_approval_content)
      allow(mailer).to receive(:make_header).and_return({})
      # Real with_liquid_escape: approvable is JRA, so mod is not Helpdesk::Ticket (line 1696 early return).
      msg = Mail.new
      allow(mailer).to receive(:mail).and_return(msg)
      allow(described_class).to receive(:fetch_approval_placeholder_data?).and_return(false)
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      meta = { registers: { resolved_portal: double('StatusPortal', name: 'Status desk') } }
      allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return(meta)

      captured = nil
      allow(described_class).to receive(:apply_resolved_portal_service_desk_name!).and_wrap_original do |m, dh, md|
        captured = dh.dup
        m.call(dh, md)
      end

      mailer.notify_approval_status(approval, primary_cfg_pc.reply_email, user.email, true, true, nil)
      expect(captured['service_desk_name_source']).to include(entity: ja, recipient: user)
    end

    it 'does not set service_desk_name_source or call apply_resolved_portal_service_desk_name! when approvable is not JourneyRequestActivity ' do
      mailer = described_class.new
      change = create_change
      user = @agent
      approval = double('Approval', approvable: change, account: @account, member: user)
      ws = double('WS', email_notifications: double(find_by: instance_double(Itil::EmailNotification)))
      allow(approval).to receive(:workspace).and_return(ws)
      allow(@account).to receive_message_chain(:users, :find_by).with(email: user.email).and_return(user)
      allow(user).to receive(:make_current).and_return(user)
      allow(mailer).to receive(:set_locale)
      allow(@account).to receive_message_chain(:email_configs, :find_by).and_return(nil)
      allow(@account).to receive(:primary_email_config).and_return(primary_cfg_pc)
      allow(ActionMailer::Base).to receive(:set_email_config)
      allow(Approval::Utils).to receive(:get_approval_notification_type).and_return(1)

      tpl = double('LiqTpl', render: 'S', html_safe: 'S')
      allow(Itil::Notifier).to receive(:get_template).and_return([tpl])
      allow(mailer).to receive(:approval_status_content).and_return('k')
      allow(mailer).to receive(:hidden_ticket_identifier)
      allow(mailer).to receive(:hidden_approval_content)
      allow(mailer).to receive(:make_header).and_return({})
      msg = Mail.new
      allow(mailer).to receive(:mail).and_return(msg)
      allow(described_class).to receive(:fetch_approval_placeholder_data?).and_return(false)
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return({})

      captured = nil
      allow(described_class).to receive(:apply_resolved_portal_service_desk_name!).and_wrap_original do |m, dh, md|
        captured = dh.dup
        m.call(dh, md)
      end

      mailer.notify_approval_status(approval, primary_cfg_pc.reply_email, user.email, true, true, nil)
      expect(captured).to be_nil
    end

    # Lines 1520, 1521, 1522 — agent_notification_template_metadata! Journey / ItTask journey_task? branch
    describe '.agent_notification_template_metadata!' do
      it 'sets service_desk_name_source and resolves metadata for Journey (lines 1520, 1521, 1522)' do
        email_body = { 'service_desk_name' => 'X' }
        journey = double('JourneyForMeta')
        allow(journey).to receive(:is_a?) { |k| k == Journey }
        allow(described_class).to receive(:journey_notification_workspace).with(journey).and_return(nil)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          @agent,
          hash_including(workspace: nil, resolution_type: :agent)
        ).and_return({ resolved: true })
        result = described_class.send(:agent_notification_template_metadata!, journey, email_body, @agent)
        expect(email_body['service_desk_name_source']).to eq(entity: journey, recipient: @agent)
        expect(result).to eq({ resolved: true })
      end

      it 'also applies to Itil::ItTask when journey_task? is true (lines 1520, 1521, 1522)' do
        email_body = { 'service_desk_name' => 'Y' }
        jtask = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1)
        allow(jtask).to receive(:journey_task?).and_return(true)
        allow(jtask).to receive(:taskable).and_return(double('JourneyTaskable', workspace: nil))
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return({})
        described_class.send(:agent_notification_template_metadata!, jtask, email_body, @agent)
        expect(email_body['service_desk_name_source']).to eq(entity: jtask, recipient: @agent)
      end
    end

    # Lines 1621, 1622, 1623, 1627 — journey_notification_workspace / journey_request_activity_notification_workspace
    describe '.journey_notification_workspace' do
      it 'delegates to journey_request_activity_notification_workspace for JRA (line 1621)' do
        ws = double('Ws')
        ja = double('JRA', workspace: ws, journey: nil)
        allow(ja).to receive(:is_a?).with(JourneyRequestActivity).and_return(true)
        expect(described_class.send(:journey_notification_workspace, ja)).to eq(ws)
      end

      it 'returns taskable workspace for journey task (line 1622)' do
        ws = double('Ws2')
        inner = double('InnerJ', workspace: ws)
        jtask = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1)
        allow(jtask).to receive(:journey_task?).and_return(true)
        allow(jtask).to receive(:taskable).and_return(inner)
        expect(described_class.send(:journey_notification_workspace, jtask)).to eq(ws)
      end

      it 'returns mod.workspace when mod is a Journey (line 1623)' do
        ws = double('Ws3')
        journey = double('JTop', workspace: ws)
        allow(journey).to receive(:is_a?) { |k| k == Journey }
        expect(described_class.send(:journey_notification_workspace, journey)).to eq(ws)
      end

      it 'falls back to journey workspace when JRA workspace is blank (line 1627 || branch)' do
        ws_via_journey = double('WsViaJourney')
        journey = double('JourneyFromJra', workspace: ws_via_journey)
        ja = double('JRAEmpty', workspace: nil, journey: journey)
        expect(described_class.send(:journey_request_activity_notification_workspace, ja)).to eq(ws_via_journey)
      end
    end

    # Lines 1636, 1638, 1639 — apply_resolved_portal_service_desk_name!
    describe '.apply_resolved_portal_service_desk_name!' do
      it 'returns early when resolved_portal is blank (line 1636)' do
        body = { 'service_desk_name' => 'Keep', 'service_desk_name_source' => { x: 1 } }
        described_class.send(:apply_resolved_portal_service_desk_name!, body, { registers: {} })
        expect(body['service_desk_name']).to eq('Keep')
        expect(body['service_desk_name_source']).to eq(x: 1)
      end

      it 'returns early when resolved_portal is present but blank? (line 1636)' do
        body = { 'service_desk_name' => 'Keep', 'service_desk_name_source' => { x: 1 } }
        blank_rp = double('BlankResolvedPortal')
        allow(blank_rp).to receive(:blank?).and_return(true)
        described_class.send(:apply_resolved_portal_service_desk_name!, body, { registers: { resolved_portal: blank_rp } })
        expect(body['service_desk_name']).to eq('Keep')
        expect(body['service_desk_name_source']).to eq(x: 1)
      end

      it 'deletes service_desk_name_source and sets resolved portal name (lines 1638, 1639 first branch)' do
        body = { 'service_desk_name' => 'Acc', 'service_desk_name_source' => { entity: :e } }
        rp = double('Portal', name: 'Resolved')
        described_class.send(:apply_resolved_portal_service_desk_name!, body, { registers: { resolved_portal: rp } })
        expect(body).not_to have_key('service_desk_name_source')
        expect(body['service_desk_name']).to eq('Resolved')
      end

      it 'falls back to Account.current.portal_name when portal name is blank (line 1639 || branch)' do
        body = { 'service_desk_name' => 'Acc' }
        rp = double('PortalBlank', name: nil)
        allow(Account.current).to receive(:portal_name).and_return('AccountPortal')
        described_class.send(:apply_resolved_portal_service_desk_name!, body, { registers: { resolved_portal: rp } })
        expect(body['service_desk_name']).to eq('AccountPortal')
      end
    end

    # Lines 1610–1617 — notification_requester
    describe '.notification_requester' do
      it 'returns approvable requester for JourneyRequestActivity (mod.requester)' do
        req = double('Requester')
        ja = double('JRA')
        # `case mod; when Itil::ItTask` uses Itil::ItTask=== which calls is_a?(Itil::ItTask); stub all classes.
        allow(ja).to receive(:is_a?) { |k| k == JourneyRequestActivity }
        allow(ja).to receive(:requester).and_return(req)
        expect(described_class.notification_requester(ja)).to eq(req)
      end

      it 'returns taskable.requester for Itil::ItTask' do
        req = double('Requester2')
        taskable = double('Taskable', requester: req)
        jtask = Itil::ItTask.new(taskable_type: 'Journey', taskable_id: 1)
        allow(jtask).to receive(:journey_task?).and_return(true)
        allow(jtask).to receive(:taskable).and_return(taskable)
        expect(described_class.notification_requester(jtask)).to eq(req)
      end

      it 'returns requester for Journey (lines 1648, 1649)' do
        req = double('Requester3')
        jour = double('Journey', requester: req)
        allow(jour).to receive(:is_a?) { |k| k == Journey }
        expect(described_class.notification_requester(jour)).to eq(req)
      end
    end

    # Lines 1655, 1657, 1658, 1660, 1661, 1662, 1663 — journey_approval_public_url
    describe '.journey_approval_public_url' do
      it 'returns approval.public_url when multi-portal ITSM is disabled (line 1655)' do
        approval = double('Appr')
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(approval).to receive(:public_url).with(no_args).and_return('http://default')
        expect(described_class.send(:approval_public_url, approval, {})).to eq('http://default')
      end

      it 'returns approval.public_url when host is blank (lines 1657, 1658)' do
        approval = double('Appr')
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(approval).to receive(:public_url).with(no_args).and_return('http://nohost')
        expect(described_class.send(:approval_public_url, approval, { registers: {} })).to eq('http://nohost')
      end

      it 'uses recipient_host from metadata when resolved_portal has no host (lines 1657, 1658, 1662, 1663)' do
        approval = double('ItilApprovalHostFallback')
        allow(approval).to receive(:is_a?).with(::Approval::Record::Base).and_return(false)
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        meta = { registers: { recipient_host: 'r.example', host_protocol: 'http' } }
        allow(approval).to receive(:public_url).with(false, 'r.example', 'http').and_return('http://itil-host-fallback')
        expect(described_class.send(:approval_public_url, approval, meta)).to eq('http://itil-host-fallback')
      end

      it 'delegates to approval.public_url(host, protocol) for Approval::Record::Base (lines 1660, 1661)' do
        approval = double('ApprovalRecord')
        allow(approval).to receive(:is_a?).with(::Approval::Record::Base).and_return(true)
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        rp = double('P', host: 'p.example', url_protocol: 'https')
        meta = { registers: { resolved_portal: rp } }
        allow(approval).to receive(:public_url).with('p.example', 'https').and_return('http://ms')
        expect(described_class.send(:approval_public_url, approval, meta)).to eq('http://ms')
      end

      it 'delegates to approval.public_url(false, host, protocol) for Itil::Approval (lines 1662, 1663)' do
        approval = double('ItilApproval')
        allow(approval).to receive(:is_a?).with(::Approval::Record::Base).and_return(false)
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        rp = double('P', host: 'p.example', url_protocol: 'https')
        meta = { registers: { resolved_portal: rp } }
        allow(approval).to receive(:public_url).with(false, 'p.example', 'https').and_return('http://itil')
        expect(described_class.send(:approval_public_url, approval, meta)).to eq('http://itil')
      end
    end

    # Lines 1669, 1670, 1671, 1672, 1673, 1674 — journey_approval_public_url_host_protocol
    describe '.journey_approval_public_url_host_protocol' do
      it 'symbolizes registers and extracts host/protocol from resolved_portal (lines 1669, 1670, 1671, 1672, 1673, 1674)' do
        rp = double('Portal', host: 'p.example', url_protocol: 'https')
        meta = { registers: { resolved_portal: rp } }
        expect(described_class.send(:approval_url_host_protocol, meta)).to eq(['p.example', 'https'])
      end

      it 'symbolizes string-key registers so resolved_portal is found (line 1670)' do
        rp = double('Portal', host: 'from-string-keys', url_protocol: 'https')
        meta = { registers: { 'resolved_portal' => rp } }
        expect(described_class.send(:approval_url_host_protocol, meta)).to eq(%w[from-string-keys https])
      end

      it 'falls back to recipient_host and host_protocol when resolved_portal is nil (lines 1672, 1673)' do
        meta = { registers: { recipient_host: 'r.example', host_protocol: 'http' } }
        expect(described_class.send(:approval_url_host_protocol, meta)).to eq(%w[r.example http])
      end

      it 'defaults registers to empty hash when template_metadata has no registers (line 1669)' do
        expect(described_class.send(:approval_url_host_protocol, {})).to eq([nil, nil])
      end

      it 'skips symbolize_keys when registers does not respond to it (line 1670)' do
        regs = double('LegacyRegs')
        allow(regs).to receive(:respond_to?).with(:symbolize_keys).and_return(false)
        allow(regs).to receive(:[]).with(:resolved_portal).and_return(nil)
        allow(regs).to receive(:[]).with(:recipient_host).and_return('legacy.host')
        allow(regs).to receive(:[]).with(:host_protocol).and_return('http')
        expect(described_class.send(:approval_url_host_protocol, { registers: regs })).to eq(['legacy.host', 'http'])
      end
    end

    # Lines 1647–1658 — approval_resolve_template_metadata
    describe '.approval_resolve_template_metadata' do
      it 'returns empty hash when multi-portal ITSM is disabled (line 1681)' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        approval = double(approvable: create_change)
        expect(described_class.send(:approval_resolve_template_metadata, approval, @agent)).to eq({})
      end

      it 'returns empty hash when approvable is not JourneyRequestActivity' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        change = create_change
        approval = double(approvable: change, member: @agent)
        allow(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).and_return({})
        expect(described_class.send(:approval_resolve_template_metadata, approval, @agent)).to eq({})
      end

      it 'invokes PlaceholderMethods.fetch for JourneyRequestActivity approvable (line 1684)' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        ja = double('JRA')
        allow(ja).to receive(:is_a?) { |k| k == JourneyRequestActivity }
        allow(ja).to receive(:workspace).and_return(nil)
        allow(ja).to receive(:requester).and_return(@agent)
        approval = double(approvable: ja)
        expect(WorkspaceStrategies::Helpers::PlaceholderMethods).to receive(:fetch).with(
          'resolve_template_metadata',
          @agent,
          hash_including(resolution_type: :task_fulfiller, workspace: nil, requester: @agent)
        ).and_return({ ok: true })
        expect(described_class.send(:approval_resolve_template_metadata, approval, @agent)).to eq({ ok: true })
      end
    end

    # Lines 1694–1702 — with_liquid_escape (ticket mod + itsm_ticket_subject_html_sanitize?)
    describe '.with_liquid_escape' do
      let(:ticket_like_class) do
        Class.new do
          attr_accessor :escape_liquid_attributes

          def initialize(start = false)
            @escape_liquid_attributes = start
          end

          def is_a?(klass)
            klass == Helpdesk::Ticket
          end
        end
      end

      it 'returns yield immediately when mod is not a Helpdesk::Ticket (line 1696)' do
        mod = instance_double(JourneyRequestActivity)
        allow(mod).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)
        expect(described_class.send(:with_liquid_escape, mod) { :inner }).to eq(:inner)
      end

      it 'sets escape_liquid_attributes true during yield when ticket mod and itsm_ticket_subject_html_sanitize? (line 1698)' do
        ticket = ticket_like_class.new(false)
        allow(Account.current).to receive(:itsm_ticket_subject_html_sanitize?).and_return(true)
        inner_seen = nil
        described_class.send(:with_liquid_escape, ticket) do
          inner_seen = ticket.escape_liquid_attributes
        end
        expect(inner_seen).to eq(true)
        expect(ticket.escape_liquid_attributes).to eq(false)
      end

      it 'does not force escape_liquid_attributes true when itsm_ticket_subject_html_sanitize? is false (line 1698 if)' do
        ticket = ticket_like_class.new(:was_off)
        allow(Account.current).to receive(:itsm_ticket_subject_html_sanitize?).and_return(false)
        described_class.send(:with_liquid_escape, ticket) do
          expect(ticket.escape_liquid_attributes).to eq(:was_off)
        end
        expect(ticket.escape_liquid_attributes).to eq(:was_off)
      end
    end
  end
end
