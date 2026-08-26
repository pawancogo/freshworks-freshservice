# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::Freddy::Updater do

  def freddy_updater
    IntegrationServices::Services::Freddy::Updater.new
  end
  context 'when slack app is not installed' do
    it 'calls freddy registration api' do
      expect(VirtualAgent::FreddyProxy).to receive(:call).at_most(:once)
      stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:registration_path]}").to_return(body: {}.to_json, status: 200)
      IntegrationServices::Services::Freddy::Updater.new(action: :install, application_name: :msteams).call
    end
  end

  describe '#kbase_insights_toggle_on?' do
    let(:freddy_updater) { IntegrationServices::Services::Freddy::Updater.new }
    before { allow(Account).to receive(:current).and_return(@account) }
    context 'when account is eligible for kbase insights toggle' do
      before { allow(@account).to receive(:kbase_insights_toggle_eligible?).and_return(true) }
      context 'when FreddyConfigs.kbase_insights? is enabled' do
        before { allow(FreddyConfigs).to receive(:kbase_insights?).and_return(true) }
        it 'returns true' do
          expect(freddy_updater.send(:kbase_insights_toggle_on?)).to eq(true)
        end
      end
      context 'when FreddyConfigs.kbase_insights? is disabled' do
        before { allow(FreddyConfigs).to receive(:kbase_insights?).and_return(false) }
        it 'returns false' do
          expect(freddy_updater.send(:kbase_insights_toggle_on?)).to eq(false)
        end
      end
    end
    context 'when account is NOT eligible for kbase insights toggle' do
      before { allow(@account).to receive(:kbase_insights_toggle_eligible?).and_return(false) }
      context 'when freddy_insights_enabled? is true' do
        before { allow(@account).to receive(:freddy_insights_enabled?).and_return(true) }
        it 'returns true' do
          expect(freddy_updater.send(:kbase_insights_toggle_on?)).to eq(true)
        end
      end
      context 'when freddy_insights_enabled? is false' do
        before { allow(@account).to receive(:freddy_insights_enabled?).and_return(false) }
        it 'returns false' do
          expect(freddy_updater.send(:kbase_insights_toggle_on?)).to eq(false)
        end
      end
      context 'when account is ESM cloud type' do
        before do
          allow(@account).to receive(:esm_cloud_type?).and_return(true)
          allow(FreddyConfigs).to receive(:kbase_insights?).and_return(false)
        end

        it 'returns false with kbase_insights_toggle_eligible? being false' do
          expect(freddy_updater.send(:kbase_insights_toggle_on?)).to eq(false)
        end
      end
    end
  end
  context 'verify freddy registration payload' do
    it 'sends only main portal id in freddy registration payload' do
      freddy_updater = IntegrationServices::Services::Freddy::Updater.new(action: :install, application_name: :msteams)
      payload = freddy_updater.send('payload')
      expect(payload[:bots].count).to eq(1)
      expect(payload[:bots].first[:group_id]).to eq(@account.main_portal_from_cache.id)
    end

    context 'when sas feature is enabled' do
      it 'sends sas features in freddy payload' do
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:features_included?).with(:sas).and_return(true)
        allow(@account).to receive(:features_included?).and_call_original
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(ServiceBot::Constants::FREDDY_EMAIL_SUGGESTER)
      end
    end

    context 'when freddy insight in enabled' do
      it 'enable conversational insights' do
        allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(ServiceBot::Constants::KBASE_INSIGHTS_V2)
        expect(payload[:bots].first[:remove_features]).to_not include(ServiceBot::Constants::KBASE_INSIGHTS_V2)
      end
    end

    context 'when va_summarize_enabled is enabled' do
      it 'sends fs_va_gen_ai feature in freddy payload' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(ServiceBot::Constants::FS_VA_GEN_AI)
      end
    end

    context 'when va_summarize_enabled is disabled' do
      it 'skips fs_va_gen_ai feature in freddy payload' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to_not include(ServiceBot::Constants::FS_VA_GEN_AI)
      end
    end

    context 'when writing_assistant_enabled is enabled' do
      it 'sends content_enhancement feature in freddy payload' do
        allow(FreddyConfigs).to receive(:writing_assistant_enabled?).and_return(true)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(:content_enhancement)
        expect(payload[:bots].first[:remove_features]).to_not include(:content_enhancement)
      end
    end

    context 'when writing_assistant_enabled is disabled' do
      it 'skips content_enhancement feature in freddy payload' do
        allow(FreddyConfigs).to receive(:writing_assistant_enabled?).and_return(false)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to_not include(:content_enhancement)
        expect(payload[:bots].first[:remove_features]).to include(:content_enhancement)
      end
    end

    context 'when similar_incident_suggester is enabled' do
      it 'sends similar_incident_suggester feature in freddy payload' do
        allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(true)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(:fs_agent_assist_similar_incident)
        expect(payload[:bots].first[:remove_features]).to_not include(:fs_agent_assist_similar_incident)
      end
    end

    context 'when freddy insights is not enabled and legacy customer' do
      it 'sends fs_kb_insights feature in freddy payload' do
        allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(false)
        allow(BaseRedis).to receive(:sismember?).and_return(true)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(:fs_kb_insights)
        expect(payload[:bots].first[:remove_features]).to include(ServiceBot::Constants::KBASE_INSIGHTS_V2)
      end
    end

    context 'when freddy insights is enabled and legacy customer' do
      it 'sends fs_kb_insights feature as part of remove_features' do
        allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:legacy_kb_insights?).and_return(true)
        allow(BaseRedis).to receive(:sismember?).and_return(true)
        freddy_updater = IntegrationServices::Services::Freddy::Updater.new
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:remove_features]).to include(:fs_kb_insights)
      end
    end

    context 'when collab_conversation_summary is enabled' do
      it 'should send the ticket conversation summary feature' do
        allow_any_instance_of(Account).to receive(:can_install_conversation_summary?).and_return(true)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(ServiceBot::Constants::COLLABORATION_CONVERSATION_SUMMARY)
      end
    end
    context 'when freddy translations is enabled' do
      it 'payload contains freddy_translations in add_features' do
        allow(FreddyConfigs).to receive(:translations?).and_return(true)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(:freddy_translations)
        expect(payload[:bots].first[:remove_features]).to_not include(:freddy_translations)
      end
    end
    context 'when freddy translations is disabled' do
      it 'payload contains freddy_translations in remove_features' do
        allow(FreddyConfigs).to receive(:translations?).and_return(false)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to_not include(:freddy_translations)
        expect(payload[:bots].first[:remove_features]).to include(:freddy_translations)
      end
    end

    context 'when freddy test case generation is enabled' do
      it 'payload contains test_case_generator in add_features' do
        allow(FreddyConfigs).to receive(:test_case_generator_enabled?).and_return(true)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(:test_case_generator)
        expect(payload[:bots].first[:remove_features]).to_not include(:test_case_generator)
      end
    end
    context 'when freddy test case generation is disabled' do
      it 'payload contains test_case_generator in remove_features' do
        allow(FreddyConfigs).to receive(:test_case_generator_enabled?).and_return(false)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to_not include(:test_case_generator)
        expect(payload[:bots].first[:remove_features]).to include(:test_case_generator)
      end
    end

    context 'when freddy post incident report is enabled' do
      it 'payload contains freddy_post_incident_report in add_features' do
        allow(FreddyConfigs).to receive(:freddy_post_incident_report_enabled?).and_return(true)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(:post_incident_report)
        expect(payload[:bots].first[:remove_features]).to_not include(:post_incident_report)
      end
    end

    context 'when freddy post incident report is disabled' do
      it 'payload contains freddy_post_incident_report in remove_features' do
        allow(FreddyConfigs).to receive(:freddy_post_incident_report_enabled?).and_return(false)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to_not include(:post_incident_report)
        expect(payload[:bots].first[:remove_features]).to include(:post_incident_report)
      end
    end

    context 'when freddy initiating change is enabled' do
      it 'payload contains related_changes in add_features' do
        allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(true)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to include(:related_changes)
        expect(payload[:bots].first[:remove_features]).to_not include(:related_changes)
      end
    end
    context 'when freddy initiating change is disabled' do
      it 'payload contains related_changes in remove_features' do
        allow(FreddyConfigs).to receive(:initiating_change_suggester_enabled?).and_return(false)
        payload = freddy_updater.send('payload')
        expect(payload[:bots].first[:add_features]).to_not include(:related_changes)
        expect(payload[:bots].first[:remove_features]).to include(:related_changes)
      end
    end
    context 'when kbase insights temp flag is enabled'  do
      before do
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:kbase_insights_temp_flag_enabled?).and_return(true)
      end
      context 'when account is copilot account ' do
        before { allow(@account).to receive(:freddy_copilot_addon?).and_return(true) }
        context 'when kbase insights toggle is enabled ' do
          before { allow(FreddyConfigs).to receive(:kbase_insights?).and_return(true) }
          it 'payload contains fs_conversational_insights feature in add features' do
            payload = freddy_updater.send('payload')
            expect(payload[:bots].first[:add_features]).to include(ServiceBot::Constants::KBASE_INSIGHTS_V2)
            expect(payload[:bots].first[:remove_features]).to_not include(ServiceBot::Constants::KBASE_INSIGHTS_V2)
          end
        end
      end
    end
  end
end
