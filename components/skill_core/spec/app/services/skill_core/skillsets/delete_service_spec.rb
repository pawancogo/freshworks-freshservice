# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SkillCore::Skillsets::DeleteService, type: :service do
  setup :activate_authlogic

  let(:workspace) { Workspace.current }
  let(:workspace_id) { workspace.display_id }

  before do
    @account = Account.fetch_by_id(@account.id).make_current
    login_admin
    @account.workspaces.primary_workspace.make_current
    allow(::Config).to receive(:ws_skillset_config).and_return({ published_exists: true })
    skillset_config_row = instance_double(
      Config,
      config: { published_exists: true },
      update_column: true
    )
    allow(::Config).to receive(:ws_skillset).and_return(skillset_config_row)
  end

  describe '#call' do
    it 'uses SkillCore::Skillsets::BaseService::MAX_RETRIES for optimistic locking' do
      expect(SkillCore::Skillsets::BaseService::MAX_RETRIES).to eq(3)
    end

    context 'when skillset is a new draft' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "New draft #{SecureRandom.hex(4)}",
          description: 'Draft body'
        )
      end

      it 'hard deletes the draft' do
        service = described_class.new(skillset: skillset, options: { workspace: workspace })

        expect { service.call }.to change { SkillCore::Skillset.exists?(skillset.id) }.from(true).to(false)
        expect(service).to be_success
      end

      context 'when destroy! raises ActiveRecord::StaleObjectError' do
        context 'when destroy succeeds on a later attempt' do
          it 'retries the transaction and returns success' do
            attempts = 0
            allow_any_instance_of(SkillCore::Skillset).to receive(:destroy!).and_wrap_original do |orig, *args, &block|
              attempts += 1
              raise ActiveRecord::StaleObjectError.new(orig.receiver, 'destroy') if attempts < 2
              orig.call(*args, &block)
            end

            service = described_class.new(skillset: skillset, options: { workspace: workspace })
            expect(service.call).to be true
            expect(service).to be_success
            expect(attempts).to eq(2)
          end
        end

        context 'when destroy! keeps raising until MAX_RETRIES is exhausted' do
          it 'returns failure with stale_object error on the record' do
            allow(I18n).to receive(:t).with('activerecord.errors.models.skillset.stale_object').and_return('out of sync')

            attempts = 0
            allow_any_instance_of(SkillCore::Skillset).to receive(:destroy!).and_wrap_original do |orig, *_args|
              attempts += 1
              raise ActiveRecord::StaleObjectError.new(orig.receiver, 'destroy')
            end

            service = described_class.new(skillset: skillset, options: { workspace: workspace })
            result = service.call

            expect(result).to be false
            expect(service).to be_failure
            expect(service.response).to be_a(SkillCore::Skillset)
            expect(service.response.errors[:base]).to include('out of sync')
            expect(attempts).to eq(SkillCore::Skillsets::BaseService::MAX_RETRIES)
          end
        end
      end
    end

    context 'when skillset is a draft tied to a published parent' do
      let!(:published) do
        FactoryBot.create(
          :skillset,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Parent #{SecureRandom.hex(4)}",
          description: 'Published',
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          is_latest_version: true
        )
      end

      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: published.id,
          name: "Child draft #{SecureRandom.hex(4)}",
          description: 'Draft',
          is_latest_version: true
        )
      end

      before { published.update_column(:is_latest_version, false) }

      it 'marks the draft as deleted' do
        service = described_class.new(skillset: skillset, options: { workspace: workspace })

        expect(service.call).to be true
        expect(SkillCore::Skillset.exists?(skillset.id)).to be(true)

        skillset.reload
        expect(skillset.deleted?).to be(true)
        expect(service).to be_success
      end
    end

    context 'when skillset is published and active' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Published #{SecureRandom.hex(4)}",
          description: 'Live skillset',
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          is_latest_version: true
        )
      end

      it 'returns failure from delegator' do
        service = described_class.new(skillset: skillset, options: { workspace: workspace })

        expect(service.call).to be false
        expect(service).to be_failure
        expect(service.response).to be_a(SkillCore::Skillsets::SkillsetDelegator)
      end
    end

    context 'when skillset is published and archived' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :archived,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Published archived #{SecureRandom.hex(4)}",
          description: 'Archived skillset',
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          is_latest_version: true
        )
      end

      it 'creates a latest deleted draft under the published row and demotes the published copy', testID: 61807179 do
        service = described_class.new(skillset: skillset, options: { workspace: workspace })

        expect(service.call).to be true

        skillset.reload
        expect(skillset.is_latest_version).to be(false)

        deleted_draft = SkillCore::Skillset.find_by(parent_id: skillset.id, is_latest_version: true)
        expect(deleted_draft).to be_present
        expect(deleted_draft.deleted?).to be(true)
        expect(service).to be_success
      end
    end

    context '#update_last_modified_at_in_config' do
      let(:existing_config) { { published_exists: true } }
      let(:config_record) { instance_double(Config, config: existing_config, update_column: true) }

      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft #{SecureRandom.hex(4)}",
          description: 'Draft body'
        )
      end

      before { allow(::Config).to receive(:ws_skillset).and_return(config_record) }

      it 'stamps last_modified_at in the ws_skillset config after a successful delete' do
        modified_time = Time.utc(2024, 6, 15, 12, 0, 0)
        allow(Time.zone).to receive(:now).and_return(modified_time)

        service = described_class.new(skillset: skillset, options: { workspace: workspace })
        service.call

        expect(config_record).to have_received(:update_column).with(
          :config,
          hash_including(last_modified_at: modified_time.utc.iso8601)
        )
      end

      it 'does not update config when the transaction fails' do
        allow(I18n).to receive(:t).with('activerecord.errors.models.skillset.stale_object').and_return('out of sync')
        allow_any_instance_of(SkillCore::Skillset).to receive(:destroy!).and_wrap_original do |orig, *_args|
          raise ActiveRecord::StaleObjectError.new(orig.receiver, 'destroy')
        end

        described_class.new(skillset: skillset, options: { workspace: workspace }).call

        expect(config_record).not_to have_received(:update_column)
      end

      it 'does not update config when delegator validation fails' do
        service = described_class.new(skillset: nil, options: { workspace: workspace })
        allow(service).to receive(:delegator).and_return(
          instance_double(SkillCore::Skillsets::SkillsetDelegator, valid?: false)
        )

        service.call

        expect(config_record).not_to have_received(:update_column)
      end
    end
  end
end
