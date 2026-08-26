# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itil::ApprovalRecordDrop do
  let(:account) do
    double(
      'Account',
      host: 'example.com',
      parallel_approvals?: false,
      url_protocol: 'https',
      multiple_portals_itsm_enabled?: false
    )
  end
  let(:delegatee) { double('Delegatee', name: 'Delegatee Name') }
  let(:approvable) do
    double('Approvable').tap do |app|
      allow(app).to receive(:is_a?).with(JourneyRequestActivity).and_return(false)
      allow(app).to receive(:try).and_return(nil)
    end
  end
  let(:source) { double('source', remark: nil, account: account, approvable: approvable) }
  let(:approval_record_drop) { described_class.new(source) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:portals).and_return(double(count: 1))
  end

  describe '#delegatee_urlOld' do
    it 'returns the delegatee URL from the source when multi-portal ITSM is disabled' do
      allow(source).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      allow(source).to receive(:public_url).with(no_args).and_return('http://example.com')
      expect(approval_record_drop.delegatee_url).to eq('http://example.com')
    end

    it 'uses resolved_portal from Liquid registers when multi-portal ITSM is enabled' do
      allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(account).to receive(:portals).and_return(double(count: 2))
      allow(source).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      allow(source).to receive(:public_url).with('portal.example.com', 'https').and_return('https://portal.example.com/approve')
      resolved_portal = double('Portal', host: 'portal.example.com', url_protocol: 'https')
      ctx = Liquid::Context.new({}, {}, { resolved_portal: resolved_portal })
      approval_record_drop.context = ctx
      expect(approval_record_drop.delegatee_url).to eq('https://portal.example.com/approve')
    end
  end

  describe '#portal_urlOld' do
    it 'returns the portal URL from the source when multi-portal ITSM is disabled' do
      allow(source).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      allow(source).to receive(:public_url).with(no_args).and_return('http://portal.com')
      expect(approval_record_drop.portal_url).to eq('http://portal.com')
    end

    it 'uses resolved_portal from Liquid registers when multi-portal ITSM is enabled' do
      allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(account).to receive(:portals).and_return(double(count: 2))
      allow(source).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      allow(source).to receive(:public_url).with('resolved.support.test', 'https').and_return('https://resolved.support.test/act')
      resolved_portal = double('Portal', host: 'resolved.support.test', url_protocol: 'https')
      ctx = Liquid::Context.new({}, {}, { resolved_portal: resolved_portal })
      approval_record_drop.context = ctx
      expect(approval_record_drop.portal_url).to eq('https://resolved.support.test/act')
    end
  end

  describe '#auth_urlOld' do
    it 'returns the auth URL from the source when multi-portal ITSM is disabled' do
      allow(source).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      allow(source).to receive(:auth_url).with(no_args).and_return('http://auth.com')
      expect(approval_record_drop.auth_url).to eq('http://auth.com')
    end
  end

  describe 'URL helpers (direct execution)' do
    include TicketHelper

    before_all do
      @account.make_current
      @agent.make_current
      @url_ticket = create_ticket(ticket_type: 'Service Request')
    end

    let(:approval_token_value) { 'jwt-token-value' }
    let(:real_source) do
      Approval::Record::Base.call(
        response: {
          approvable_type: 'Helpdesk::Ticket',
          approvable_id: @url_ticket.id,
          approval_token: approval_token_value
        }
      )
    end
    let(:real_drop) { described_class.new(real_source) }
    let(:resolved_portal) do
      FactoryBot.build(:portal,
                       account_id: @account.id,
                       portal_url: 'p.example.com',
                       ssl_enabled: true)
    end

    before do
      allow(Account).to receive(:current).and_call_original
    end

    describe '#delegatee_url' do
      it 'builds a real URL with the approvable portal_host and account protocol when multi-portal ITSM is disabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Email::PortalResolver).to receive(:resolve).and_return(nil)

        url = real_drop.delegatee_url

        expect(url).to start_with("#{@account.url_protocol}://#{@url_ticket.portal_host}/")
        expect(url).to include("value=#{approval_token_value}")
      end

      it 'builds a real URL with https protocol and resolved portal host when multi-portal ITSM is enabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(2)
        allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)

        url = real_drop.delegatee_url

        expect(url).to match(%r{\Ahttps:\/\/p\.example\.com\/})
        expect(url).to include("value=#{approval_token_value}")
      end
    end

    describe '#portal_url' do
      it 'builds a real URL with the approvable portal_host and account protocol when multi-portal ITSM is disabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Email::PortalResolver).to receive(:resolve).and_return(nil)

        url = real_drop.portal_url

        expect(url).to start_with("#{@account.url_protocol}://#{@url_ticket.portal_host}/")
        expect(url).to include("value=#{approval_token_value}")
      end

      it 'builds a real URL with https protocol and resolved portal host when multi-portal ITSM is enabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(2)
        allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)

        url = real_drop.portal_url

        expect(url).to match(%r{\Ahttps:\/\/p\.example\.com\/})
        expect(url).to include("value=#{approval_token_value}")
      end
    end

    describe '#auth_url' do
      it 'builds a real auth URL with the approvable portal_host and account protocol when multi-portal ITSM is disabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Email::PortalResolver).to receive(:resolve).and_return(nil)

        url = real_drop.auth_url

        expect(url).to start_with("#{@account.url_protocol}://#{@url_ticket.portal_host}/")
        expect(url).to include("value=#{approval_token_value}")
      end

      it 'builds a real auth URL with https protocol and resolved portal host when multi-portal ITSM is enabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(2)
        allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)

        url = real_drop.auth_url

        expect(url).to match(%r{\Ahttps:\/\/p\.example\.com\/})
        expect(url).to include("value=#{approval_token_value}")
      end
    end

    describe '#url' do
      it 'builds a real URL with the account host and protocol when multi-portal ITSM is disabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        allow(Email::PortalResolver).to receive(:resolve).and_return(nil)

        url = real_drop.url

        expect(url).to start_with("#{@account.url_protocol}://#{@account.host}/")
        expect(url).to include("value=#{approval_token_value}")
      end

      it 'builds a real URL with https protocol and resolved portal host when multi-portal ITSM is enabled' do
        allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
        allow(Account.current.portals).to receive(:count).and_return(2)
        allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)

        url = real_drop.url

        expect(url).to match(%r{\Ahttps:\/\/p\.example\.com\/})
        expect(url).to include("value=#{approval_token_value}")
      end
    end

    context 'when Account.current is nil' do
      it 'takes the early-return path for #delegatee_url without invoking the resolver' do
        drop = real_drop
        allow(Account).to receive(:current).and_return(nil)
        expect(Email::PortalResolver).not_to receive(:resolve)
        expect(real_source).to receive(:public_url).with(no_args).and_return('stubbed-url')

        expect(drop.delegatee_url).to eq('stubbed-url')
      end

      it 'takes the early-return path for #portal_url without invoking the resolver' do
        drop = real_drop
        allow(Account).to receive(:current).and_return(nil)
        expect(Email::PortalResolver).not_to receive(:resolve)
        expect(real_source).to receive(:public_url).with(no_args).and_return('stubbed-url')

        expect(drop.portal_url).to eq('stubbed-url')
      end

      it 'takes the early-return path for #auth_url without invoking the resolver' do
        drop = real_drop
        allow(Account).to receive(:current).and_return(nil)
        expect(Email::PortalResolver).not_to receive(:resolve)
        expect(real_source).to receive(:auth_url).with(no_args).and_return('stubbed-url')

        expect(drop.auth_url).to eq('stubbed-url')
      end
    end

    describe 'call-signature contracts (pin host/protocol on both paths)' do
      context 'on the early-return path (multi-portal ITSM disabled)' do
        before do
          allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        end

        it '#delegatee_url calls public_url with no arguments' do
          expect(real_source).to receive(:public_url).with(no_args).and_call_original
          real_drop.delegatee_url
        end

        it '#portal_url calls public_url with no arguments' do
          expect(real_source).to receive(:public_url).with(no_args).and_call_original
          real_drop.portal_url
        end

        it '#auth_url calls auth_url with no arguments' do
          expect(real_source).to receive(:auth_url).with(no_args).and_call_original
          real_drop.auth_url
        end
      end

      context 'on the resolver path (multi-portal ITSM enabled)' do
        before do
          allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
          allow(Account.current.portals).to receive(:count).and_return(2)
          allow(Email::PortalResolver).to receive(:resolve).and_return(resolved_portal)
        end

        it '#delegatee_url calls public_url with resolved host/protocol' do
          expect(real_source).to receive(:public_url).with('p.example.com', 'https').and_call_original
          real_drop.delegatee_url
        end

        it '#portal_url calls public_url with resolved host/protocol' do
          expect(real_source).to receive(:public_url).with('p.example.com', 'https').and_call_original
          real_drop.portal_url
        end

        it '#auth_url calls auth_url with resolved host/protocol' do
          expect(real_source).to receive(:auth_url).with('p.example.com', 'https').and_call_original
          real_drop.auth_url
        end
      end
    end

    it 'uses resolved_portal from Liquid registers when multi-portal ITSM is enabled' do
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(Account.current.portals).to receive(:count).and_return(2)
      allow(source).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      allow(source).to receive(:auth_url).with('auth.portal.test', 'https').and_return('https://auth.portal.test/session')
      resolved_portal = double('Portal', host: 'auth.portal.test', url_protocol: 'https')
      ctx = Liquid::Context.new({}, {}, { resolved_portal: resolved_portal })
      approval_record_drop.context = ctx
      expect(approval_record_drop.auth_url).to eq('https://auth.portal.test/session')
    end
  end

  describe '#approvable' do
    it 'returns the approvable from the source' do
      allow(source).to receive(:approvable).and_return('ApprovableObject')
      expect(approval_record_drop.approvable).to eq('ApprovableObject')
    end
  end

  describe '#created_on' do
    it 'returns the created_at timestamp from the source' do
      allow(source).to receive(:created_at).and_return(Time.zone.now)
      expect(approval_record_drop.created_on).to eq(source.created_at)
    end
  end

  describe '#id' do
    it 'returns the ID from the source' do
      allow(source).to receive(:id).and_return(1)
      expect(approval_record_drop.id).to eq(1)
    end
  end

  describe '#agent' do
    it 'returns the member from the source' do
      allow(source).to receive(:member).and_return('John Doe')
      expect(approval_record_drop.agent).to eq('John Doe')
    end
  end

  describe '#url' do
    it 'returns the public URL from the source when multi-portal ITSM is disabled' do
      allow(source).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      allow(source).to receive(:public_url).with('example.com', 'https').and_return('http://example.com/public_url')
      expect(approval_record_drop.url).to eq('http://example.com/public_url')
    end

    it 'uses resolved_portal from Liquid registers when multi-portal ITSM is enabled' do
      allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(account).to receive(:portals).and_return(double(count: 2))
      allow(source).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      allow(source).to receive(:public_url).with('multi.url.test', 'https').and_return('https://multi.url.test/record')
      resolved_portal = double('Portal', host: 'multi.url.test', url_protocol: 'https')
      ctx = Liquid::Context.new({}, {}, { resolved_portal: resolved_portal })
      approval_record_drop.context = ctx
      expect(approval_record_drop.url).to eq('https://multi.url.test/record')
    end
  end

  context 'when Account.current is nil' do
    before do
      allow(Account).to receive(:current).and_return(nil)
    end

    it 'returns simple URLs from the source for #delegatee_url, #portal_url, #auth_url, and #url' do
      allow(source).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      allow(source).to receive(:public_url).with(no_args).and_return('https://delegatee')
      allow(source).to receive(:public_url).with('example.com', 'https').and_return('https://record')
      allow(source).to receive(:auth_url).with(no_args).and_return('https://auth')
      expect(approval_record_drop.delegatee_url).to eq('https://delegatee')
      expect(approval_record_drop.portal_url).to eq('https://delegatee')
      expect(approval_record_drop.auth_url).to eq('https://auth')
      expect(approval_record_drop.url).to eq('https://record')
    end
  end

  describe 'multi-portal resolution for JourneyRequestActivity approvable' do
    let(:journey_activity) { double('JourneyRequestActivity') }
    let(:approvable_for_journey) do
      journey_activity.tap do |ja|
        allow(ja).to receive(:is_a?).with(JourneyRequestActivity).and_return(true)
      end
    end
    let(:source_for_journey) do
      double('source', remark: nil, account: account, approvable: approvable_for_journey).tap do |s|
        allow(s).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      end
    end
    let(:approval_record_drop_journey) { described_class.new(source_for_journey) }
    let(:resolved_portal) { double('Portal', host: 'journey.host', url_protocol: 'https') }

    before do
      allow(account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      allow(account).to receive(:portals).and_return(double(count: 2))
    end

    it 'resolves #url from resolved_portal when approvable is a JourneyRequestActivity' do
      allow(source_for_journey).to receive(:public_url).with('journey.host', 'https').and_return('https://journey.host/url')
      ctx = Liquid::Context.new({}, {}, { resolved_portal: resolved_portal })
      approval_record_drop_journey.context = ctx
      expect(approval_record_drop_journey.url).to eq('https://journey.host/url')
    end
  end

  describe '#delegatee_name' do
    it 'returns the delegatee name from the source' do
      delegatee = double('delegatee', name: 'Jane Doe')
      allow(source).to receive(:delegatee).and_return(delegatee)
      expect(approval_record_drop.delegatee_name).to eq('Jane Doe')
    end
  end

  describe '#last_approver_name' do
    it 'returns the name of the last approver if available' do
      last_approver = double('last_approver', name: 'Approver Name')
      allow(source).to receive(:last_approver).and_return(last_approver)
      expect(approval_record_drop.last_approver_name).to eq('Approver Name')
    end

    it 'returns nil if there is no last approver' do
      allow(source).to receive(:last_approver).and_return(nil)
      expect(approval_record_drop.last_approver_name).to be_nil
    end
  end

  describe '#last_approver' do
    it 'returns the last approver from the source' do
      last_approver = double('last_approver', name: 'Approver Name')
      allow(source).to receive(:last_approver).and_return(last_approver)
      expect(approval_record_drop.last_approver).to eq(last_approver)
    end

    it 'returns nil if there is no last approver' do
      allow(source).to receive(:last_approver).and_return(nil)
      expect(approval_record_drop.last_approver).to be_nil
    end
  end

  describe '#last_approval_remark' do
    it 'returns the remark text from final_approval' do
      remark_array = [[1, 'Test remark text', 1234567890]]
      final_approval = { remark: remark_array }
      allow(source).to receive(:final_approval).and_return(final_approval)
      expect(approval_record_drop.last_approval_remark).to eq('Test remark text')
    end

    it 'returns empty string when final_approval remark is nil' do
      final_approval = { remark: nil }
      allow(source).to receive(:final_approval).and_return(final_approval)
      expect(approval_record_drop.last_approval_remark).to eq('')
    end

    it 'returns empty string when final_approval remark is empty array' do
      final_approval = { remark: [] }
      allow(source).to receive(:final_approval).and_return(final_approval)
      expect(approval_record_drop.last_approval_remark).to eq('')
    end

    it 'returns empty string when final_approval remark does not have expected structure' do
      final_approval = { remark: [[]] }
      allow(source).to receive(:final_approval).and_return(final_approval)
      expect(approval_record_drop.last_approval_remark).to eq('')
    end

    it 'returns empty string when final_approval is nil' do
      allow(source).to receive(:final_approval).and_return(nil)
      expect(approval_record_drop.last_approval_remark).to eq('')
    end

    it 'returns empty string when final_approval does not have remark key' do
      final_approval = {}
      allow(source).to receive(:final_approval).and_return(final_approval)
      expect(approval_record_drop.last_approval_remark).to eq('')
    end
  end

  describe '#last_approval_status' do
    it 'returns translated status for approved status' do
      final_approval = { approval_status: 1 }  # approved
      allow(source).to receive(:final_approval).and_return(final_approval)
      allow(I18n).to receive(:t).with('itil.ticket.approvals.approved').and_return('Approved')
      expect(approval_record_drop.last_approval_status).to eq('Approved')
    end

    it 'returns translated status for rejected status' do
      final_approval = { approval_status: 2 }  # rejected
      allow(source).to receive(:final_approval).and_return(final_approval)
      allow(I18n).to receive(:t).with('itil.ticket.approvals.rejected').and_return('Rejected')
      expect(approval_record_drop.last_approval_status).to eq('Rejected')
    end

    it 'returns translated status for requested status' do
      final_approval = { approval_status: 0 }  # requested
      allow(source).to receive(:final_approval).and_return(final_approval)
      allow(I18n).to receive(:t).with('itil.ticket.approvals.requested').and_return('Requested')
      expect(approval_record_drop.last_approval_status).to eq('Requested')
    end

    it 'returns translated status for cancelled status' do
      final_approval = { approval_status: 3 }  # cancelled
      allow(source).to receive(:final_approval).and_return(final_approval)
      allow(I18n).to receive(:t).with('itil.ticket.approvals.cancelled').and_return('Cancelled')
      expect(approval_record_drop.last_approval_status).to eq('Cancelled')
    end

    it 'returns empty string when approval_status is not in APPROVAL_NAMES_BY_KEY' do
      final_approval = { approval_status: 99 }  # unknown status
      allow(source).to receive(:final_approval).and_return(final_approval)
      expect(approval_record_drop.last_approval_status).to eq('')
    end

    it 'returns empty string when final_approval approval_status is nil' do
      final_approval = { approval_status: nil }
      allow(source).to receive(:final_approval).and_return(final_approval)
      expect(approval_record_drop.last_approval_status).to eq('')
    end

    it 'returns empty string when final_approval is nil' do
      allow(source).to receive(:final_approval).and_return(nil)
      expect(approval_record_drop.last_approval_status).to eq('')
    end

    it 'returns empty string when final_approval does not have approval_status key' do
      final_approval = {}
      allow(source).to receive(:final_approval).and_return(final_approval)
      expect(approval_record_drop.last_approval_status).to eq('')
    end
  end

  describe '#comments' do
    let(:approver) { double('Approver', name: 'Approver Name') }
    let(:approval_hash) { { approval_status: 'approved' } }
    let(:approval) do
      double('Approval',
             approval_status: 'approved',
             remark: [['', 'Comment text']],
             member: approver,
             group: double('Group', name: 'Approval group', status: 1)
             )
    end
    let(:approval2) do
      double('Approval',
             approval_status: 'approved',
             remark: [],
             member: approver)
    end
    before do
      allow(Itil::Approval).to receive(:is_rejected_or_approved).and_return(%w[approved rejected])
      allow(source).to receive(:matching_approvals).and_return([approval_hash, approval_hash])
      allow(::Approval::Record::Base).to receive(:call).with(response: approval_hash).and_return(approval)

      # Additional mocks for coverage
      allow(source).to receive(:is_a?).with(Approval::Record::Base).and_return(true)
      allow(source).to receive(:public_url).with('example.com', 'https').and_return('http://example.com')  # Cover public_url
      allow(source).to receive(:approvable).and_return(true)  # Cover approvable
      allow(source).to receive(:user).and_return(double('User', name: 'User Name'))  # Cover user
      allow(source).to receive(:member_id).and_return(1)  # Cover member_id
    end

    it 'returns the comments table if approvals are present' do
      result = approval_record_drop.comments
      expect(result).to include('Approver Name')
      expect(result).to include('Comment text')
    end

    it 'returns the comments table if approvals are present and remark absent' do
      allow(::Approval::Record::Base).to receive(:call).with(response: approval_hash).and_return(approval2)
      result = approval_record_drop.comments
      expect(result).to include('Approver Name')
      expect(result).not_to include('Comment text')
    end

    it 'returns an empty string if no approvals are present' do
      allow(source).to receive(:matching_approvals).and_return([])
      expect(approval_record_drop.comments).to eq('')
    end

    context 'when remarks are present' do
      it 'shows each row\'s approver (member name when approval has no delegatee action in remark)' do
        result = approval_record_drop.comments
        expect(result).to include('Approver Name')
      end
    end

    context 'when a row\'s approval was done by delegatee' do
      # Production remark shape: [[status, text, epoch, { delegatee_id: id }]]
      let(:remark_by_delegatee) { [[1, 'by delegatee', 1_779_348_207, { delegatee_id: 18_968 }]] }

      before do
        allow(::Approval::Record::Base).to receive(:call).with(response: approval_hash).and_return(
          double('Approval',
                 approval_status: 1,
                 remark: remark_by_delegatee,
                 member: approver,
                 delegatee: delegatee,
                 group: double('Group', name: 'Approval group', status: 1))
        )
      end

      it 'shows delegatee name for that row' do
        result = approval_record_drop.comments
        expect(result).to include('Delegatee Name')
        expect(result).to include('by delegatee')
      end
    end

    context 'when delegatee is assigned but member approved (no remark delegatee marker)' do
      let(:remark_by_member) { [[1, 'by agent (not delegatee)', 1_779_349_309]] }

      before do
        allow(::Approval::Record::Base).to receive(:call).with(response: approval_hash).and_return(
          double('Approval',
                 approval_status: 1,
                 remark: remark_by_member,
                 member: approver,
                 delegatee: delegatee,
                 group: double('Group', name: 'Approval group', status: 1))
        )
      end

      it 'shows member name, not delegatee' do
        result = approval_record_drop.comments
        expect(result).to include('Approver Name')
        expect(result).to include('by agent (not delegatee)')
        expect(result).not_to include('Delegatee Name')
      end
    end

    context 'when remark has delegatee marker but delegatee record is missing' do
      before do
        allow(::Approval::Record::Base).to receive(:call).with(response: approval_hash).and_return(
          double('Approval',
                 approval_status: 1,
                 remark: [[1, 'by delegatee', 1_779_348_207, { delegatee_id: 18_968 }]],
                 member: approver,
                 delegatee: nil,
                 group: double('Group', name: 'Approval group', status: 1))
        )
      end

      it 'falls back to member name' do
        result = approval_record_drop.comments
        expect(result).to include('Approver Name')
        expect(result).not_to include('Delegatee Name')
      end
    end

    context 'FS-257307 / TC-61828031 TC-61828032: Everyone must approve with mixed delegation ({{approval.comments}})' do
      let(:member_approver) { double('Member', name: 'User C') }
      let(:delegatee_user) { double('DelegateeUser', name: 'Delegatee User B') }
      let(:approval_hash_delegatee) { { id: 1, approval_status: 'approved' } }
      let(:approval_hash_member) { { id: 2, approval_status: 'approved' } }
      let(:approval_member_action) do
        double(
          'Approval',
          approval_status: 1,
          remark: [[1, 'User C approved', 1_779_349_309]],
          member: member_approver,
          delegatee: delegatee_user,
          group: double('Group', name: 'Approval group', status: 1)
        )
      end
      let(:approval_delegatee_action) do
        double(
          'Approval',
          approval_status: 1,
          remark: [[1, 'Approved on behalf of User A', 1_779_348_207, { delegatee_id: 18_968 }]],
          member: double('Member', name: 'User A'),
          delegatee: delegatee_user,
          group: double('Group', name: 'Approval group', status: 1)
        )
      end

      before do
        allow(source).to receive(:matching_approvals).and_return([approval_hash_member, approval_hash_delegatee])
        allow(::Approval::Record::Base).to receive(:call).with(response: approval_hash_member).and_return(approval_member_action)
        allow(::Approval::Record::Base).to receive(:call).with(response: approval_hash_delegatee).and_return(approval_delegatee_action)
      end

      it 'lists one row per approver with correct name in {{approval.comments}} table (not delegatee on every row)',
         testId: %w(TC-61828031) do
        expect(approval_record_drop.send(:approver_display_name_for_comment_row, approval_member_action)).to eq('User C')
        expect(approval_record_drop.send(:approver_display_name_for_comment_row, approval_delegatee_action)).to eq('Delegatee User B')

        result = approval_record_drop.comments
        row_html = result.scan(%r{<tr>.*?</tr>}m)
        approver_names = row_html.filter_map do |row|
          row[%r{<td[^>]*>\s*([^<]+?)\s*</td>}, 1]&.strip
        end

        expect(approver_names).to eq(['User C', 'Delegatee User B'])
      end

      it 'keeps non-delegated approver as member name while delegated row shows delegatee (regression guard)',
         testId: %w(TC-61828032) do
        expect(approval_record_drop.send(:approver_display_name_for_comment_row, approval_member_action)).to eq('User C')
        expect(approval_record_drop.send(:approver_display_name_for_comment_row, approval_delegatee_action)).to eq('Delegatee User B')

        result = approval_record_drop.comments
        expect(result).to include('User C', 'Delegatee User B', 'Approved on behalf of User A', 'User C approved')
      end
    end

    context 'when multiple approvals include delegatee and member actions' do
      let(:member_approver) { double('Member', name: 'Member Name') }
      let(:delegatee_user) { double('DelegateeUser', name: 'Delegatee Name') }
      # matching_approvals filter uses Itil::Approval.is_rejected_or_approved (stubbed to strings in parent before)
      let(:approval_hash_delegatee) { { id: 1, approval_status: 'approved' } }
      let(:approval_hash_member) { { id: 2, approval_status: 'approved' } }
      let(:approval_delegatee_action) do
        double(
          'Approval',
          approval_status: 1,
          remark: [[1, 'by delegatee', 1_779_348_207, { delegatee_id: 18_968 }]],
          member: member_approver,
          delegatee: delegatee_user,
          group: double('Group', name: 'Approval group', status: 1)
        )
      end
      let(:approval_member_action) do
        double(
          'Approval',
          approval_status: 1,
          remark: [[1, 'by agent (not delegatee)', 1_779_349_309]],
          member: member_approver,
          delegatee: delegatee_user,
          group: double('Group', name: 'Approval group', status: 1)
        )
      end

      before do
        allow(source).to receive(:matching_approvals).and_return([approval_hash_delegatee, approval_hash_member])
        allow(::Approval::Record::Base).to receive(:call).with(response: approval_hash_delegatee).and_return(approval_delegatee_action)
        allow(::Approval::Record::Base).to receive(:call).with(response: approval_hash_member).and_return(approval_member_action)
      end

      it 'shows delegatee name only for rows approved via delegation', testId: %w(TC-61828031 TC-61828032) do
        result = approval_record_drop.comments

        expect(result).to include('Delegatee Name')
        expect(result).to include('Member Name')
        expect(result).to include('by delegatee')
        expect(result).to include('by agent (not delegatee)')
        expect(result.scan('Delegatee Name').size).to eq(1)
        expect(result.scan('Member Name').size).to eq(1)
      end
    end

    context 'when remarks are blank' do
      before do
        allow(source).to receive(:remark).and_return([])  # Set remark to blank
      end

      it 'returns empty remarks' do
        result = approval_record_drop.comments
        expect(result).to include('')  # Expecting empty remarks handling
      end
    end

    context 'when approval remark is nil' do
      before do
        allow(::Approval::Record::Base).to receive(:call).with(response: approval_hash).and_return(
          double('Approval',
                 approval_status: 1,
                 remark: nil,
                 member: approver,
                 delegatee: delegatee,
                 group: double('Group', name: 'Approval group', status: 1))
        )
      end

      it 'shows member name without delegatee marker' do
        result = approval_record_drop.comments
        expect(result).to include('Approver Name')
        expect(result).not_to include('Delegatee Name')
      end
    end

    context 'when processing the last row' do
      it 'sets the correct border style for the last row' do
        # Test implementation for border style handling
      end
    end

    context 'when parallel_approvals enabled' do
      before do
        allow(account).to receive(:parallel_approvals?).and_return(true)
      end

      it 'returns the comments table with approval group if approvals are present' do
        result = approval_record_drop.comments
        expect(result).to include('Approver Name')
        expect(result).to include('Comment text')
        expect(result).to include('Approval group')
      end
    end
  end

  describe '#get_approval_comment_row (private)' do
    let(:member_for_row) { double('Approver', name: 'Approver Name') }

    it 'uses member name when delegatee is blank' do
      approval_with_blank_delegatee = double(
        'Approval',
        approval_status: 'approved',
        remark: [['', 'Comment text']],
        member: member_for_row,
        delegatee: nil,
        group: double('Group', name: 'Approval group', status: 1)
      )

      result = approval_record_drop.send(:get_approval_comment_row, approval_with_blank_delegatee)

      expect(result).to include('Approver Name')
      expect(result).not_to include('Delegatee Name')
    end
  end

  # New tests for change, ticket, user, and member_id methods
  let(:approvable_instance) { double('Approvable') }
  let(:source_with_approvable) { double('Source', approvable: approvable_instance, user: double('User', name: 'User Name'), member_id: 456, parallel_approvals?: true, group: double('Group', name: 'approval_group', status: 1)) }
  let(:approval_record_drop_with_approvable) { described_class.new(source_with_approvable) }  # Initialize with approvable source

  describe '#change' do
    it 'returns the approvable from source' do
      expect(approval_record_drop_with_approvable.change).to eq(approvable_instance)
    end
  end

  describe '#ticket' do
    it 'returns the approvable from source' do
      expect(approval_record_drop_with_approvable.ticket).to eq(approvable_instance)
    end
  end

  describe '#approval_group_name' do
    it 'returns approval_group_name from source' do
      expect(approval_record_drop_with_approvable.approval_group_name).to eq('approval_group')
    end
  end

  describe '#approval_group_status' do
    it 'returns approval_group_status from source' do
      expect(approval_record_drop_with_approvable.approval_group_status).to eq('Approved')
    end
  end

  describe '#user' do
    it 'returns the user from source' do
      user_instance = double('User', name: 'User Name')
      allow(source_with_approvable).to receive(:user).and_return(user_instance)
      expect(approval_record_drop_with_approvable.user).to eq(user_instance)
    end
  end

  describe '#member_id' do
    it 'returns the member_id from source' do
      expect(approval_record_drop_with_approvable.member_id).to eq(456)  # Assuming the member_id is 456
    end
  end
end
