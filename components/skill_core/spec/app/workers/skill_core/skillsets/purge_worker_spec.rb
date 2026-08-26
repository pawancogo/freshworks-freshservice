# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe SkillCore::Skillsets::PurgeWorker, type: :worker do
  setup :activate_authlogic

  let(:worker) { described_class.new }
  let(:account) { @account }
  let(:workspace_id) { 12345 }
  let(:skillset_ids) { [101, 202] }
  let(:job_args) { { workspace_id: workspace_id, skillset_ids: skillset_ids } }

  before do
    login_admin
    @account.make_current
  end

  describe '#perform' do
    context 'when purge succeeds' do
      let(:purge_service) { instance_double(SkillCore::Skillsets::PurgeService, call: nil) }

      before do
        allow(SkillCore::Skillsets::PurgeService).to receive(:new).with(
          workspace_id: workspace_id,
          skillset_ids: skillset_ids
        ).and_return(purge_service)
      end

      it 'invokes PurgeService for the workspace' do
        expect(purge_service).to receive(:call)
        worker.perform(job_args)
      end

      it 'does not raise' do
        expect { worker.perform(job_args) }.not_to raise_error
      end
    end

    context 'when purge raises' do
      let(:error_message) { 'purge failed' }

      before do
        allow(Account).to receive(:current).and_return(@account)
        allow(SkillCore::Skillsets::PurgeService).to receive(:new).with(
          workspace_id: workspace_id,
          skillset_ids: skillset_ids
        ).and_raise(StandardError.new(error_message))
        allow(TaggedLogWriter).to receive(:error)
      end

      it 'logs with SKILLSET-PURGE tag and workspace/account context' do
        expect(TaggedLogWriter).to receive(:error).with(
          hash_including(
            tag: 'SKILLSET-PURGE',
            msg: a_string_matching(/workspace: #{workspace_id}.*account: #{account.id}.*#{error_message}/m)
          )
        )
        expect { worker.perform(job_args) }.to raise_error(StandardError, error_message)
      end

      it 're-raises the error' do
        expect { worker.perform(job_args) }.to raise_error(StandardError, error_message)
      end
    end
  end
end
