# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SkillCore::Skillsets::UpdateService, type: :service do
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

    context 'when skillset is published' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Published #{SecureRandom.hex(4)}",
          description: 'Original body',
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          is_latest_version: true
        )
      end

      let(:new_name) { "Renamed #{SecureRandom.hex(4)}" }

      let(:params) do
        {
          name: new_name,
          description: skillset.description,
          meta: { keywords: [], sample_ticket_ids: [] },
          version: skillset.lock_version
        }
      end

      it 'persists a draft with the new fields and marks the published row as not latest', testID: %w[61806996] do
        service = described_class.new(params: params, skillset: skillset, options: { workspace: workspace })

        expect(service.call).to be true
        expect(service).to be_success

        skillset.reload
        expect(skillset.is_latest_version).to be(false)
        expect(skillset.name).not_to eq(new_name)

        draft = SkillCore::Skillset.find_by(parent_id: skillset.id, is_latest_version: true)
        expect(draft).to be_present
        expect(draft).to be_draft
        expect(draft.name).to eq(new_name)
        expect(draft.description).to eq(skillset.description)
      end
    end

    context '#meta update' do
      before do
        allow(SkillCore::Skillsets::ConflictValidator).to receive(:new).and_return(
          instance_double(SkillCore::Skillsets::ConflictValidator, valid?: true, conflicts: {})
        )
        allow(SkillCore::EntityFetchService).to receive(:fetch_tickets) do |display_ids:|
          tickets_scope = instance_double('TicketsScope')
          allow(tickets_scope).to receive(:pluck).with(:display_id).and_return(Array(display_ids))
          tickets_scope
        end
        allow(SkillCore::EntityFetchService).to receive(:fetch_permissible_tickets) do |display_ids:|
          permissible_scope = instance_double('PermissibleTicketsScope')
          allow(permissible_scope).to receive(:pluck).with(:display_id).and_return(Array(display_ids))
          permissible_scope
        end
      end

      context 'when published' do
        let!(:skillset) do
          FactoryBot.create(
            :skillset,
            account_id: @account.id,
            workspace_id: workspace_id,
            name: "Published #{SecureRandom.hex(4)}",
            description: 'Original body',
            status: SkillCore::Skillsets::Constants::STATUS[:published],
            is_latest_version: true,
            meta: { keywords: %w[a b], sample_ticket_ids: [7] }
          )
        end

        let(:base_params) do
          { name: skillset.name, description: skillset.description, version: skillset.lock_version }
        end

        it 'creates new draft and updates only keywords' do
          expect(
            described_class.new(
              params: base_params.merge(meta: { keywords: %w[x y z] }),
              skillset: skillset,
              options: { workspace: workspace }
            ).call
          ).to be true

          draft = SkillCore::Skillset.find_by!(parent_id: skillset.id, is_latest_version: true)
          expect(draft.meta[:keywords]).to eq(%w[x y z])
          expect(draft.meta[:sample_ticket_ids]).to eq([7])
        end

        it 'creates new draft and updates only sample_ticket_ids' do
          expect(
            described_class.new(
              params: base_params.merge(meta: { sample_ticket_ids: [42] }),
              skillset: skillset,
              options: { workspace: workspace }
            ).call
          ).to be true

          draft = SkillCore::Skillset.find_by!(parent_id: skillset.id, is_latest_version: true)
          expect(draft.meta[:keywords]).to eq(%w[a b])
          expect(draft.meta[:sample_ticket_ids]).to eq([42])
        end

        it 'creates new draft and updates both keywords and sample_ticket_ids' do
          expect(
            described_class.new(
              params: base_params.merge(meta: { keywords: %w[p q], sample_ticket_ids: [100, 101] }),
              skillset: skillset,
              options: { workspace: workspace }
            ).call
          ).to be true

          draft = SkillCore::Skillset.find_by!(parent_id: skillset.id, is_latest_version: true)
          expect(draft.meta[:keywords]).to eq(%w[p q])
          expect(draft.meta[:sample_ticket_ids]).to eq([100, 101])
        end

        it 'does not update stored meta when meta is not present' do
          expect(
            described_class.new(
              params: base_params.merge(meta: {}),
              skillset: skillset,
              options: { workspace: workspace }
            ).call
          ).to be true

          draft = SkillCore::Skillset.find_by!(parent_id: skillset.id, is_latest_version: true)
          expect(draft.meta[:keywords]).to eq(%w[a b])
          expect(draft.meta[:sample_ticket_ids]).to eq([7])
        end
      end

      context 'when standalone draft' do
        let!(:skillset) do
          FactoryBot.create(
            :skillset,
            :draft,
            account_id: @account.id,
            workspace_id: workspace_id,
            parent_id: nil,
            name: "Draft #{SecureRandom.hex(4)}",
            description: 'Draft body',
            is_latest_version: true,
            meta: { keywords: %w[a b], sample_ticket_ids: [1, 2] }
          )
        end

        let(:base_params) do
          { name: skillset.name, description: skillset.description, version: skillset.lock_version }
        end

        it 'updates only keywords' do
          expect(
            described_class.new(
              params: base_params.merge(meta: { keywords: %w[x y] }),
              skillset: skillset,
              options: { workspace: workspace }
            ).call
          ).to be true

          skillset.reload
          expect(skillset.meta[:keywords]).to eq(%w[x y])
          expect(skillset.meta[:sample_ticket_ids]).to eq([1, 2])
        end

        it 'updates only sample_ticket_ids' do
          expect(
            described_class.new(
              params: base_params.merge(meta: { sample_ticket_ids: [99] }),
              skillset: skillset,
              options: { workspace: workspace }
            ).call
          ).to be true

          skillset.reload
          expect(skillset.meta[:keywords]).to eq(%w[a b])
          expect(skillset.meta[:sample_ticket_ids]).to eq([99])
        end

        it 'updates keywords and sample_ticket_ids' do
          expect(
            described_class.new(
              params: base_params.merge(meta: { keywords: %w[p], sample_ticket_ids: [300] }),
              skillset: skillset,
              options: { workspace: workspace }
            ).call
          ).to be true

          skillset.reload
          expect(skillset.meta[:keywords]).to eq(%w[p])
          expect(skillset.meta[:sample_ticket_ids]).to eq([300])
        end

        it 'clears keywords to empty array' do
          expect(
            described_class.new(
              params: base_params.merge(meta: { keywords: [] }),
              skillset: skillset,
              options: { workspace: workspace }
            ).call
          ).to be true

          skillset.reload
          expect(skillset.meta[:keywords]).to eq([])
          expect(skillset.meta[:sample_ticket_ids]).to eq([1, 2])
        end

        it 'clears sample_ticket_ids to empty array' do
          expect(
            described_class.new(
              params: base_params.merge(meta: { sample_ticket_ids: [] }),
              skillset: skillset,
              options: { workspace: workspace }
            ).call
          ).to be true

          skillset.reload
          expect(skillset.meta[:keywords]).to eq(%w[a b])
          expect(skillset.meta[:sample_ticket_ids]).to eq([])
        end

        it 'does not save meta if not given in params' do
          expect(
            described_class.new(
              params: {
                name: "Renamed #{SecureRandom.hex(4)}",
                description: 'New body',
                version: skillset.lock_version
              },
              skillset: skillset,
              options: { workspace: workspace }
            ).call
          ).to be true

          skillset.reload
          expect(skillset.meta[:keywords]).to eq(%w[a b])
          expect(skillset.meta[:sample_ticket_ids]).to eq([1, 2])
        end
      end
    end

    context 'when skillset is a standalone draft' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft #{SecureRandom.hex(4)}",
          description: 'Draft body',
          is_latest_version: true
        )
      end

      let(:new_name) { "Saved draft #{SecureRandom.hex(4)}" }

      let(:params) do
        {
          name: new_name,
          description: 'Updated description',
          meta: { keywords: [], sample_ticket_ids: [] },
          version: skillset.lock_version
        }
      end

      it 'saves changes on the same record', testID: %w[61807013] do
        service = described_class.new(params: params, skillset: skillset, options: { workspace: workspace })

        expect(service.call).to be true
        expect(service).to be_success

        skillset.reload
        expect(skillset.name).to eq(new_name)
        expect(skillset.description).to eq('Updated description')
      end
    end

    context 'when skillset is archived' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :archived,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Archived #{SecureRandom.hex(4)}",
          description: 'No edits',
          is_latest_version: true
        )
      end

      let(:params) do
        {
          name: "Try rename #{SecureRandom.hex(4)}",
          description: skillset.description,
          version: skillset.lock_version
        }
      end

      it 'does not persist and returns failure from delegator', testID: %w[61807189] do
        service = described_class.new(params: params, skillset: skillset, options: { workspace: workspace })

        expect(service.call).to be false
        expect(service).to be_failure

        skillset.reload
        expect(skillset.name).not_to eq(params[:name])
      end
    end

    context 'when version optimistic locking is used' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft #{SecureRandom.hex(4)}",
          description: 'Body',
          is_latest_version: true
        )
      end

      let(:base_params) do
        {
          name: "Renamed #{SecureRandom.hex(4)}",
          description: skillset.description,
          meta: { keywords: [], sample_ticket_ids: [] },
          version: skillset.lock_version
        }
      end

      it 'succeeds when version matches lock_version as integer' do
        service = described_class.new(params: base_params, skillset: skillset, options: { workspace: workspace })

        expect(service.call).to be true
        expect(service).to be_success
      end

      it 'returns false with version error when version does not match lock_version' do
        allow(I18n).to receive(:t).with('activerecord.errors.models.skillset.item_not_in_sync').and_return('out of sync')

        params = base_params.merge(version: skillset.lock_version + 100)
        service = described_class.new(params: params, skillset: skillset, options: { workspace: workspace })

        expect(service.call).to be false
        expect(service).to be_failure
        expect(service.response).to eq(skillset)
        expect(service.response.errors[:version]).to include('out of sync')
      end
    end

    context 'when version is stale for a published skillset' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Pub #{SecureRandom.hex(4)}",
          description: 'Body',
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          is_latest_version: true
        )
      end

      let(:params) do
        {
          name: "Stale #{SecureRandom.hex(4)}",
          description: skillset.description,
          meta: { keywords: [], sample_ticket_ids: [] },
          version: skillset.lock_version + 100
        }
      end

      it 'returns false and does not create a draft', testID: %w[61807194] do
        allow(I18n).to receive(:t).with('activerecord.errors.models.skillset.item_not_in_sync').and_return('out of sync')

        service = described_class.new(params: params, skillset: skillset, options: { workspace: workspace })

        expect do
          expect(service.call).to be false
        end.not_to change { SkillCore::Skillset.where(parent_id: skillset.id).count }

        expect(service).to be_failure
        expect(service.response).to eq(skillset)
        expect(service.response.errors[:version]).to include('out of sync')
      end
    end

    context 'when save! raises ActiveRecord::StaleObjectError' do
      context 'when skillset is a standalone draft' do
        let!(:skillset) do
          FactoryBot.create(
            :skillset,
            :draft,
            account_id: @account.id,
            workspace_id: workspace_id,
            parent_id: nil,
            name: "Draft #{SecureRandom.hex(4)}",
            description: 'Draft body',
            is_latest_version: true
          )
        end

        let(:params) do
          {
            name: "Retry #{SecureRandom.hex(4)}",
            description: skillset.description,
            meta: { keywords: [], sample_ticket_ids: [] },
            version: skillset.lock_version
          }
        end

        context 'when save succeeds on a later attempt' do
          it 'retries the transaction and returns success' do
            attempts = 0
            allow_any_instance_of(SkillCore::Skillset).to receive(:save!).and_wrap_original do |orig, *args, &block|
              attempts += 1
              raise ActiveRecord::StaleObjectError.new(orig.receiver, 'update') if attempts < 2
              orig.call(*args, &block)
            end

            service = described_class.new(params: params, skillset: skillset, options: { workspace: workspace })
            result = service.call

            expect(result).to be true
            expect(service).to be_success
            expect(attempts).to eq(2)
          end
        end

        context 'when save! keeps raising until MAX_RETRIES is exhausted' do
          it 'returns failure with stale_object error on the record' do
            allow(I18n).to receive(:t).with('activerecord.errors.models.skillset.stale_object').and_return('out of sync')

            attempts = 0
            allow_any_instance_of(SkillCore::Skillset).to receive(:save!).and_wrap_original do |orig, *_args|
              attempts += 1
              raise ActiveRecord::StaleObjectError.new(orig.receiver, 'update')
            end

            service = described_class.new(params: params, skillset: skillset, options: { workspace: workspace })
            result = service.call

            expect(result).to be false
            expect(service).to be_failure
            expect(service.response).to be_a(SkillCore::Skillset)
            expect(service.response.errors[:base]).to include('out of sync')
            expect(attempts).to eq(SkillCore::Skillsets::BaseService::MAX_RETRIES)
          end
        end
      end

      context 'when override is true and save succeeds after one stale error' do
        let!(:skillset) do
          FactoryBot.create(
            :skillset,
            :draft,
            account_id: @account.id,
            workspace_id: workspace_id,
            parent_id: nil,
            name: "Draft #{SecureRandom.hex(4)}",
            description: 'Draft body',
            is_latest_version: true
          )
        end

        let(:params) do
          {
            name: "Override #{SecureRandom.hex(4)}",
            description: skillset.description,
            meta: { keywords: [], sample_ticket_ids: [] },
            version: skillset.lock_version
          }
        end

        let(:options) { { workspace: workspace, override: true } }
        let(:conflict_resolver) { instance_double(SkillCore::Skillsets::ConflictResolver, call: true) }

        before do
          allow(SkillCore::Skillsets::ConflictResolver).to receive(:new).with(skillset: kind_of(SkillCore::Skillset)).and_return(conflict_resolver)
        end

        it 'runs conflict resolution on each attempt', testID: %w[61808661 61808663] do
          attempts = 0
          allow_any_instance_of(SkillCore::Skillset).to receive(:save!).and_wrap_original do |orig, *args, &block|
            attempts += 1
            raise ActiveRecord::StaleObjectError.new(orig.receiver, 'update') if attempts < 2
            orig.call(*args, &block)
          end

          service = described_class.new(params: params, skillset: skillset, options: options)
          expect(service.call).to be true
          expect(conflict_resolver).to have_received(:call).twice
        end
      end
    end

    context 'when name violates update validation' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft #{SecureRandom.hex(4)}",
          description: 'Out of sync skilslet update'
        )
      end

      let(:params) do
        {
          name: 'x' * (ApiConstants::MAX_LENGTH_STRING + 1),
          description: skillset.description,
          version: skillset.lock_version
        }
      end

      it 'returns false before save' do
        service = described_class.new(params: params, skillset: skillset, options: { workspace: workspace })

        expect(service.call).to be false
        expect(service).to be_failure
        expect(service.response).to be_a(SkillCore::Skillsets::SkillsetValidation)
      end
    end

    context 'when description violates update validation' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft #{SecureRandom.hex(4)}",
          description: 'Valid description'
        )
      end

      let(:params) do
        {
          name: skillset.name,
          description: 'x' * (ApiConstants::MAX_LENGTH_TEXT + 1),
          version: skillset.lock_version
        }
      end

      it 'returns false with SkillsetValidation response' do
        service = described_class.new(params: params, skillset: skillset, options: { workspace: workspace })

        expect(service.call).to be false
        expect(service).to be_failure
        expect(service.response).to be_a(SkillCore::Skillsets::SkillsetValidation)
      end
    end

    context 'when archiving an active standalone draft' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: @account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft #{SecureRandom.hex(4)}",
          description: 'Body',
          is_latest_version: true
        )
      end

      it 'sets state to archived' do
        service = described_class.new(
          params: { state: :archived, version: skillset.lock_version },
          skillset: skillset,
          options: { workspace: workspace, override: false, action: :archive }
        )

        expect(service.call).to be true
        skillset.reload
        expect(skillset).to be_archived
      end
    end

    context 'when archiving a published skillset' do
      let!(:published) do
        FactoryBot.create(
          :skillset,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Published #{SecureRandom.hex(4)}",
          description: 'Body',
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          is_latest_version: true
        )
      end

      it 'persists archived state on the draft created from the published row', testID: %w[61807210] do
        service = described_class.new(
          params: { state: :archived, version: published.lock_version },
          skillset: published,
          options: { workspace: workspace, override: false, action: :archive }
        )

        expect(service.call).to be true

        draft = SkillCore::Skillset.find_by(parent_id: published.id, is_latest_version: true)
        expect(draft).to be_present
        expect(draft).to be_draft
        expect(draft).to be_archived

        published.reload
        expect(published.is_latest_version).to be false
      end
    end

    context 'when restoring an archived skillset' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          :archived,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Archived #{SecureRandom.hex(4)}",
          description: 'Body',
          is_latest_version: true
        )
      end

      it 'sets state to active' do
        service = described_class.new(
          params: { state: :active, version: skillset.lock_version },
          skillset: skillset,
          options: { workspace: workspace, override: false, action: :restore }
        )

        expect(service.call).to be true
        skillset.reload
        expect(skillset).to be_active
      end
    end

    context 'when restoring a non-archived skillset' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Active #{SecureRandom.hex(4)}",
          description: 'Body',
          is_latest_version: true
        )
      end

      it 'returns failure from delegator' do
        service = described_class.new(
          params: { state: :active, version: skillset.lock_version },
          skillset: skillset,
          options: { workspace: workspace, override: false, action: :restore }
        )

        expect(service.call).to be false
        expect(service).to be_failure
        expect(service.response).to be_a(SkillCore::Skillsets::SkillsetDelegator)
      end
    end

    context 'when archiving an already archived skillset' do
      let!(:skillset) do
        FactoryBot.create(
          :skillset,
          :draft,
          :archived,
          account_id: @account.id,
          workspace_id: workspace_id,
          name: "Archived #{SecureRandom.hex(4)}",
          description: 'Body',
          is_latest_version: true
        )
      end

      it 'returns failure from delegator' do
        service = described_class.new(
          params: { state: :archived, version: skillset.lock_version },
          skillset: skillset,
          options: { workspace: workspace, override: false, action: :archive }
        )

        expect(service.call).to be false
        expect(service).to be_failure
        expect(service.response).to be_a(SkillCore::Skillsets::SkillsetDelegator)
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
          description: 'Draft body',
          is_latest_version: true
        )
      end

      let(:params) do
        {
          name: "Updated #{SecureRandom.hex(4)}",
          description: 'Updated',
          meta: { keywords: [], sample_ticket_ids: [] },
          version: skillset.lock_version
        }
      end

      before { allow(::Config).to receive(:ws_skillset).and_return(config_record) }

      it 'stamps last_modified_at in the ws_skillset config after a successful update' do
        modified_time = Time.utc(2024, 6, 15, 12, 0, 0)
        allow(Time.zone).to receive(:now).and_return(modified_time)

        service = described_class.new(params: params, skillset: skillset, options: { workspace: workspace })
        service.call

        expect(config_record).to have_received(:update_column).with(
          :config,
          hash_including(last_modified_at: modified_time.utc.iso8601)
        )
      end

      it 'does not update config when the transaction fails' do
        allow(I18n).to receive(:t).with('activerecord.errors.models.skillset.stale_object').and_return('out of sync')
        allow_any_instance_of(SkillCore::Skillset).to receive(:save!).and_wrap_original do |orig, *_args|
          raise ActiveRecord::StaleObjectError.new(orig.receiver, 'update')
        end

        described_class.new(params: params, skillset: skillset, options: { workspace: workspace }).call

        expect(config_record).not_to have_received(:update_column)
      end

      it 'does not update config when params validation fails' do
        invalid_params = { name: 'x' * (ApiConstants::MAX_LENGTH_STRING + 1), description: skillset.description }

        described_class.new(params: invalid_params, skillset: skillset, options: { workspace: workspace }).call

        expect(config_record).not_to have_received(:update_column)
      end
    end
  end
end
