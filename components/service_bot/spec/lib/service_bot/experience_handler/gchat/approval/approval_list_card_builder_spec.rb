# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder, type: :unit do
  let(:acted_id) { 62_995 }
  let(:other_id) { 62_996 }
  let(:ids) { [acted_id, other_id] }

  let(:builder) do
    described_class.new(
      message_approval_ids: ids,
      acted_approval_id: acted_id,
      interaction: :approved,
      success: true
    )
  end

  let(:requested_status) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] }
  let(:approved_status) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] }
  let(:rejected_status) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected] }

  def mock_approval(id:, status:)
    approvable = double('Approvable', responder: double('User', name: 'Responder One'))
    approval = instance_double(
      Itil::Approval,
      id: id,
      approval_status: status,
      approvable: approvable,
      level_id: 1,
      created_at: Time.zone.local(2026, 4, 22, 10)
    )
    allow(approval).to receive(:is_a?).and_return(false)
    allow(approval).to receive(:is_a?).with(Itil::Approval).and_return(true)
    approval
  end

  def stub_service_handler(approval)
    handler = instance_double(ServiceBot::Approval::ServiceHandler,
                              itildesk_approval: approval,
                              approval: approval)
    allow(ServiceBot::Approval::ServiceHandler).to receive(:new).and_return(handler)
  end

  def stub_blueprint(hash)
    allow(Itil::ApprovalBlueprint)
      .to receive(:render_as_hash).and_return(approvals: [hash])
  end

  describe '#initialize' do
    it 'normalises message_approval_ids (ints, deduped, zeros removed)' do
      b = described_class.new(
        message_approval_ids: [0, '62995', 62_995, nil, '62996'],
        acted_approval_id: 62_995,
        interaction: :approved,
        success: true
      )
      expect(b.instance_variable_get(:@ids)).to eq([62_995, 62_996])
    end

    it 'falls back to [acted_approval_id] when ids list is empty' do
      b = described_class.new(
        message_approval_ids: [],
        acted_approval_id: 123,
        interaction: :approved,
        success: true
      )
      expect(b.instance_variable_get(:@ids)).to eq([123])
    end
  end

  describe '#build' do
    before do
      stub_service_handler(nil)
      stub_blueprint({})
    end

    it 'returns an UPDATE_MESSAGE envelope with one card' do
      result = builder.build
      expect(result[:actionResponse]).to eq(type: 'UPDATE_MESSAGE')
      expect(result[:cardsV2].size).to eq(1)
    end

    it 'renders a header section followed by one section per approval id' do
      sections = builder.build.dig(:cardsV2, 0, :card, :sections)
      expect(sections.size).to eq(1 + ids.size)
      header_text = sections.first.dig(:widgets, 0, :decoratedText, :text)
      expect(header_text).to include(ids.size.to_s)
    end

    it 'renders an "unavailable" row for a NON-acted id when the approval cannot be fetched' do
      stub_service_handler(nil)
      sections = builder.build.dig(:cardsV2, 0, :card, :sections)
      expect(sections[2].dig(:widgets, 0, :decoratedText, :text))
        .to eq(I18n.t('integrations.service_bot.gchat.approval_row_unavailable'))
    end

    context 'for the acted approval (success case)' do
      it 'renders a minimal row with an approved chip when the approval cannot be fetched' do
        stub_service_handler(nil)
        sections = builder.build.dig(:cardsV2, 0, :card, :sections)
        acted_section = sections[1]
        chip_list = acted_section[:widgets].last
        expect(chip_list[:chipList][:chips].first[:label])
          .to eq(I18n.t('integrations.service_bot.gchat.approval_completed_approved'))
        expect(chip_list[:chipList][:chips].first[:disabled]).to eq(true)
      end

      it 'renders a rejected chip when interaction is :rejected' do
        b = described_class.new(
          message_approval_ids: [acted_id],
          acted_approval_id: acted_id,
          interaction: :rejected,
          success: true
        )
        stub_service_handler(nil)
        chip = b.build.dig(:cardsV2, 0, :card, :sections, 1, :widgets, -1, :chipList, :chips, 0)
        expect(chip[:label]).to eq(I18n.t('integrations.service_bot.gchat.approval_completed_rejected'))
        expect(chip[:icon]).to eq(materialIcon: { name: 'cancel' })
      end
    end

    context 'for other ids that are still actionable' do
      it 'renders approve/reject buttons with OPEN_DIALOG interaction' do
        actionable = mock_approval(id: other_id, status: requested_status)
        stub_service_handler(actionable)
        stub_blueprint(
          approval_id: other_id,
          human_display_id: 'TKT-1',
          subject: 'Do the thing',
          public_url: 'https://x.example/tickets/1',
          created_at: Time.zone.local(2026, 4, 22, 10).to_s,
          requested_for: 'Alice'
        )

        other_section = described_class.new(
          message_approval_ids: [other_id],
          acted_approval_id: acted_id, # acted is different
          interaction: :approved,
          success: true
        ).build.dig(:cardsV2, 0, :card, :sections, 1)

        button_list = other_section[:widgets].last[:buttonList]
        approve, separator, reject = button_list[:buttons]

        expect(approve.dig(:onClick, :action, :function)).to eq('FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM')
        expect(approve.dig(:onClick, :action, :interaction)).to eq('OPEN_DIALOG')
        raw = approve.dig(:onClick, :action, :parameters).first[:value]
        expect(JSON.parse(raw)).to eq('approval_id' => other_id, 'message_approval_ids' => [other_id])

        expect(separator[:disabled]).to be(true)
        expect(separator.dig(:onClick, :openLink, :url)).to eq('https://x.example/tickets/1')

        expect(reject.dig(:onClick, :action, :function)).to eq('FS_SERVICE_BOT_GCHAT_OPEN_REJECT_MODAL_IN_DM')
        expect(reject.dig(:onClick, :action, :interaction)).to eq('OPEN_DIALOG')
      end
    end

    context 'for other ids that are already completed' do
      it 'renders a status chip (rejected) instead of action buttons' do
        completed = mock_approval(id: other_id, status: rejected_status)
        stub_service_handler(completed)
        stub_blueprint(
          approval_id: other_id,
          human_display_id: 'TKT-2',
          subject: 'X',
          public_url: 'https://x.example/tickets/2',
          created_at: Time.zone.local(2026, 4, 22, 10).to_s
        )

        section = described_class.new(
          message_approval_ids: [other_id],
          acted_approval_id: 1, # non-matching so this row goes through status branch
          interaction: :approved,
          success: true
        ).build.dig(:cardsV2, 0, :card, :sections, 1)

        chip_label = section[:widgets].last.dig(:chipList, :chips, 0, :label)
        expect(chip_label).to eq(I18n.t('integrations.service_bot.gchat.approval_completed_rejected'))
      end

      it 'renders an approved chip for completed-approved entities' do
        completed = mock_approval(id: other_id, status: approved_status)
        stub_service_handler(completed)
        stub_blueprint(
          approval_id: other_id,
          human_display_id: 'TKT-3',
          subject: 'X',
          public_url: 'https://x.example/tickets/3',
          created_at: nil
        )

        section = described_class.new(
          message_approval_ids: [other_id],
          acted_approval_id: 1,
          interaction: :approved,
          success: true
        ).build.dig(:cardsV2, 0, :card, :sections, 1)

        chip_label = section[:widgets].last.dig(:chipList, :chips, 0, :label)
        expect(chip_label).to eq(I18n.t('integrations.service_bot.gchat.approval_completed_approved'))
      end
    end
  end

  describe '#build for the acted approval with a real approval record' do
    it 'renders the acted row using the fetched approval (not minimal placeholders)' do
      acted = mock_approval(id: acted_id, status: requested_status)
      stub_service_handler(acted)
      stub_blueprint(
        approval_id: acted_id,
        human_display_id: 'TKT-77',
        subject: 'Real subject',
        public_url: 'https://x.example/tickets/77',
        requested_for: 'Bob',
        created_at: nil
      )

      section = described_class.new(
        message_approval_ids: [acted_id],
        acted_approval_id: acted_id,
        interaction: :approved,
        success: true
      ).build.dig(:cardsV2, 0, :card, :sections, 1)

      first_text = section.dig(:widgets, 0, :decoratedText, :text)
      button_text = section.dig(:widgets, 1, :buttonList, :buttons, 0, :text)
      chip_label = section.dig(:widgets, -1, :chipList, :chips, 0, :label)

      expect(first_text).to include('Bob')
      expect(button_text).to include('TKT-77')
      expect(button_text).to include('Real subject')
      expect(chip_label).to eq(I18n.t('integrations.service_bot.gchat.approval_completed_approved'))
    end
  end

  describe '#chip_token_for_approval for service-shaped (non-Itil) approvals' do
    let(:service_approval) do
      a = double('Approval::Record::Base', approval_status: rejected_status.to_s)
      allow(a).to receive(:is_a?).and_return(false)
      allow(a).to receive(:is_a?).with(Itil::Approval).and_return(false)
      a
    end

    it 'parses approval_status via to_i and returns the :rejected token' do
      expect(builder.send(:chip_token_for_approval, service_approval)).to eq(:rejected)
    end

    it 'returns the :approved token when the integer-coerced status maps to :approved' do
      a = double('Approval::Record::Base', approval_status: approved_status.to_s)
      allow(a).to receive(:is_a?).and_return(false)
      allow(a).to receive(:is_a?).with(Itil::Approval).and_return(false)
      expect(builder.send(:chip_token_for_approval, a)).to eq(:approved)
    end
  end

  describe '#approval_view_for falls back to minimal_approval_view when blueprint returns no rows' do
    it 'returns a minimal approval view keyed by approval.id without raising' do
      approval = double('Approval', id: 999)
      allow(Itil::ApprovalBlueprint).to receive(:render_as_hash).and_return(approvals: [])
      approval_view = builder.send(:approval_view_for, approval)
      expect(approval_view[:approval_id]).to eq(999)
      expect(approval_view[:human_display_id]).to eq('—')
      expect(approval_view[:subject]).to eq('—')
    end
  end

  describe '#assigned_to_for' do
    it 'returns the blueprint-supplied :assigned_to when present (skips approvable)' do
      result = builder.send(:assigned_to_for, { assigned_to: 'Manager Mary' }, double('Approval'))
      expect(result).to eq('Manager Mary')
    end

    it 'returns nil when the approval does not respond_to(:approvable)' do
      bare = double('Bare')
      allow(bare).to receive(:respond_to?).and_return(false)
      expect(builder.send(:assigned_to_for, {}, bare)).to be_nil
    end

    it 'returns nil when approvable is present but does not respond_to(:responder)' do
      approvable = double('Approvable')
      allow(approvable).to receive(:respond_to?).and_return(false)
      allow(approvable).to receive(:respond_to?).with(:responder).and_return(false)
      allow(approvable).to receive(:present?).and_return(true)
      approval = double('Approval', approvable: approvable)
      allow(approval).to receive(:respond_to?).and_return(false)
      allow(approval).to receive(:respond_to?).with(:approvable).and_return(true)
      expect(builder.send(:assigned_to_for, {}, approval)).to be_nil
    end
  end

  describe '#format_created' do
    it 'returns nil when created_at is nil' do
      expect(builder.send(:format_created, nil)).to be_nil
    end

    it 'strftimes a Time object using TICKET_CREATED_AT_FORMAT' do
      t = Time.zone.local(2026, 4, 22, 10, 5)
      result = builder.send(:format_created, t)
      expect(result).to be_a(String)
      expect(result).to include('Apr')
      expect(result).to include('2026')
    end
  end

  describe '#actionable_approval?' do
    it 'returns false for a nil approval' do
      expect(builder.send(:actionable_approval?, nil)).to be false
    end

    it 'returns true for an Itil::Approval whose status is :requested' do
      a = mock_approval(id: 1, status: requested_status)
      expect(builder.send(:actionable_approval?, a)).to be true
    end

    it 'returns false for an Itil::Approval whose status is :approved' do
      a = mock_approval(id: 1, status: approved_status)
      expect(builder.send(:actionable_approval?, a)).to be false
    end

    it 'returns false for an Itil::Approval whose status is :rejected' do
      a = mock_approval(id: 1, status: rejected_status)
      expect(builder.send(:actionable_approval?, a)).to be false
    end

    it 'consults nth-level approval status when status is :peer_responded' do
      peer_responded = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]
      approvable = double('Approvable')
      a = double('Itil::Approval',
                 approval_status: peer_responded,
                 approvable: approvable,
                 level_id: 2)
      allow(a).to receive(:is_a?).and_return(false)
      allow(a).to receive(:is_a?).with(Itil::Approval).and_return(true)
      expect(a).to receive(:get_nth_level_approval_status).with(approvable, 2).and_return(requested_status)
      expect(builder.send(:actionable_approval?, a)).to be true
    end

    it 'returns true for a non-Itil approval when the integer-coerced status is outside APPROVED_OR_REJECTED_OR_CANCELLED' do
      svc = double('Approval::Record::Base', approval_status: '0')
      allow(svc).to receive(:is_a?).and_return(false)
      allow(svc).to receive(:is_a?).with(Itil::Approval).and_return(false)
      expect(builder.send(:actionable_approval?, svc)).to be true
    end

    it 'returns false for a non-Itil approval whose integer-coerced status is in APPROVED_OR_REJECTED_OR_CANCELLED' do
      svc = double('Approval::Record::Base', approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected].to_s)
      allow(svc).to receive(:is_a?).and_return(false)
      allow(svc).to receive(:is_a?).with(Itil::Approval).and_return(false)
      expect(builder.send(:actionable_approval?, svc)).to be false
    end
  end

  describe '#chip_token_for_approval (Itil vs non-Itil branches)' do
    it 'reads approval_status as-is for an Itil::Approval (no .to_i coercion)' do
      itil = instance_double(Itil::Approval, approval_status: rejected_status)
      allow(itil).to receive(:is_a?).and_return(false)
      allow(itil).to receive(:is_a?).with(Itil::Approval).and_return(true)
      expect(builder.send(:chip_token_for_approval, itil)).to eq(:rejected)
    end

    it 'coerces approval_status with .to_i for non-Itil shaped approvals' do
      svc = double('Approval::Record::Base', approval_status: approved_status.to_s)
      allow(svc).to receive(:is_a?).and_return(false)
      allow(svc).to receive(:is_a?).with(Itil::Approval).and_return(false)
      expect(builder.send(:chip_token_for_approval, svc)).to eq(:approved)
    end
  end

  describe '#format_gchat_approval_view (created_at fallback)' do
    it 'reads created_at directly from the approval record when it responds_to?(:created_at)' do
      approval = double('Approval', created_at: Time.zone.local(2026, 4, 22, 10))
      allow(approval).to receive(:respond_to?).and_return(false)
      allow(approval).to receive(:respond_to?).with(:created_at).and_return(true)
      allow(approval).to receive(:try).and_return(nil)
      approval_view = builder.send(:format_gchat_approval_view,
                                   { approval_id: 1, human_display_id: 'A-1', subject: 'X', public_url: '' },
                                   approval)
      expect(approval_view[:created_at]).to be_present
    end

    it 'falls back to approval_hash[:created_at] when the approval does NOT respond_to?(:created_at)' do
      bare = double('Bare')
      allow(bare).to receive(:respond_to?).with(:approvable).and_return(false)
      allow(bare).to receive(:respond_to?).with(:created_at).and_return(false)
      allow(bare).to receive(:try).and_return(nil)

      approval_view = builder.send(:format_gchat_approval_view,
                                   { approval_id: 1, human_display_id: 'A-1', subject: 'X',
                                     public_url: '', created_at: '2026-04-22 10:00:00' },
                                   bare)
      expect(approval_view[:created_at]).to be_a(String)
      expect(approval_view[:created_at]).to include('2026')
    end
  end

  describe '#format_created (lines 256-257)' do
    it 'parses a String via Time.zone.parse before strftime (line 256 String branch)' do
      result = builder.send(:format_created, '2026-04-22 10:00:00')
      expect(result).to be_a(String)
      expect(result).to include('Apr')
    end

    it 'uses the Time object directly when not a String (line 256 else branch + line 257 strftime)' do
      t = Time.zone.local(2026, 4, 22, 10, 5)
      expect(builder.send(:format_created, t)).to be_a(String).and(include('2026'))
    end
  end

  describe '#assigned_to_for (line 264 -- responder fork)' do
    it 'returns the responder name when approvable.responds_to?(:responder)' do
      approvable = double('Approvable', responder: double('Agent', name: 'Aaron'))
      allow(approvable).to receive(:respond_to?).and_return(false)
      allow(approvable).to receive(:respond_to?).with(:responder).and_return(true)
      allow(approvable).to receive(:present?).and_return(true)
      approval = double('Approval', approvable: approvable)
      allow(approval).to receive(:respond_to?).with(:approvable).and_return(true)
      expect(builder.send(:assigned_to_for, {}, approval)).to eq('Aaron')
    end

    it 'returns nil when approvable does NOT respond_to(:responder)' do
      approvable = double('Approvable')
      allow(approvable).to receive(:respond_to?).and_return(false)
      allow(approvable).to receive(:respond_to?).with(:responder).and_return(false)
      allow(approvable).to receive(:present?).and_return(true)
      approval = double('Approval', approvable: approvable)
      allow(approval).to receive(:respond_to?).with(:approvable).and_return(true)
      expect(builder.send(:assigned_to_for, {}, approval)).to be_nil
    end

    it 'returns nil when approvable responder itself is nil (safe-nav)' do
      approvable = double('Approvable', responder: nil)
      allow(approvable).to receive(:respond_to?).and_return(false)
      allow(approvable).to receive(:respond_to?).with(:responder).and_return(true)
      allow(approvable).to receive(:present?).and_return(true)
      approval = double('Approval', approvable: approvable)
      allow(approval).to receive(:respond_to?).with(:approvable).and_return(true)
      expect(builder.send(:assigned_to_for, {}, approval)).to be_nil
    end
  end

  describe '#actionable_approval? (lines 270-277 -- Itil branch + peer_responded fork)' do
    let(:peer_responded) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded] }

    it 'reads approval_status directly for non-:peer_responded Itil approvals (line 275)' do
      a = mock_approval(id: 1, status: requested_status)
      expect(builder.send(:actionable_approval?, a)).to be true
    end

    it 'consults get_nth_level_approval_status when status is :peer_responded (lines 272-274)' do
      approvable = double('Approvable')
      a = double('Itil::Approval',
                 approval_status: peer_responded,
                 approvable: approvable,
                 level_id: 3)
      allow(a).to receive(:is_a?).and_return(false)
      allow(a).to receive(:is_a?).with(Itil::Approval).and_return(true)
      expect(a).to receive(:get_nth_level_approval_status).with(approvable, 3).and_return(requested_status)
      expect(builder.send(:actionable_approval?, a)).to be true
    end

    it 'returns false when nth-level lookup returns an APPROVED_OR_REJECTED_OR_CANCELLED status (line 277)' do
      approvable = double('Approvable')
      a = double('Itil::Approval',
                 approval_status: peer_responded,
                 approvable: approvable,
                 level_id: 3)
      allow(a).to receive(:is_a?).and_return(false)
      allow(a).to receive(:is_a?).with(Itil::Approval).and_return(true)
      allow(a).to receive(:get_nth_level_approval_status).and_return(approved_status)
      expect(builder.send(:actionable_approval?, a)).to be false
    end

    it 'returns false for an Itil::Approval already approved/rejected/cancelled' do
      [approved_status, rejected_status,
       Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]].each do |s|
        a = mock_approval(id: 1, status: s)
        expect(builder.send(:actionable_approval?, a)).to be(false)
      end
    end
  end

  describe 'type-aware status helpers (lines 91, 133, 163, 164)' do
    describe '#chip_token_for_approval (line 91 dispatch)' do
      it 'reads approval_status without coercion for Itil::Approval (line 91 truthy branch)' do
        itil = instance_double(Itil::Approval, approval_status: rejected_status)
        allow(itil).to receive(:is_a?).and_return(false)
        allow(itil).to receive(:is_a?).with(Itil::Approval).and_return(true)
        expect(builder.send(:chip_token_for_approval, itil)).to eq(:rejected)
      end

      it 'coerces approval_status with .to_i for non-Itil shaped approvals (line 91 false branch)' do
        svc = double('Approval::Record::Base', approval_status: rejected_status.to_s)
        allow(svc).to receive(:is_a?).and_return(false)
        allow(svc).to receive(:is_a?).with(Itil::Approval).and_return(false)
        expect(builder.send(:chip_token_for_approval, svc)).to eq(:rejected)
      end

      it 'defaults to :approved for any non-rejected resolved status (line 91 + acted_chip_token)' do
        approved_itil = instance_double(Itil::Approval, approval_status: approved_status)
        allow(approved_itil).to receive(:is_a?).and_return(false)
        allow(approved_itil).to receive(:is_a?).with(Itil::Approval).and_return(true)
        expect(builder.send(:chip_token_for_approval, approved_itil)).to eq(:approved)
      end

      it 'does NOT call .to_i on the Itil branch (proves dispatch is real)' do
        itil = double('Itil::Approval', approval_status: :rejected)
        allow(itil).to receive(:is_a?).and_return(false)
        allow(itil).to receive(:is_a?).with(Itil::Approval).and_return(true)
        expect { builder.send(:chip_token_for_approval, itil) }.not_to raise_error
      end
    end

    describe '#format_created strftime (line 133)' do
      it 'strftimes a Time object via TICKET_CREATED_AT_FORMAT' do
        t = Time.zone.local(2026, 4, 22, 10, 5)
        result = builder.send(:format_created, t)
        expect(result).to be_a(String)
        expect(result).to include('Apr')
        expect(result).to include('2026')
      end

      it 'returns nil when Time.zone.parse yields nil (safe-nav strftime)' do
        allow(Time.zone).to receive(:parse).and_return(nil)
        expect(builder.send(:format_created, 'definitely-not-a-time')).to be_nil
      end
    end

    describe '#current_approval_status Itil branches (lines 163, 164)' do
      let(:peer_responded) { Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded] }

      it 'consults nth-level status when the local row is :peer_responded (line 163)' do
        approvable = double('Approvable')
        approval = double('Itil::Approval',
                          approval_status: peer_responded,
                          approvable: approvable,
                          level_id: 5)
        allow(approval).to receive(:is_a?).and_return(false)
        allow(approval).to receive(:is_a?).with(Itil::Approval).and_return(true)
        expect(approval).to receive(:get_nth_level_approval_status).with(approvable, 5).and_return(approved_status)

        expect(builder.send(:current_approval_status, approval)).to eq(approved_status)
      end

      it 'returns approval_status unchanged when not :peer_responded (line 164 else branch)' do
        approval = mock_approval(id: 1, status: approved_status)
        expect(builder.send(:current_approval_status, approval)).to eq(approved_status)
      end

      it 'still routes Itil approvals through Itil branch -- not the .to_i coercion (lines 163 + 164)' do
        approval = double('Itil::Approval', approval_status: rejected_status)
        allow(approval).to receive(:is_a?).and_return(false)
        allow(approval).to receive(:is_a?).with(Itil::Approval).and_return(true)
        expect(builder.send(:current_approval_status, approval)).to eq(rejected_status)
      end
    end
  end

  describe 'row formatting helpers' do
    let(:approval) { mock_approval(id: acted_id, status: requested_status) }

    it 'falls back to em-dash when requested_for and approval_requested_by are blank' do
      stub_service_handler(approval)
      stub_blueprint(
        approval_id: acted_id,
        human_display_id: 'TKT-9',
        subject: nil,
        public_url: '',
        requested_for: '',
        approval_requested_by: nil,
        created_at: nil
      )

      section = described_class.new(
        message_approval_ids: [acted_id],
        acted_approval_id: 0,
        interaction: :approved,
        success: true
      ).build.dig(:cardsV2, 0, :card, :sections, 1)

      first_text = section.dig(:widgets, 0, :decoratedText, :text)
      expect(first_text).to include('Request for — :')
    end

    it 'truncates subjects longer than 40 characters' do
      stub_service_handler(approval)
      long_subject = 'A' * 80
      stub_blueprint(
        approval_id: acted_id,
        human_display_id: 'TKT-1',
        subject: long_subject,
        public_url: 'https://example.com',
        requested_for: 'Alice',
        created_at: nil
      )

      section = described_class.new(
        message_approval_ids: [acted_id],
        acted_approval_id: 0,
        interaction: :approved,
        success: true
      ).build.dig(:cardsV2, 0, :card, :sections, 1)

      button_text = section.dig(:widgets, 1, :buttonList, :buttons, 0, :text)
      expect(button_text.length).to be <= ('[#TKT-1] '.length + 40)
    end
  end
end
