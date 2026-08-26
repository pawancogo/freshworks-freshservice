# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe SkillCore::Skillsets::CreateService, type: :service do
  setup :activate_authlogic

  let(:account) { @account }
  let(:workspace) { Workspace.current }
  let(:workspace_id) { workspace.display_id }

  let(:params) do
    {
      name: "Created Skillset #{SecureRandom.hex(4)}",
      description: 'Test description',
      meta: { keywords: [], sample_ticket_ids: [] }
    }
  end
  let(:options) { { workspace: workspace } }

  before do
    login_admin
    allow(::Config).to receive(:ws_skillset_config).and_return({ published_exists: true })
    skillset_config_row = instance_double(
      Config,
      config: { published_exists: true },
      update_column: true
    )
    allow(::Config).to receive(:ws_skillset).and_return(skillset_config_row)
    allow(SkillCore::Skillsets::ConflictValidator).to receive(:new).and_return(
      instance_double(SkillCore::Skillsets::ConflictValidator, valid?: true, conflicts: {})
    )
  end

  describe '#call' do
    it 'uses SkillCore::Skillsets::BaseService::MAX_RETRIES for optimistic locking' do
      expect(SkillCore::Skillsets::BaseService::MAX_RETRIES).to eq(3)
    end

    context 'when params are valid and save succeeds' do
      it 'creates a skillset and returns success', testID: %w[61806760] do
        service = described_class.new(params: params, options: options)

        expect { service.call }.to change {
          SkillCore::Skillset.where(account_id: account.id, workspace_id: workspace_id).count
        }.by(1)

        expect(service).to be_success
        created = service.response
        expect(created).to be_a(SkillCore::Skillset)
        expect(created).to be_persisted
        expect(created.name).to eq(params[:name])
      end

      it 'sanitizes name and description via strip then RailsFullSanitizer (strips tags)', testID: %w[61806760 61806761] do
        suffix = SecureRandom.hex(4)
        raw_name = "  <b>Skillset #{suffix}</b>  "
        raw_description = '<p>Line one</p><script>alert(1)</script>More text'
        expected_name = RailsFullSanitizer.sanitize(raw_name.strip)
        expected_description = RailsFullSanitizer.sanitize(raw_description.strip)

        params_with_markup = {
          name: raw_name,
          description: raw_description,
          meta: { keywords: [], sample_ticket_ids: [] }
        }

        service = described_class.new(params: params_with_markup, options: options)
        service.call

        expect(service).to be_success
        expect(service.response.name).to eq(expected_name)
        expect(service.response.description).to eq(expected_description)
      end

      context 'when meta includes keywords' do
        let(:params) do
          {
            name: "Keyword Skillset #{SecureRandom.hex(4)}",
            description: 'Test description',
            meta: { keywords: ['  Support  '], sample_ticket_ids: [] }
          }
        end

        it 'persists stripped, lowercased keywords after sanitize_params', testID: %w[61806762 61806766] do
          service = described_class.new(params: params, options: options)
          service.call

          expect(service).to be_success
          expect(service.response.meta[:keywords]).to eq(['support'])
        end
      end

      context 'when meta includes valid sample_ticket_ids' do
        let(:ticket_ids) { [10_001, 10_002] }
        let(:params) do
          {
            name: "Tickets Skillset #{SecureRandom.hex(4)}",
            description: 'Test description',
            meta: { keywords: [], sample_ticket_ids: ticket_ids }
          }
        end

        before do
          tickets_scope = instance_double('TicketsScope')
          allow(tickets_scope).to receive(:pluck).with(:display_id).and_return(ticket_ids)
          allow(SkillCore::EntityFetchService).to receive(:fetch_tickets).and_return(tickets_scope)

          permissible_scope = instance_double('PermissibleTicketsScope')
          allow(permissible_scope).to receive(:pluck).with(:display_id).and_return(ticket_ids)
          allow(SkillCore::EntityFetchService).to receive(:fetch_permissible_tickets).and_return(permissible_scope)
        end

        it 'creates a skillset and persists sample_ticket_ids', testID: %w[61806771 61807010] do
          service = described_class.new(params: params, options: options)
          service.call

          expect(service).to be_success
          expect(service.response.meta[:sample_ticket_ids]).to match_array(ticket_ids)
        end
      end

      context 'when name, description, or keywords contain emojis' do
        let(:emoji_string) { '😀💟 ⭐ ☺︎☻ ✔️✖ℹ️' }

        it 'strips all emoji patterns from name' do
          service = described_class.new(
            params: params.merge(name: "My Skillset #{emoji_string}"),
            options: options
          )
          service.call

          expect(service).to be_success
          expect(service.response.name).to include('My Skillset')
          expect(service.response.name).not_to match(/\p{Extended_Pictographic}/u)
        end

        it 'strips all emoji patterns from description' do
          service = described_class.new(
            params: params.merge(description: "Handles #{emoji_string} requests"),
            options: options
          )
          service.call

          expect(service).to be_success
          expect(service.response.description).to include('Handles')
          expect(service.response.description).to include('requests')
          expect(service.response.description).not_to match(/\p{Extended_Pictographic}/u)
        end

        it 'strips emojis but preserves non-Latin scripts in description' do
          mixed = 'Hello 😀 你好 ✔️ नमस्ते 🌍 مرحبا 👨‍👩‍👧‍👦'
          service = described_class.new(
            params: params.merge(description: mixed),
            options: options
          )
          service.call

          expect(service).to be_success
          description = service.response.description
          expect(description).to include('Hello', '你好', 'नमस्ते', 'مرحبا')
          expect(description).not_to match(/\p{Extended_Pictographic}/u)
        end

        it 'strips emojis from a keyword while preserving its ascii text', testID: %w[61806766] do
          service = described_class.new(
            params: params.merge(meta: { keywords: ["support #{emoji_string}"], sample_ticket_ids: [] }),
            options: options
          )
          service.call

          expect(service).to be_success
          expect(service.response.meta[:keywords]).to eq(['support'])
        end

        it 'drops a keyword that is composed entirely of emojis', testID: %w[61806763] do
          service = described_class.new(
            params: params.merge(meta: { keywords: [emoji_string, 'billing'], sample_ticket_ids: [] }),
            options: options
          )
          service.call

          expect(service).to be_success
          expect(service.response.meta[:keywords]).to eq(['billing'])
        end
      end
    end

    context 'when override is true' do
      let(:options) { { workspace: workspace, override: true } }
      let(:conflict_resolver) { instance_double(SkillCore::Skillsets::ConflictResolver, call: true) }

      before do
        allow(SkillCore::Skillsets::ConflictResolver).to receive(:new).with(skillset: kind_of(SkillCore::Skillset)).and_return(conflict_resolver)
      end

      it 'resolves peer conflicts before save', testID: %w[61808661 61808679] do
        service = described_class.new(params: params, options: options)

        expect(service.call).to be true
        expect(conflict_resolver).to have_received(:call)
      end
    end

    context '#update_last_modified_at_in_config' do
      let(:existing_config) { { published_exists: true } }
      let(:config_record) do
        instance_double(Config, config: existing_config, update_column: true)
      end

      before do
        allow(::Config).to receive(:ws_skillset).and_return(config_record)
      end

      it 'updates last_modified_at in the ws_skillset config after a successful create' do
        modified_time = Time.utc(2024, 6, 15, 12, 0, 0)
        allow(Time.zone).to receive(:now).and_return(modified_time)

        service = described_class.new(params: params, options: options)
        service.call

        expect(config_record).to have_received(:update_column).with(
          :config,
          hash_including(last_modified_at: modified_time.utc.iso8601)
        )
      end

      it 'does not update config when params validation fails' do
        allow(SkillCore::Skillsets::SkillsetValidation).to receive(:new).and_return(
          instance_double(SkillCore::Skillsets::SkillsetValidation, valid?: false, errors: [])
        )

        described_class.new(params: { name: nil }, options: options).call

        expect(config_record).not_to have_received(:update_column)
      end
    end

    context 'when params validation fails' do
      it 'returns failure with validator response' do
        invalid_params = { name: nil, description: nil }
        validator = instance_double(SkillCore::Skillsets::SkillsetValidation, valid?: false, errors: [])
        allow(SkillCore::Skillsets::SkillsetValidation).to receive(:new).and_return(validator)
        allow(validator).to receive(:valid?).with(:create).and_return(false)

        service = described_class.new(params: invalid_params, options: options)
        result = service.call

        expect(result).to be false
        expect(service).to be_failure
        expect(service.response).to eq(validator)
      end

      it 'returns failure when meta keywords are only whitespace', testID: %w[61806792] do
        ws_params = {
          name: "Whitespace Kw Skillset #{SecureRandom.hex(4)}",
          description: 'Test description',
          meta: { keywords: ['   ', "\t", '  '], sample_ticket_ids: [] }
        }
        service = described_class.new(params: ws_params, options: options)
        result = service.call

        expect(result).to be false
        expect(service).to be_failure
        expect(service.response).to be_a(SkillCore::Skillsets::SkillsetValidation)
        expect(service.response.errors).to be_of_kind(:keywords, :blank)
      end
    end

    context 'when delegator validation fails' do
      it 'returns failure with delegator response' do
        delegator = instance_double(SkillCore::Skillsets::SkillsetDelegator, valid?: false)
        allow(SkillCore::Skillsets::SkillsetDelegator).to receive(:new).and_return(delegator)
        allow(SkillCore::Skillsets::SkillsetValidation).to receive(:new).and_return(
          instance_double(SkillCore::Skillsets::SkillsetValidation, valid?: true)
        )

        service = described_class.new(params: params, options: options)
        result = service.call

        expect(result).to be false
        expect(service).to be_failure
        expect(service.response).to eq(delegator)
      end
    end

    context 'when save! raises ActiveRecord::StaleObjectError' do
      context 'when save succeeds on a later attempt' do
        it 'retries the transaction and returns success' do
          attempts = 0
          allow_any_instance_of(SkillCore::Skillset).to receive(:save!).and_wrap_original do |orig, *args, &block|
            attempts += 1
            raise ActiveRecord::StaleObjectError.new(orig.receiver, :create) if attempts < 2
            orig.call(*args, &block)
          end

          service = described_class.new(params: params, options: options)
          result = service.call

          expect(result).to be true
          expect(service).to be_success
          expect(service.response).to be_a(SkillCore::Skillset)
          expect(attempts).to eq(2)
        end
      end

      context 'when save! keeps raising until MAX_RETRIES is exhausted' do
        it 'returns failure with stale_object error on the record' do
          allow(I18n).to receive(:t).with('activerecord.errors.models.skillset.stale_object').and_return('out of sync')

          stale_skillset = workspace.skillsets.new(params)
          allow(workspace.skillsets).to receive(:new).and_return(stale_skillset)

          attempts = 0
          allow(stale_skillset).to receive(:save!) do
            attempts += 1
            raise ActiveRecord::StaleObjectError.new(stale_skillset, :update)
          end

          service = described_class.new(params: params, options: options)
          result = service.call

          expect(result).to be false
          expect(service).to be_failure
          expect(service.response).to be_a(SkillCore::Skillset)
          expect(service.response.errors[:base]).to include('out of sync')
          expect(attempts).to eq(SkillCore::Skillsets::BaseService::MAX_RETRIES)
        end
      end

      context 'when override is true and save succeeds after one stale error' do
        let(:options) { { workspace: workspace, override: true } }
        let(:conflict_resolver) { instance_double(SkillCore::Skillsets::ConflictResolver, call: true) }

        before do
          allow(SkillCore::Skillsets::ConflictResolver).to receive(:new).with(skillset: kind_of(SkillCore::Skillset)).and_return(conflict_resolver)
        end

        it 'runs conflict resolution on each attempt' do
          attempts = 0
          allow_any_instance_of(SkillCore::Skillset).to receive(:save!).and_wrap_original do |orig, *args, &block|
            attempts += 1
            raise ActiveRecord::StaleObjectError.new(orig.receiver, :create) if attempts < 2
            orig.call(*args, &block)
          end

          service = described_class.new(params: params, options: options)
          expect(service.call).to be true
          expect(conflict_resolver).to have_received(:call).twice
        end
      end
    end

    context 'when save! raises ActiveRecord::RecordInvalid' do
      before do
        allow_any_instance_of(SkillCore::Skillset).to receive(:save!) do |record|
          record.errors.add(:name, 'has already been taken')
          raise ActiveRecord::RecordInvalid.new(record)
        end
      end

      it 'propagates the error (transaction rolls back)' do
        service = described_class.new(params: params, options: options)

        expect { service.call }.to raise_error(ActiveRecord::RecordInvalid)
      end
    end

    context 'with injectable conflict resolver and override' do
      let(:options) { { workspace: workspace, override: true } }
      let(:custom_resolver) { instance_double('CustomResolver', call: true) }
      let(:custom_cls) { double('CustomConflictResolver') }

      before do
        allow(custom_cls).to receive(:new).with(skillset: kind_of(SkillCore::Skillset)).and_return(custom_resolver)
      end

      it 'uses custom conflicts_resolver_cls when provided' do
        service = described_class.new(
          params: params,
          options: options,
          conflicts_resolver_cls: custom_cls
        )
        service.call

        expect(custom_cls).to have_received(:new).with(skillset: kind_of(SkillCore::Skillset))
        expect(custom_resolver).to have_received(:call)
      end
    end
  end
end
