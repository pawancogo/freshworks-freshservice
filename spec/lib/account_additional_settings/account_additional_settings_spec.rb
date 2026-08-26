# frozen_string_literal: true
describe AccountAdditionalSettings do
  describe '#should_hypertrail_consume?' do
    let(:account_additional_settings) { AccountAdditionalSettings.new }
    context 'when action is :update' do
      let(:action) { :update }

      context 'when model_changes is blank' do
        let(:model_changes) { {} }

        it 'returns false' do
          expect(account_additional_settings.send(:should_hypertrail_consume?, action, model_changes)).to eq(false)
        end
      end

      context 'when model_changes contains any of the specified keys' do
        let(:model_changes) { { ticket_display_id: '123', other_key: 'value' } }

        it 'returns false' do
          expect(account_additional_settings.send(:should_hypertrail_consume?, action, model_changes)).to eq(false)
        end
      end

      context 'when model_changes does not contain any of the specified keys' do
        let(:model_changes) { { other_key: 'value' } }

        it 'returns true' do
          expect(account_additional_settings.send(:should_hypertrail_consume?, action, model_changes)).to eq(true)
        end
      end
    end

    context 'when action is not :update' do
      let(:action) { :create }
      let(:model_changes) { { other_key: 'value' } }

      it 'returns true' do
        expect(account_additional_settings.send(:should_hypertrail_consume?, action, model_changes)).to eq(true)
      end
    end
  end

  describe 'additional_settings model changes for central' do
    let(:account_additional_settings) { AccountAdditionalSettings.new }

    context 'when additional_changes are not present' do
      it 'returns empty' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({})
        expect(account_additional_settings.send(:additional_settings_changes_for, 'my_key')).to eq(nil)
      end
    end

    context 'when additional_changes are present' do
      it 'returns empty' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{ other_key: 6 }, { other_key: 9}] })
        expect(account_additional_settings.send(:additional_settings_changes_for, 'my_key')).to eq(nil)
      end

      it 'returns empty when changes is same for key' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{ my_key: 6 }, { my_key: 6}] })
        expect(account_additional_settings.send(:additional_settings_changes_for, :my_key)).to eq(nil)
      end

      it 'returns changes' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{ my_key: 6 }, { my_key: 9}] })
        expect(account_additional_settings.send(:additional_settings_changes_for, :my_key)).to eq({ my_key: [6, 9]})
      end

      it 'returns changes when key is not present (current)' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{ my_key: 6 }, {}] })
        expect(account_additional_settings.send(:additional_settings_changes_for, :my_key)).to eq({ my_key: [6, nil]})
      end

      it 'returns changes when key is not present (previous)' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{}, { my_key: 9}] })
        expect(account_additional_settings.send(:additional_settings_changes_for, :my_key)).to eq({ my_key: [nil, 9]})
      end
    end

    context 'max_workspaces_limit_changes' do
      it 'returns empty' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{ max_workspaces_limit: 25 }, { max_workspaces_limit: 25 }] })
        expect(account_additional_settings.send(:max_workspaces_limit_changes)).to eq(nil)
      end

      it 'returns empty when value is other than hash (previous)' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [8, { max_workspaces_limit: 50 }] })
        expect(account_additional_settings.send(:max_workspaces_limit_changes)).to eq(nil)
      end

      it 'returns empty when value is other than hash (current)' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{ max_workspaces_limit: 50 }, 'hi'] })
        expect(account_additional_settings.send(:max_workspaces_limit_changes)).to eq(nil)
      end

      it 'returns changes with default value when key is not present (previous)' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{}, { max_workspaces_limit: 50 }] })
        expect(account_additional_settings.send(:max_workspaces_limit_changes)).to eq({ max_workspaces_limit: [Workspace::WORKSPACE_LIMIT, 50]})
      end

      it 'returns changes with default value when key is not present (current)' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{ max_workspaces_limit: 50 }, {}] })
        expect(account_additional_settings.send(:max_workspaces_limit_changes)).to eq({ max_workspaces_limit: [50, Workspace::WORKSPACE_LIMIT]})
      end

      it 'returns empty with default value when key is not present and changed to default value' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{ max_workspaces_limit: 25 }, {}] })
        expect(account_additional_settings.send(:max_workspaces_limit_changes)).to eq(nil)
      end

      it 'returns changes' do
        allow(account_additional_settings).to receive(:previous_changes).and_return({ additional_settings: [{ max_workspaces_limit: 50 }, { max_workspaces_limit: 100 }] })
        expect(account_additional_settings.send(:max_workspaces_limit_changes)).to eq({ max_workspaces_limit: [50, 100]})
      end

      it 'should add onborading questions flag' do
        BaseRedis.set_key(Redis::RedisKeys::ENABLE_NEW_ONBOARDING_QUESTIONNAIRE, true)
        additional_settings = account.account_additional_settings.send(:enable_onboarding_questionnaire)
        expect(additional_settings['grow_onboarding_questions']).to eq(true)
      end
    end

    context 'account update max_workspaces_limit_changes' do
      it 'central payload hasL' do
        account = Account.first.make_current
        account.account_additional_settings.additional_settings[:max_workspaces_limit] = 60
        expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, hash_including(
          params: hash_including(central_changes: hash_including({ model_changes: { max_workspaces_limit: [25, 60] } }))
        ))
        account.account_additional_settings.save
      end
    end

    context 'Should call destroy translations method' do
      it 'When secondary language removed' do
        account = Account.first.make_current
        account.account_additional_settings[:supported_languages] = ['fr']
        account.save!
        account.clear_account_additional_settings_from_cache
        account.account_additional_settings[:supported_languages] = []
        expect(MultiLingual::LanguageMapping).to receive(:destroy_translations).at_least(:once)
        account.save!
      end
    end
  end

  # Test for the `restore_workspace_mode_if_missing` method
  describe '#restore_workspace_mode_if_missing' do
    let(:account_additional_settings) { AccountAdditionalSettings.new(additional_settings: additional_settings, account: Account.current) }

    context 'when :single_workspace_mode key exists in additional_settings' do
      let(:additional_settings) { { single_workspace_mode: true } }
      let(:non_global_ws_exists) { true }

      before do
        allow(Workspace).to receive(:non_global_ws_exists?).and_return(non_global_ws_exists)
      end

      it 'does not restore the key' do
        expect(::WorkspaceStrategies::Helpers::AccountSignup).not_to receive(:fetch).with('more_than_one_workspace')
        account_additional_settings.send(:restore_workspace_mode_if_missing)
      end
    end

    context 'when msp account', account_mode: :msp do
      let(:additional_settings) { {} }
      let(:non_global_ws_exists) { true }

      before do
        allow(Workspace).to receive(:non_global_ws_exists?).and_return(non_global_ws_exists)
      end

      it 'does not restore the key' do
        account_additional_settings.send(:restore_workspace_mode_if_missing)
        expect(account_additional_settings.additional_settings).not_to include(:single_workspace_mode)
      end
    end

    context 'when Account.current.mode is nil' do
      let(:additional_settings) { {} }

      before do
        allow(Account).to receive(:current).and_return(::Account.current)
        allow(::Account.current).to receive(:mode).and_return(nil)
      end

      it 'does not restore the :single_workspace_mode key' do
        expect(account_additional_settings.additional_settings).not_to include(:single_workspace_mode)
        account_additional_settings.send(:restore_workspace_mode_if_missing)
        expect(account_additional_settings.additional_settings).not_to include(:single_workspace_mode)
      end
    end

    context 'when Account is being created' do
      let(:additional_settings) { {} }

      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'does not restore the :single_workspace_mode key' do
        expect(account_additional_settings.additional_settings).not_to include(:single_workspace_mode)
        account_additional_settings.send(:restore_workspace_mode_if_missing)
        expect(account_additional_settings.additional_settings).not_to include(:single_workspace_mode)
      end
    end

    context 'when non_global workspace does not exists' do
      let(:additional_settings) { {} }
      let(:non_global_ws_exists) { false }

      before do
        allow(Workspace).to receive(:non_global_ws_exists?).and_return(non_global_ws_exists)
      end

      it 'does not restore the key' do
        expect(::WorkspaceStrategies::Helpers::AccountSignup).not_to receive(:fetch).with('more_than_one_workspace')
        account_additional_settings.send(:restore_workspace_mode_if_missing)
      end
    end

    context 'when :single_workspace_mode key is missing, restore_ws_mode_account_settings is true, and non_global_ws_exists is true' do
      let(:additional_settings) { {} }

      it 'restores the :single_workspace_mode key' do
        allow(WorkspaceStrategies::Helpers::AccountSignup).to receive(:fetch).with('restore_ws_mode_account_settings').and_return(true)
        allow(WorkspaceStrategies::Helpers::AccountSignup).to receive(:fetch).with('more_than_one_workspace').and_return(false)
        expect(account_additional_settings.additional_settings).not_to include(:single_workspace_mode)
        account_additional_settings.send(:restore_workspace_mode_if_missing)
        expect(account_additional_settings.additional_settings).to include(single_workspace_mode: true)
      end
    end

    context '#restore_ws_mode_account_settings' do
      it 'returns true for itsm accounts' do
        allow(Account).to receive(:current).and_return(double('Account', mode: 'itsm'))
        expect(::WorkspaceStrategies::Helpers::AccountSignup.fetch(:restore_ws_mode_account_settings)).to eq(true)
      end

      it 'returns false for msp accounts' do
        allow(Account).to receive(:current).and_return(double('Account', mode: 'msp'))
        expect(::WorkspaceStrategies::Helpers::AccountSignup.fetch(:restore_ws_mode_account_settings)).to eq(false)
      end
    end
  end
end
