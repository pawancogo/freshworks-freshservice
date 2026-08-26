# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalAction, type: :unit do
  before do
    @account.make_current
    @agent.make_current
  end

  describe '#call when approval cannot be resolved' do
    let(:params) do
      {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: {
          payload: {
            actions: [
              { value: { approval_id: 999_999, message_approval_ids: [999_999] }.to_json }
            ]
          }
        }
      }
    end

    let(:handler) { described_class.new(params: params) }

    before do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:itildesk_approval).and_return(nil)
      allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(nil)
    end

    it 'does not raise NoMethodError when approval is nil' do
      expect { handler.call }.not_to raise_error
    end

    it 'never reaches the save path when approval is nil' do
      expect(::Approval::ApprovalActionService).not_to receive(:call)
      expect(ServiceBot::Services::SaveApprovalAction).not_to receive(:new)
      handler.call
    end

    it 'logs a warning so the missing approval can be traced' do
      expect(Rails.logger).to receive(:warn).with(/approval_lookup_failed/)
      handler.call
    end

    it 'returns a failure list-card response (not a 500) so GChat can render it' do
      result = handler.call
      expect(result).to be_a(Hash)
      expect(result[:type]).to eq('VIEW_UPDATE')
      expect(result[:view]).to be_a(Hash)
    end
  end

  describe '.APPROVAL_ACTIONS mapping / #action' do
    let(:approval_double) { double('Approval', id: 1) }

    before do
      allow_any_instance_of(described_class).to receive(:approval).and_return(approval_double)
      allow_any_instance_of(described_class).to receive(:save_approval_in_service).and_return(true)
      allow_any_instance_of(described_class).to receive(:approval_id).and_return(1)
      allow_any_instance_of(described_class).to receive(:message_approval_ids_list).and_return([1])
    end

    it 'maps the approve action_id to :approved' do
      handler = described_class.new(
        params: { action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM' }
      )
      builder = instance_double(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder, build: {})
      expect(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder)
        .to receive(:new).with(hash_including(interaction: :approved, success: true)).and_return(builder)
      handler.call
    end

    it 'maps the reject action_id to :rejected' do
      handler = described_class.new(
        params: {
          action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM',
          common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ['nope'] } } } }
        }.with_indifferent_access
      )
      builder = instance_double(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder, build: {})
      expect(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder)
        .to receive(:new).with(hash_including(interaction: :rejected)).and_return(builder)
      handler.call
    end

    it 'defaults unknown action_ids to :approved' do
      handler = described_class.new(params: { action_id: 'SOMETHING_ELSE' })
      builder = instance_double(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder, build: {})
      expect(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder)
        .to receive(:new).with(hash_including(interaction: :approved)).and_return(builder)
      handler.call
    end
  end

  describe '#call save path' do
    let(:params) do
      {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: {
          payload: {
            actions: [{ value: { approval_id: 1, message_approval_ids: [1] }.to_json }]
          }
        },
        common: {
          formInputs: {
            'approval_remark' => { 'stringInputs' => { 'value' => ['LGTM'] } }
          }
        }
      }.with_indifferent_access
    end
    let(:handler) { described_class.new(params: params) }

    before do
      stub_card = instance_double(
        ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder,
        build: { actionResponse: { type: 'UPDATE_MESSAGE' } }
      )
      allow(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder).to receive(:new).and_return(stub_card)
    end

    context 'when the resolved approval is a service-shaped Approval::Record::Base' do
      let(:service_approval) do
        d = double('Approval::Record::Base shaped', id: 1)
        allow(d).to receive(:is_a?) { |klass| klass == ::Approval::Record::Base }
        d
      end

      before do
        allow(handler).to receive(:approval).and_return(service_approval)
      end

      it 'calls ApprovalActionService and returns a success list-card on success' do
        resp = double('ApprovalActionServiceResp', success?: true)
        expect(::Approval::ApprovalActionService).to receive(:call).with(
          hash_including(
            params: hash_including(id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], remark: 'LGTM'),
            action: :update_approval
          )
        ).and_return(resp)

        result = handler.call
        expect(result[:type]).to eq('VIEW_UPDATE')
        expect(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder).to have_received(:new).with(
          hash_including(success: true, interaction: :approved)
        )
      end

      it 'returns a failure list-card when the service responds with success? == false' do
        resp = double('ApprovalActionServiceResp', success?: false)
        allow(::Approval::ApprovalActionService).to receive(:call).and_return(resp)
        result = handler.call
        expect(result[:type]).to eq('VIEW_UPDATE')
        expect(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder).to have_received(:new).with(
          hash_including(success: false)
        )
      end

      it 'never calls SaveApprovalAction (which would crash on completed?)' do
        allow(::Approval::ApprovalActionService).to receive(:call).and_return(double(success?: true))
        expect(ServiceBot::Services::SaveApprovalAction).not_to receive(:new)
        handler.call
      end

      it 'sends approval.id (service-side) and not the URL approval_id when they diverge' do
        diverging_service_approval = double('Approval::Record::Base shaped', id: 99_999)
        allow(diverging_service_approval).to receive(:is_a?) { |klass| klass == ::Approval::Record::Base }
        allow(handler).to receive(:approval).and_return(diverging_service_approval)

        resp = double('ApprovalActionServiceResp', success?: true)
        expect(::Approval::ApprovalActionService).to receive(:call).with(
          hash_including(params: hash_including(id: 99_999))
        ).and_return(resp)

        handler.call
      end
    end

    context 'when the resolved approval is local but exposes a service_id' do
      let(:local_with_service_id) { double('Itil::Approval', id: 1, service_id: 12_345) }

      before do
        allow(handler).to receive(:approval).and_return(local_with_service_id)
      end

      it 'prefers Itil::Approval#service_id over the URL approval_id' do
        resp = double('ApprovalActionServiceResp', success?: true)
        expect(::Approval::ApprovalActionService).to receive(:call).with(
          hash_including(params: hash_including(id: 12_345))
        ).and_return(resp)

        handler.call
      end

      it 'never falls back to SaveApprovalAction for a local row' do
        allow(::Approval::ApprovalActionService).to receive(:call).and_return(double(success?: true))
        expect(ServiceBot::Services::SaveApprovalAction).not_to receive(:new)
        handler.call
      end
    end

    context 'when the resolved approval is a bare local Itil::Approval (no service_id)' do
      let(:approval_record) { double('Itil::Approval', id: 1, service_id: nil) }

      before do
        allow(handler).to receive(:approval).and_return(approval_record)
      end

      it 'still routes through ApprovalActionService using approval_id as the service-side id' do
        resp = double('ApprovalActionServiceResp', success?: true)
        expect(::Approval::ApprovalActionService).to receive(:call).with(
          hash_including(params: hash_including(id: 1, remark: 'LGTM', approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]))
        ).and_return(resp)

        result = handler.call
        expect(result[:type]).to eq('VIEW_UPDATE')
      end

      it 'never calls SaveApprovalAction (the DB save path is intentionally retired on Gchat)' do
        allow(::Approval::ApprovalActionService).to receive(:call).and_return(double(success?: true))
        expect(ServiceBot::Services::SaveApprovalAction).not_to receive(:new)
        handler.call
      end

      it 'returns a failure card when ApprovalActionService responds with success?: false' do
        allow(::Approval::ApprovalActionService).to receive(:call).and_return(double(success?: false))
        handler.call
        expect(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder).to have_received(:new).with(
          hash_including(success: false)
        )
      end
    end
  end

  describe '#call lookup failure log shape' do
    let(:params) do
      {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: { payload: { actions: [{ value: { approval_id: 999_999 }.to_json }] } }
      }.with_indifferent_access
    end

    before do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:itildesk_approval).and_return(nil)
      allow_any_instance_of(ServiceBot::Approval::ServiceHandler).to receive(:approval).and_return(nil)
    end

    it 'includes the current user id in the warn line when User.current is set' do
      fake_user = double('User', id: 7777)
      allow(User).to receive(:current).and_return(fake_user)
      expect(Rails.logger).to receive(:warn).with(/user_id=7777/)
      described_class.new(params: params).call
    end

    it 'safely logs nil for user_id when User.current is nil (no NoMethodError)' do
      allow(User).to receive(:current).and_return(nil)
      expect(Rails.logger).to receive(:warn).with(/user_id=nil/)
      expect { described_class.new(params: params).call }.not_to raise_error
    end
  end

  describe '#form_input_value (remark extraction)' do
    let(:approval_record) { double('Itil::Approval', id: 1) }
    let(:base_params) do
      {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: { payload: { actions: [{ value: { approval_id: 1 }.to_json }] } }
      }
    end

    before do
      allow_any_instance_of(described_class).to receive(:approval).and_return(approval_record)
      allow_any_instance_of(described_class).to receive(:save_approval_in_service).and_return(true)
    end

    it 'reads the first value from a stringInputs array under common.formInputs' do
      params = base_params.merge(
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ['Hi'] } } } }
      ).with_indifferent_access
      handler = described_class.new(params: params)
      expect(handler.send(:remark)).to eq('Hi')
    end

    it 'reads a scalar string value as-is' do
      params = base_params.merge(
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => 'Hi2' } } } }
      ).with_indifferent_access
      handler = described_class.new(params: params)
      expect(handler.send(:remark)).to eq('Hi2')
    end

    it 'returns nil when the widget is absent' do
      handler = described_class.new(params: base_params)
      expect(handler.send(:remark)).to be_nil
    end

    it 'reads the remark from action_block.payload.common.formInputs (real GChat dialog payload)' do
      params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM',
        action_block: {
          payload: {
            actions: [{ value: { approval_id: 1 }.to_json }],
            common: {
              formInputs: {
                'approval_remark' => { 'stringInputs' => { 'value' => ['noot ok'] } }
              }
            }
          }
        }
      }.with_indifferent_access
      handler = described_class.new(params: params)
      expect(handler.send(:remark)).to eq('noot ok')
    end

    it 'returns nil for a whitespace-only remark so the caller can short-circuit' do
      params = base_params.merge(
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ["   \n  "] } } } }
      ).with_indifferent_access
      handler = described_class.new(params: params)
      expect(handler.send(:remark)).to be_nil
    end

    # Pin line 74 else branch. +stringInputs.value+ is *normally* a String or
    # Array of String, but Google Chat could (in theory) deliver any JSON
    # scalar; the helper must return the value as-is rather than blow up on
    # +.strip+.
    it 'returns the value as-is when it is neither a String nor an Array (line 74 else branch)' do
      params = base_params.merge(
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => 42 } } } }
      ).with_indifferent_access
      handler = described_class.new(params: params)
      expect(handler.send(:remark)).to eq(42)
    end
  end

  # Pin lines 80 + 88: +form_input_widget+ must return the *first* matching
  # source from +form_input_sources+ (line 80) and +form_input_sources+ must
  # include +action_block.payload.common.formInputs+ as the second source
  # (line 88) so SUBMIT_DIALOG payloads -- where the form inputs are nested
  # under +action_block.payload.common+ rather than at the top level --
  # still resolve the remark.
  describe '#form_input_widget priority across sources (lines 80, 88)' do
    let(:approval_record) { double('Itil::Approval', id: 1) }

    before do
      allow_any_instance_of(described_class).to receive(:approval).and_return(approval_record)
      allow_any_instance_of(described_class).to receive(:save_approval_in_service).and_return(true)
    end

    it 'prefers the top-level common.formInputs source when both are present (line 80 truthy branch)' do
      params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: {
          payload: {
            actions: [{ value: { approval_id: 1 }.to_json }],
            common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ['NESTED'] } } } }
          }
        },
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ['TOP'] } } } }
      }.with_indifferent_access
      handler = described_class.new(params: params)
      expect(handler.send(:remark)).to eq('TOP')
    end

    it 'falls through to action_block.payload.common.formInputs when top-level source is missing (line 80 false branch + line 88)' do
      params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: {
          payload: {
            actions: [{ value: { approval_id: 1 }.to_json }],
            common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ['NESTED'] } } } }
          }
        }
      }.with_indifferent_access
      handler = described_class.new(params: params)
      expect(handler.send(:remark)).to eq('NESTED')
    end

    it 'returns nil when neither source has the requested widget (line 80 loop falls through)' do
      params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: {
          payload: {
            actions: [{ value: { approval_id: 1 }.to_json }],
            common: { formInputs: { 'unrelated_field' => { 'stringInputs' => { 'value' => ['x'] } } } }
          }
        },
        common: { formInputs: { 'another_field' => { 'stringInputs' => { 'value' => ['y'] } } } }
      }.with_indifferent_access
      handler = described_class.new(params: params)
      expect(handler.send(:remark)).to be_nil
    end

    it 'compacts out a missing action_block.payload.common.formInputs source (line 88 nil-safe)' do
      params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: { payload: { actions: [{ value: { approval_id: 1 }.to_json }] } },
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ['TOP-ONLY'] } } } }
      }.with_indifferent_access
      handler = described_class.new(params: params)
      expect(handler.send(:remark)).to eq('TOP-ONLY')
    end

    # Pin line 88's +&.+ safe-nav specifically. +action_block_payload_hash+
    # returns nil when +action_block.payload+ is a String (the collab proxy
    # variant: +payload: 'FS_SERVICE_BOT_..._IN_DM'+) or missing entirely;
    # without the safe-nav we'd NoMethodError on +nil#dig+ instead of
    # cleanly compacting the source out.
    it 'safe-navs when action_block.payload is a String (collab proxy variant -- line 88 &.)' do
      params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: { payload: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM' },
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ['STRING-PAYLOAD'] } } } }
      }.with_indifferent_access
      handler = described_class.new(params: params)
      expect { handler.send(:remark) }.not_to raise_error
      expect(handler.send(:remark)).to eq('STRING-PAYLOAD')
    end

    it 'safe-navs when action_block is missing entirely (line 88 &. + line 87 dig fallback)' do
      params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ['NO-ACTION-BLOCK'] } } } }
      }.with_indifferent_access
      handler = described_class.new(params: params)
      expect { handler.send(:remark) }.not_to raise_error
      expect(handler.send(:remark)).to eq('NO-ACTION-BLOCK')
    end

    it 'returns nil and does not raise when both sources are unreachable (line 88 &. + missing top-level)' do
      params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: { payload: 'STRING_PAYLOAD' }
      }.with_indifferent_access
      handler = described_class.new(params: params)
      expect { handler.send(:remark) }.not_to raise_error
      expect(handler.send(:remark)).to be_nil
    end

    # Belt-and-braces explicit pin for line 88's +&.+ safe-nav else branch.
    # Ruby's branch coverage can be flaky around safe-nav on method-call
    # receivers (vs. local variables) -- some Ruby versions only emit the
    # safe-nav branches when the receiver is a local. Stub
    # +action_block_payload_hash+ directly to nil so the runtime *must* go
    # through the safe-nav else branch on line 88, which makes coverage
    # reporting unambiguous regardless of Ruby/SimpleCov version.
    it 'short-circuits line 88 when action_block_payload_hash is stubbed to nil (explicit safe-nav else)' do
      params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ['STUBBED'] } } } }
      }.with_indifferent_access
      handler = described_class.new(params: params)
      allow(handler).to receive(:action_block_payload_hash).and_return(nil)
      expect(handler.send(:remark)).to eq('STUBBED')
    end

    it 'short-circuits line 88 even when both helpers return nil (form_input_sources -> [])' do
      handler = described_class.new(params: {}.with_indifferent_access)
      allow(handler).to receive(:action_block_payload_hash).and_return(nil)
      expect(handler.send(:form_input_sources)).to eq([])
    end
  end

  describe '#card_message_approval_ids' do
    let(:approval_record) { double('Itil::Approval', id: 42) }

    before do
      allow_any_instance_of(described_class).to receive(:approval).and_return(approval_record)
      allow_any_instance_of(described_class).to receive(:save_approval_in_service).and_return(true)
    end

    it 'falls back to [approval_id] when message_approval_ids_list is empty' do
      params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: { payload: { actions: [{ value: { approval_id: 42 }.to_json }] } }
      }.with_indifferent_access
      handler = described_class.new(params: params)

      expect(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder)
        .to receive(:new).with(hash_including(message_approval_ids: [42]))
        .and_return(instance_double(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder, build: {}))

      handler.call
    end
  end

  # Mandatory-remark guard for the Reject flow. GChat's textInput has no
  # native +required+ flag, so this is enforced server-side: when the user
  # submits the reject dialog with an empty/whitespace remark, we must
  # re-open the dialog with an inline error rather than persist the reject
  # against an empty remark. Approve stays optional to mirror Slack's
  # established behaviour (approve_modal optional: true, reject_modal not).
  describe 'reject flow requires a non-blank remark (server-side guard)' do
    let(:approval_record) { double('Itil::Approval', id: 7, service_id: nil) }

    let(:reject_params_without_remark) do
      {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM',
        action_block: {
          payload: {
            actions: [{ value: { approval_id: 7, message_approval_ids: [7, 8] }.to_json }]
          }
        }
      }.with_indifferent_access
    end

    let(:reject_params_with_blank_remark) do
      reject_params_without_remark.deep_merge(
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ["   \n  "] } } } }
      ).with_indifferent_access
    end

    before do
      allow_any_instance_of(described_class).to receive(:approval).and_return(approval_record)
    end

    it 'does NOT call ApprovalActionService when the reject remark is missing' do
      expect(::Approval::ApprovalActionService).not_to receive(:call)
      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        gchat_experience_response: { 'actionResponse' => { 'type' => 'DIALOG' } }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)

      described_class.new(params: reject_params_without_remark).call
    end

    it 'does NOT call ApprovalActionService when the reject remark is whitespace-only' do
      expect(::Approval::ApprovalActionService).not_to receive(:call)
      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        gchat_experience_response: { 'actionResponse' => { 'type' => 'DIALOG' } }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)

      described_class.new(params: reject_params_with_blank_remark).call
    end

    it 're-renders the reject modal (gchat_reject_modal) with a remark_required error_message' do
      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        gchat_experience_response: { 'actionResponse' => { 'type' => 'DIALOG' } }
      )
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(
          template: :gchat_reject_modal,
          template_params: hash_including(
            error_message: I18n.t('integrations.slack_template.remark_required')
          )
        )
      ).and_return(factory)

      described_class.new(params: reject_params_without_remark).call
    end

    it 'preserves approval_id and message_approval_ids in submit_payload so the user can re-submit' do
      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        gchat_experience_response: { 'actionResponse' => { 'type' => 'DIALOG' } }
      )
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(
          template_params: hash_including(
            submit_payload: { approval_id: 7, message_approval_ids: [7, 8] }
          )
        )
      ).and_return(factory)

      described_class.new(params: reject_params_without_remark).call
    end

    it 'wraps the re-rendered dialog through ResponseWrapper (top-level :view envelope, no double-wrap of DIALOG)' do
      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        gchat_experience_response: { 'actionResponse' => { 'type' => 'DIALOG', 'dialogAction' => { 'dialog' => {} } } }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)

      result = described_class.new(params: reject_params_without_remark).call
      expect(result).to include(:view)
      expect(result[:view].dig(:actionResponse, :type)).to eq('DIALOG')
    end

    it 'still proceeds to save when reject is submitted with a real remark' do
      params = reject_params_without_remark.deep_merge(
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => ['Not approving this'] } } } }
      ).with_indifferent_access
      resp = double('ApprovalActionServiceResp', success?: true)
      expect(::Approval::ApprovalActionService).to receive(:call).with(
        hash_including(params: hash_including(remark: 'Not approving this',
                                              approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected]))
      ).and_return(resp)
      allow(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder)
        .to receive(:new)
        .and_return(instance_double(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder,
                                    build: { actionResponse: { type: 'UPDATE_MESSAGE' } }))

      described_class.new(params: params).call
    end

    # Regression guard: Approve must NOT inherit reject's mandatory-remark
    # behaviour. Slack's approve_modal sets +optional: true+ on the input;
    # we must keep parity so an empty approve remark still saves.
    it 'does NOT block Approve with an empty remark (parity with Slack approve_modal optional: true)' do
      approve_params = {
        action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_APPROVE_IN_DM',
        action_block: { payload: { actions: [{ value: { approval_id: 7 }.to_json }] } },
        common: { formInputs: { 'approval_remark' => { 'stringInputs' => { 'value' => [''] } } } }
      }.with_indifferent_access

      resp = double('ApprovalActionServiceResp', success?: true)
      expect(::Approval::ApprovalActionService).to receive(:call).with(
        hash_including(params: hash_including(approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]))
      ).and_return(resp)
      allow(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder)
        .to receive(:new)
        .and_return(instance_double(ServiceBot::ExperienceHandler::Gchat::Approval::ApprovalListCardBuilder,
                                    build: { actionResponse: { type: 'UPDATE_MESSAGE' } }))
      expect(ServiceBot::Actions::MessagePayloadFactory).not_to receive(:new)

      described_class.new(params: approve_params).call
    end
  end
end
