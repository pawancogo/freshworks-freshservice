# frozen_string_literal: true
require_relative '../../spec_helper'

describe Itil::ApprovalDrop do
  include TicketHelper
  include Itil::ApprovalHelper

  before_all do
    @account.make_current
    @agent.make_current
    @ticket = create_ticket(ticket_type: 'Service Request')
  end

  it 'should return last approval remark and status' do
    create_approval(approvable: @ticket,
                    approvable_type: 'Helpdesk::Ticket',
                    status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],
                    member_id: @agent.id,
                    remark: [
                      [Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], 'approved remark 1', Time.now.to_i ]
                    ]).save

    # should consider "rejected" status
    create_approval(approvable: @ticket,
                    approvable_type: 'Helpdesk::Ticket',
                    status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected],
                    member_id: @agent.id,
                    remark: [
                      [Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], 'rejected remark 2', Time.now.to_i ]
                    ]).save

    # should ignore "requested" status
    create_approval(approvable: @ticket,
                    approvable_type: 'Helpdesk::Ticket',
                    status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
                    member_id: @agent.id).save

    approval_drop = described_class.new(@ticket.approvals.first)

    last_approval_remark = approval_drop.last_approval_remark
    last_approval_status = approval_drop.last_approval_status
    expect(last_approval_remark).to eql('rejected remark 2')
    expect(last_approval_status).to eql('Rejected')
  end

  it 'should return remark as empty string for an empty remark array' do
    create_approval(approvable: @ticket,
                    approvable_type: 'Helpdesk::Ticket',
                    status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],
                    member_id: @agent.id,
                    remark: [[]]).save

    approval_drop = described_class.new(@ticket.approvals.first)

    last_approval_remark = approval_drop.last_approval_remark
    last_approval_status = approval_drop.last_approval_status
    expect(last_approval_remark).to eql('')
    expect(last_approval_status).to eql('Approved')
  end

  it 'should return remark as empty string for a remark array with no remark comments' do
    create_approval(approvable: @ticket,
                    approvable_type: 'Helpdesk::Ticket',
                    status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],
                    member_id: @agent.id,
                    remark: [[Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]]]).save

    approval_drop = described_class.new(@ticket.approvals.first)

    last_approval_remark = approval_drop.last_approval_remark
    last_approval_status = approval_drop.last_approval_status
    expect(last_approval_remark).to eql('')
    expect(last_approval_status).to eql('Approved')
  end

  it 'should return remark and status as empty string when no approved/rejected last approval is present' do
    create_approval(approvable: @ticket,
                    approvable_type: 'Helpdesk::Ticket',
                    status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
                    member_id: @agent.id).save

    approval_drop = described_class.new(@ticket.approvals.first)

    last_approval_remark = approval_drop.last_approval_remark
    last_approval_status = approval_drop.last_approval_status
    expect(last_approval_remark).to eql('')
    expect(last_approval_status).to eql('')
  end

  describe 'URL helpers' do
    let(:account_double) do
      double(
        'Account',
        host: 'acc.example.com',
        url_protocol: 'https',
        multiple_portals_itsm_enabled?: false
      )
    end
    let(:resolved_portal) { double('ResolvedPortal', host: 'resolved.example.com', url_protocol: 'https') }
    let(:liquid_registers) { { resolved_portal: resolved_portal } }
    let(:liquid_context) { Liquid::Context.new({}, {}, liquid_registers) }

    # Exercises Account.current&.multiple_portals_itsm_enabled? when current is nil (safe nav branch),
    # so `unless` is true and the early return runs without calling multiple_portals_itsm_enabled?.
    context 'when Account.current is nil' do
      before { allow(Account).to receive(:current).and_return(nil) }

      it 'returns #url from public_url(false, account.host, protocol)' do
        approvable = double('Approvable')
        allow(approvable).to receive(:try).and_return(nil)
        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:public_url).with(false, 'acc.example.com', 'https').and_return('https://acc.example.com/approval')
        drop = described_class.new(approval_src)
        expect(drop.url).to eq('https://acc.example.com/approval')
      end

      it 'returns #delegatee_url from public_url(true)' do
        approvable = double('Approvable')
        allow(approvable).to receive(:try).and_return(nil)
        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:public_url).with(true).and_return('https://delegatee.example/approval')
        drop = described_class.new(approval_src)
        expect(drop.delegatee_url).to eq('https://delegatee.example/approval')
      end

      it 'returns #portal_url from public_url with no args' do
        approvable = double('Approvable')
        allow(approvable).to receive(:try).and_return(nil)
        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:public_url).with(no_args).and_return('https://portal.example/view')
        drop = described_class.new(approval_src)
        expect(drop.portal_url).to eq('https://portal.example/view')
      end

      it 'returns #auth_url from auth_url with no args' do
        approvable = double('Approvable')
        allow(approvable).to receive(:try).and_return(nil)
        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:auth_url).with(no_args).and_return('https://auth.example/')
        drop = described_class.new(approval_src)
        expect(drop.auth_url).to eq('https://auth.example/')
      end
    end

    context 'when multi-portal ITSM is disabled' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Account.current).to receive(:portals).and_return(double(count: 1))
      end

      it 'returns #url from public_url(false, account.host, protocol)' do
        approvable = double('Approvable')
        allow(approvable).to receive(:try).and_return(nil)
        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:public_url).with(false, 'acc.example.com', 'https').and_return('https://acc.example.com/approval')
        drop = described_class.new(approval_src)
        expect(drop.url).to eq('https://acc.example.com/approval')
      end

      it 'returns #delegatee_url from public_url(true)' do
        approvable = double('Approvable')
        allow(approvable).to receive(:try).and_return(nil)
        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:public_url).with(true).and_return('https://delegatee.example/approval')
        drop = described_class.new(approval_src)
        expect(drop.delegatee_url).to eq('https://delegatee.example/approval')
      end

      it 'returns #portal_url from public_url with no args' do
        approvable = double('Approvable')
        allow(approvable).to receive(:try).and_return(nil)
        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:public_url).with(no_args).and_return('https://portal.example/view')
        drop = described_class.new(approval_src)
        expect(drop.portal_url).to eq('https://portal.example/view')
      end

      it 'returns #auth_url from auth_url with no args' do
        approvable = double('Approvable')
        allow(approvable).to receive(:try).and_return(nil)
        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:auth_url).with(no_args).and_return('https://auth.example/')
        drop = described_class.new(approval_src)
        expect(drop.auth_url).to eq('https://auth.example/')
      end
    end

    context 'when multi-portal ITSM is enabled' do
      before do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(2)
      end

      it 'resolves #url using resolved_portal and non-journey workspace from approvable' do
        approvable = double('Approvable')
        allow(approvable).to receive(:is_a?).with(JourneyRequestActivity).and_return(false)
        allow(approvable).to receive(:try).with(:workspace).and_return(nil)

        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:public_url).with(false, 'resolved.example.com', 'https').and_return('https://resolved.example.com/approval')

        drop = described_class.new(approval_src)
        drop.context = liquid_context
        expect(drop.url).to eq('https://resolved.example.com/approval')
      end

      it 'resolves #delegatee_url using approvable portal_host fallback metadata' do
        approvable = double('Approvable')
        allow(approvable).to receive(:is_a?).with(JourneyRequestActivity).and_return(false)
        allow(approvable).to receive(:try).with(:workspace).and_return(nil)
        allow(approvable).to receive(:try).with(:portal_host).and_return('portal-fallback.example')

        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:public_url).with(true, 'resolved.example.com', 'https').and_return('https://resolved.example.com/delegatee')

        drop = described_class.new(approval_src)
        drop.context = liquid_context
        expect(drop.delegatee_url).to eq('https://resolved.example.com/delegatee')
      end

      it 'resolves #portal_url using resolved_portal' do
        approvable = double('Approvable')
        allow(approvable).to receive(:is_a?).with(JourneyRequestActivity).and_return(false)
        allow(approvable).to receive(:try).with(:workspace).and_return(nil)
        allow(approvable).to receive(:try).with(:portal_host).and_return('portal-fallback.example')

        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:public_url).with(false, 'resolved.example.com', 'https').and_return('https://resolved.example.com/portal')

        drop = described_class.new(approval_src)
        drop.context = liquid_context
        expect(drop.portal_url).to eq('https://resolved.example.com/portal')
      end

      it 'resolves #auth_url using resolved_portal' do
        approvable = double('Approvable')
        allow(approvable).to receive(:is_a?).with(JourneyRequestActivity).and_return(false)
        allow(approvable).to receive(:try).with(:workspace).and_return(nil)
        allow(approvable).to receive(:try).with(:portal_host).and_return('portal-fallback.example')

        approval_src = double('Itil::Approval', account: account_double, approvable: approvable)
        expect(approval_src).to receive(:auth_url).with(false, 'resolved.example.com', 'https').and_return('https://resolved.example.com/auth')

        drop = described_class.new(approval_src)
        drop.context = liquid_context
        expect(drop.auth_url).to eq('https://resolved.example.com/auth')
      end

      it 'resolves #url using resolved_portal when approvable is a JourneyRequestActivity' do
        ja = double('JourneyRequestActivity')
        allow(ja).to receive(:is_a?).with(JourneyRequestActivity).and_return(true)
        allow(ja).to receive(:try).with(:workspace).and_return(nil)
        allow(ja).to receive(:try).with(:portal_host).and_return(nil)

        approval_src = double('Itil::Approval', account: account_double, approvable: ja)
        expect(approval_src).to receive(:public_url).with(false, 'resolved.example.com', 'https').and_return('https://resolved.example.com/journey-approval')

        drop = described_class.new(approval_src)
        drop.context = liquid_context
        expect(drop.url).to eq('https://resolved.example.com/journey-approval')
      end

      it 'resolves #delegatee_url using resolved_portal when approvable is a JourneyRequestActivity' do
        ja = double('JourneyRequestActivity')
        allow(ja).to receive(:is_a?).with(JourneyRequestActivity).and_return(true)
        allow(ja).to receive(:try).with(:workspace).and_return(nil)
        allow(ja).to receive(:try).with(:portal_host).and_return('journey-portal.example')

        approval_src = double('Itil::Approval', account: account_double, approvable: ja)
        expect(approval_src).to receive(:public_url).with(true, 'resolved.example.com', 'https').and_return('https://resolved.example.com/journey-delegatee')

        drop = described_class.new(approval_src)
        drop.context = liquid_context
        expect(drop.delegatee_url).to eq('https://resolved.example.com/journey-delegatee')
      end

      it 'resolves #portal_url using resolved_portal when approvable is a JourneyRequestActivity' do
        ja = double('JourneyRequestActivity')
        allow(ja).to receive(:is_a?).with(JourneyRequestActivity).and_return(true)
        allow(ja).to receive(:try).with(:workspace).and_return(nil)
        allow(ja).to receive(:try).with(:portal_host).and_return('journey-portal.example')

        approval_src = double('Itil::Approval', account: account_double, approvable: ja)
        expect(approval_src).to receive(:public_url).with(false, 'resolved.example.com', 'https').and_return('https://resolved.example.com/journey-portal')

        drop = described_class.new(approval_src)
        drop.context = liquid_context
        expect(drop.portal_url).to eq('https://resolved.example.com/journey-portal')
      end

      it 'resolves #auth_url using resolved_portal when approvable is a JourneyRequestActivity' do
        ja = double('JourneyRequestActivity')
        allow(ja).to receive(:is_a?).with(JourneyRequestActivity).and_return(true)
        allow(ja).to receive(:try).with(:workspace).and_return(nil)
        allow(ja).to receive(:try).with(:portal_host).and_return('journey-portal.example')

        approval_src = double('Itil::Approval', account: account_double, approvable: ja)
        expect(approval_src).to receive(:auth_url).with(false, 'resolved.example.com', 'https').and_return('https://resolved.example.com/journey-auth')

        drop = described_class.new(approval_src)
        drop.context = liquid_context
        expect(drop.auth_url).to eq('https://resolved.example.com/journey-auth')
      end
    end
  end
  describe 'URL helpers (direct execution)' do
    let(:approval) do
      create_approval(
        approvable: @ticket,
        approvable_type: 'Helpdesk::Ticket',
        member_id: @agent.id,
        delegatee_id: @agent.id,
        status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      )
    end
    let(:approval_drop) { described_class.new(approval) }
    let(:resolved_portal) do
      FactoryBot.build(:portal,
                       account_id: @account.id,
                       portal_url: 'p.example.com',
                       ssl_enabled: true)
    end

    describe '#delegatee_url' do
      it 'builds a real URL with the approvable portal_host and account protocol when multi-portal ITSM is disabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(approval.account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Email::PortalResolver).to receive(:resolve).and_return(nil)

        url = approval_drop.delegatee_url

        expect(url).to start_with("#{@account.url_protocol}://#{@ticket.portal_host}/")
        expect(url).to match(/\?value=/)
      end

      it 'builds a real URL with https protocol and resolved portal host when multi-portal ITSM is enabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(2)
        allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)

        url = approval_drop.delegatee_url

        expect(url).to match(%r{\Ahttps:\/\/p\.example\.com\/})
        expect(url).to match(/\?value=/)
      end
    end

    describe '#portal_url' do
      it 'builds a real URL with the approvable portal_host and account protocol when multi-portal ITSM is disabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(approval.account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Email::PortalResolver).to receive(:resolve).and_return(nil)

        url = approval_drop.portal_url

        expect(url).to start_with("#{@account.url_protocol}://#{@ticket.portal_host}/")
        expect(url).to match(/\?value=/)
      end

      it 'builds a real URL with https protocol and resolved portal host when multi-portal ITSM is enabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(2)
        allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)

        url = approval_drop.portal_url

        expect(url).to match(%r{\Ahttps:\/\/p\.example\.com\/})
        expect(url).to match(/\?value=/)
      end
    end

    describe '#auth_url' do
      it 'builds a real auth URL with the approvable portal_host and account protocol when multi-portal ITSM is disabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(approval.account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Email::PortalResolver).to receive(:resolve).and_return(nil)

        url = approval_drop.auth_url

        expect(url).to start_with("#{@account.url_protocol}://#{@ticket.portal_host}/")
        expect(url).to match(/\?value=/)
      end

      it 'builds a real auth URL with https protocol and resolved portal host when multi-portal ITSM is enabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(2)
        allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)

        url = approval_drop.auth_url

        expect(url).to match(%r{\Ahttps:\/\/p\.example\.com\/})
        expect(url).to match(/\?value=/)
      end
    end

    context 'when Account.current is nil' do
      it 'takes the early-return path for #delegatee_url without invoking the resolver' do
        drop = approval_drop
        allow(Account).to receive(:current).and_return(nil)
        expect(Email::PortalResolver).not_to receive(:resolve)
        expect(approval).to receive(:public_url).with(true).and_return('stubbed-url')

        expect(drop.delegatee_url).to eq('stubbed-url')
      end

      it 'takes the early-return path for #portal_url without invoking the resolver' do
        drop = approval_drop
        allow(Account).to receive(:current).and_return(nil)
        expect(Email::PortalResolver).not_to receive(:resolve)
        expect(approval).to receive(:public_url).with(no_args).and_return('stubbed-url')

        expect(drop.portal_url).to eq('stubbed-url')
      end

      it 'takes the early-return path for #auth_url without invoking the resolver' do
        drop = approval_drop
        allow(Account).to receive(:current).and_return(nil)
        expect(Email::PortalResolver).not_to receive(:resolve)
        expect(approval).to receive(:auth_url).with(no_args).and_return('stubbed-url')

        expect(drop.auth_url).to eq('stubbed-url')
      end
    end

    describe 'call-signature contracts (pin delegatee flag on both paths)' do
      let(:resolved_portal) do
        FactoryBot.build(:portal,
                         account_id: @account.id,
                         portal_url: 'p.example.com',
                         ssl_enabled: true)
      end

      context 'on the early-return path (multi-portal ITSM disabled)' do
        before do
          allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        end

        it '#delegatee_url calls public_url with delegatee=true and no host/protocol' do
          expect(approval).to receive(:public_url).with(true).and_call_original
          approval_drop.delegatee_url
        end

        it '#portal_url calls public_url with no arguments' do
          expect(approval).to receive(:public_url).with(no_args).and_call_original
          approval_drop.portal_url
        end

        it '#auth_url calls auth_url with no arguments' do
          expect(approval).to receive(:auth_url).with(no_args).and_call_original
          approval_drop.auth_url
        end
      end

      context 'on the resolver path (multi-portal ITSM enabled)' do
        before do
          allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
          allow(Account.current.portals).to receive(:count).and_return(2)
          allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)
        end

        it '#delegatee_url calls public_url with delegatee=true plus resolved host/protocol' do
          expect(approval).to receive(:public_url).with(true, 'p.example.com', 'https').and_call_original
          approval_drop.delegatee_url
        end

        it '#portal_url calls public_url with delegatee=false plus resolved host/protocol' do
          expect(approval).to receive(:public_url).with(false, 'p.example.com', 'https').and_call_original
          approval_drop.portal_url
        end

        it '#auth_url calls auth_url with delegatee=false plus resolved host/protocol' do
          expect(approval).to receive(:auth_url).with(false, 'p.example.com', 'https').and_call_original
          approval_drop.auth_url
        end
      end
    end
  end
end
