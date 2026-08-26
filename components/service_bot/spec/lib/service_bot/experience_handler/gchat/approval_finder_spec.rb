# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Gchat::ApprovalFinder, type: :unit do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::ExperienceHandler::Gchat::ApprovalFinder
      def initialize(params)
        @params = params
      end
    end
  end

  let(:approval_id) { 62984 }
  let(:params) do
    {
      action_block: {
        payload: {
          actions: [
            { value: { approval_id: approval_id, message_approval_ids: [approval_id] }.to_json }
          ]
        }
      }
    }
  end

  let(:finder) { dummy_class.new(params) }
  let(:service_handler) { instance_double(ServiceBot::Approval::ServiceHandler) }

  before do
    @account.make_current
    @agent.make_current
    allow(ServiceBot::Approval::ServiceHandler).to receive(:new)
      .with(approval_id: approval_id).and_return(service_handler)
  end

  # Regression: this is the exact production scenario that reproduced
  # +approval_not_found_response+ (empty +cardsV2+) even though the
  # +show_my_approvals+ list -- which *always* reads from the microservice --
  # had just rendered the same approval. Before the fix the modal opener
  # trusted the account flag and never fell back.
  context 'when approvals_writes_to_service? is false but only the microservice has the row' do
    let(:service_approval) { double('Approval::Record::Base', id: approval_id) }

    before do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      allow(service_handler).to receive(:itildesk_approval).and_return(nil)
      allow(service_handler).to receive(:approval).and_return(service_approval)
    end

    it 'falls back to approval_from_service and returns the service row' do
      expect(finder.approval).to eq(service_approval)
    end
  end

  # Symmetric regression: service-mode account whose microservice briefly has no
  # row (sync lag on a freshly-upserted local approval) must not swallow the
  # approval that already exists in the local DB.
  context 'when approvals_writes_to_service? is true but only the local DB has the row' do
    let(:db_approval) { double('Itil::Approval', id: approval_id) }

    before do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow(service_handler).to receive(:approval).and_return(nil)
      allow(service_handler).to receive(:itildesk_approval).and_return(db_approval)
    end

    it 'falls back to approval_from_db and returns the local row' do
      expect(finder.approval).to eq(db_approval)
    end
  end

  context 'when both backends have the row' do
    let(:service_approval) { double('Approval::Record::Base', id: approval_id) }
    let(:db_approval) { double('Itil::Approval', id: approval_id) }

    it 'prefers the service row when the account writes to the service' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      allow(service_handler).to receive(:approval).and_return(service_approval)
      allow(service_handler).to receive(:itildesk_approval).and_return(db_approval)

      expect(finder.approval).to eq(service_approval)
    end

    it 'prefers the DB row when the account does not write to the service' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      allow(service_handler).to receive(:itildesk_approval).and_return(db_approval)
      allow(service_handler).to receive(:approval).and_return(service_approval)

      expect(finder.approval).to eq(db_approval)
    end
  end

  context 'when neither backend has the row' do
    before do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      allow(service_handler).to receive(:itildesk_approval).and_return(nil)
      allow(service_handler).to receive(:approval).and_return(nil)
    end

    it 'returns nil (and ApprovalAction/ModalOpen nil-guards take over)' do
      expect(finder.approval).to be_nil
    end
  end

  # Regression for the production 500 we hit when collab proxied a
  # +REQUEST_DIALOG+ event with +action_block.payload+ as a bare String
  # (the action_id repeated) instead of a Hash containing +actions+ /
  # +parameters+. Previously this blew up with
  # "String does not have #dig method" inside +ApprovalFinder#actions+.
  context 'when action_block.payload is a String (collab proxy variant)' do
    let(:params) do
      {
        action_id: 'FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM',
        action_block: {
          payload_type: 'APP_HOME',
          payload: 'FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM',
          action_id: 'FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM',
          scope: 'DM'
        }
      }.with_indifferent_access
    end

    before do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(false)
      allow(Rails.logger).to receive(:warn)
    end

    it 'does not raise and yields a nil approval_id' do
      expect { finder.approval_id }.not_to raise_error
      expect(finder.approval_id).to be_nil
    end

    it 'logs that the approval context was not delivered by the proxy' do
      finder.approval_id
      expect(Rails.logger).to have_received(:warn).with(/approval_context_missing/)
    end
  end

  # Regression: when collab forwards GChat +common.parameters+ at the top
  # level, +dialog_parameter_context+ must extract the embedded JSON blob
  # under the "value" key.
  context 'when collab forwards GChat common.parameters at the top level' do
    let(:params) do
      {
        action_id: 'FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM',
        action_block: { payload: 'FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM' },
        common: {
          invokedFunction: 'FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM',
          parameters: [
            { key: 'value', value: { approval_id: approval_id, message_approval_ids: [approval_id] }.to_json }
          ]
        }
      }.with_indifferent_access
    end

    it 'recovers approval_id from common.parameters' do
      expect(finder.approval_id.to_i).to eq(approval_id)
    end
  end

  context 'when GChat forwards a SUBMIT_DIALOG payload' do
    let(:json_value) { { approval_id: approval_id, message_approval_ids: [approval_id] }.to_json }

    context 'with parameters under payload.action.parameters (array form)' do
      let(:params) do
        {
          action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM',
          action_block: {
            payload: {
              dialogEventType: 'SUBMIT_DIALOG',
              action: {
                actionMethodName: 'FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM',
                parameters: [{ key: 'value', value: json_value }]
              }
            }
          }
        }.with_indifferent_access
      end

      it 'recovers approval_id from payload.action.parameters' do
        expect(finder.approval_id.to_i).to eq(approval_id)
      end
    end

    context 'with parameters under payload.common.parameters (hash form)' do
      let(:params) do
        {
          action_id: 'FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM',
          action_block: {
            payload: {
              dialogEventType: 'SUBMIT_DIALOG',
              common: {
                invokedFunction: 'FS_SERVICE_BOT_GCHAT_APPROVAL_REJECT_IN_DM',
                parameters: { 'value' => json_value }
              }
            }
          }
        }.with_indifferent_access
      end

      it 'recovers approval_id from payload.common.parameters hash' do
        expect(finder.approval_id.to_i).to eq(approval_id)
      end
    end
  end

  describe '#message_approval_ids_list' do
    it 'returns normalised list (ints, zeros removed)' do
      expect(finder.message_approval_ids_list).to eq([approval_id])
    end

    it 'returns nil when no ids are present' do
      empty_params = { action_block: { payload: { actions: [{ value: { approval_id: approval_id }.to_json }] } } }
      expect(dummy_class.new(empty_params).message_approval_ids_list).to be_nil
    end

    it 'filters out zeros and strings that parse to zero' do
      # Use distinct survivors ('7' and 8) so the assertion stays focused on
      # the zero-filter behavior; the source intentionally does NOT de-dupe.
      params = {
        action_block: {
          payload: {
            actions: [{ value: { approval_id: approval_id, message_approval_ids: ['0', 'abc', '7', 8] }.to_json }]
          }
        }
      }
      expect(dummy_class.new(params).message_approval_ids_list).to eq([7, 8])
    end
  end

  describe '#dialog_parameter_context error handling' do
    it 'returns an empty indifferent hash when the JSON is malformed' do
      params = {
        action_block: {
          payload: {
            common: { parameters: [{ key: 'value', value: '{not-json' }] }
          }
        }
      }
      ctx = dummy_class.new(params).dialog_parameter_context
      expect(ctx).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(ctx).to be_empty
    end
  end

  describe '#button_action_value' do
    it 'returns {} when first action has no value' do
      params = { action_block: { payload: { actions: [{}] } } }
      expect(dummy_class.new(params).button_action_value).to eq({})
    end

    it 'returns an empty indifferent hash when the JSON is malformed' do
      params = { action_block: { payload: { actions: [{ value: '{oops' }] } } }
      result = dummy_class.new(params).button_action_value
      expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(result).to be_empty
    end
  end

  describe '#private_metadata' do
    it 'returns {} when the metadata is not a JSON string' do
      params = {
        action_block: { payload: { view: { privateMetadata: 'not-json{' } } }
      }
      expect(dummy_class.new(params).send(:private_metadata)).to eq({})
    end

    it 'parses view.privateMetadata JSON when present' do
      meta = { approval_id: approval_id }.to_json
      params = {
        action_block: { payload: { view: { privateMetadata: meta } } }
      }
      expect(dummy_class.new(params).send(:private_metadata)).to eq('approval_id' => approval_id)
    end
  end

  # Without the +return unless approval_id+ guards, +ServiceHandler.new(approval_id: nil)+
  # would fire (the proxy then 400s on the missing id). The guards short-circuit before
  # any backend hop -- both lookups must be cheap noops on a missing id so that
  # +ApprovalAction+ can safely surface its "lookup failed" failure card.
  describe 'lookup short-circuits when approval_id is missing' do
    let(:params_without_id) do
      # No actions, no common.parameters, no view.privateMetadata -> approval_id is nil.
      { action_block: { payload: { actions: [{}] } } }.with_indifferent_access
    end

    before do
      allow(Rails.logger).to receive(:warn) # +preserved_context+ logs +approval_context_missing+.
    end

    it '#approval_from_db returns nil without ever building a ServiceHandler' do
      expect(ServiceBot::Approval::ServiceHandler).not_to receive(:new)
      expect(dummy_class.new(params_without_id).approval_from_db).to be_nil
    end

    it '#approval_from_service returns nil without ever building a ServiceHandler' do
      expect(ServiceBot::Approval::ServiceHandler).not_to receive(:new)
      expect(dummy_class.new(params_without_id).approval_from_service).to be_nil
    end
  end

  # +parse_value_entry+ is the per-source step inside +dialog_parameter_context+;
  # if a particular source has no +"value"+ entry (e.g. +parameters: [{ key: 'foo' }]+
  # or an empty array), we must return nil cleanly so the loop tries the next source
  # instead of feeding +nil+ into +JSON.parse+ and raising.
  # Pin the +return parsed.with_indifferent_access if context_payload_valid?(parsed)+
  # branch (line 46). Without this, valid sources whose +parsed+ blob is a
  # Hash-but-no-+approval_id+ would silently fall through and the next source
  # would never be tried (because the loop would have already advanced past
  # them on the symbol-vs-string-key check).
  describe '#dialog_parameter_context (line 46 -- early return on first valid source)' do
    let(:json_value) { { approval_id: approval_id, message_approval_ids: [approval_id] }.to_json }

    it 'returns the parsed payload as a HashWithIndifferentAccess for the first matching source' do
      params = {
        action_block: {
          payload: {
            common: { parameters: [{ key: 'value', value: json_value }] }
          }
        }
      }.with_indifferent_access
      ctx = dummy_class.new(params).dialog_parameter_context

      expect(ctx).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(ctx[:approval_id]).to eq(approval_id)
      expect(ctx['approval_id']).to eq(approval_id)
    end

    it 'skips sources whose parsed Hash has no approval_id and tries the next' do
      params = {
        common: { parameters: [{ key: 'value', value: { other: 'meta' }.to_json }] },
        action_block: {
          payload: {
            common: { parameters: [{ key: 'value', value: json_value }] }
          }
        }
      }.with_indifferent_access

      expect(dummy_class.new(params).dialog_parameter_context[:approval_id]).to eq(approval_id)
    end
  end

  describe '#parse_value_entry (private)' do
    it 'returns nil when the source has no value entry (skip to next source)' do
      params = { action_block: { payload: { common: { parameters: [{ key: 'unrelated' }] } } } }
      finder = dummy_class.new(params)
      expect(finder.send(:parse_value_entry, params[:action_block][:payload][:common][:parameters])).to be_nil
    end

    it 'returns nil for an empty parameters array' do
      finder = dummy_class.new({})
      expect(finder.send(:parse_value_entry, [])).to be_nil
    end
  end

  # +parse_value_entry+'s last line is +parsed.is_a?(Hash) ? parsed.with_indifferent_access : parsed+
  # (line 102). The Hash branch is hit by every dialog-payload spec above, but a
  # malicious / malformed payload could deliver a JSON Array or scalar at the
  # +"value"+ key. Rather than dropping it (and silently falling through to
  # +context_payload_valid?+ which requires a Hash), we return the raw parsed
  # value so the caller can decide. Pin both branches so a refactor can't
  # accidentally swap to +.with_indifferent_access+ unconditionally (which
  # would NoMethodError on Array/Integer).
  describe '#parse_value_entry (line 102 -- non-Hash JSON branch)' do
    let(:finder) { dummy_class.new({}) }

    it 'returns the parsed value as-is when JSON.parse yields an Array' do
      parameters = [{ key: 'value', value: '[1, 2, 3]' }]
      expect(finder.send(:parse_value_entry, parameters)).to eq([1, 2, 3])
    end

    it 'returns the parsed value as-is when JSON.parse yields a numeric scalar' do
      parameters = [{ key: 'value', value: '42' }]
      expect(finder.send(:parse_value_entry, parameters)).to eq(42)
    end

    it 'returns the parsed value as-is when JSON.parse yields a String scalar' do
      parameters = [{ key: 'value', value: '"plain-string"' }]
      expect(finder.send(:parse_value_entry, parameters)).to eq('plain-string')
    end

    it 'wraps a parsed Hash in HashWithIndifferentAccess (line 102 truthy branch)' do
      parameters = [{ key: 'value', value: '{"approval_id":7}' }]
      parsed = finder.send(:parse_value_entry, parameters)
      expect(parsed).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(parsed[:approval_id]).to eq(7)
      expect(parsed['approval_id']).to eq(7)
    end
  end

  # +indifferent_params+ memoises a HashWithIndifferentAccess view of +@params+
  # (line 131). All production call sites pass either a Hash or an HWIA, so the
  # truthy +respond_to?(:with_indifferent_access)+ branch is always taken.
  # The else branch is a defensive guard -- if a future caller hands a plain
  # Object we should still return it cleanly instead of crashing on the
  # +.with_indifferent_access+ method-missing.
  describe '#indifferent_params (line 131 -- defensive non-Hash branch)' do
    it 'returns @params as-is when it does not respond to :with_indifferent_access' do
      custom = Struct.new(:x).new(1)
      finder = dummy_class.new(custom)
      expect(finder.send(:indifferent_params)).to be(custom)
    end

    it 'wraps a plain Hash in HWIA (line 131 truthy branch)' do
      finder = dummy_class.new({ a: 1 })
      ip = finder.send(:indifferent_params)
      expect(ip).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(ip[:a]).to eq(1)
      expect(ip['a']).to eq(1)
    end

    it 'memoises the wrapper across calls so dialog dispatch only pays the cost once' do
      finder = dummy_class.new({ a: 1 })
      first = finder.send(:indifferent_params)
      second = finder.send(:indifferent_params)
      expect(first.object_id).to eq(second.object_id)
    end
  end
end
