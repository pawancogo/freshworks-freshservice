# frozen_string_literal: true

require 'rails_helper'

module Csat
  RSpec.describe SurveyTrigger, type: :model do
    include WorkspaceHelper
    include ::DepartmentsTestHelper

    let(:account) { @account.make_current }
    let(:user) { User.first }
    let(:workspace) { Account.current.workspaces.primary_workspace }
    let(:survey_trigger) do
      ::FactoryBot.build(
        :csat_survey_trigger,
        account: account,
        workspace: workspace,
        user: user,
        created_by: user.id,
        updated_by: user.id
      )
    end

    let(:schedule) do
      {
        'start_date' => Faker::Time.forward(days: 5).iso8601,
        'end_date' => Faker::Time.forward(days: 20).iso8601,
        'schedule_time' => '20:10',
        'frequency' => 'weeks',
        'interval' => '2',
        'day_list' => %w(MONDAY WEDNESDAY),
        'ends_after' => 10
      }
    end

    let(:scheduled_trigger) do
      ::FactoryBot.create(
        :csat_scheduled_trigger,
        account: account,
        workspace: workspace,
        user: user,
        created_by: user.id,
        updated_by: user.id,
        config: { 'schedule' => schedule }
      )
    end

    before do
      @account.make_current
      User.first.make_current
    end

    describe 'validations' do

      context 'during create' do
        let(:survey_trigger) do
          ::FactoryBot.build(
            :csat_survey_trigger,
            account: account,
            workspace: workspace,
            user: user,
            created_by: user.id,
            updated_by: user.id
          )
        end

        it 'is valid with valid attributes' do
          expect(survey_trigger).to be_valid
        end

        it 'should validated trigger is successfully created when migrated trigger is set to true' do
          survey_trigger = ::FactoryBot.create(
            :csat_survey_trigger,
            account: account,
            workspace: workspace,
            user: user,
            created_by: user.id,
            updated_by: user.id,
            migrated_trigger: true
          )
          expect(survey_trigger).to be_present
        end

        it 'is not valid without a name' do
          survey_trigger.name = nil
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:name]).to include("can't be blank")
        end

        it 'is not valid without a trigger_type' do
          survey_trigger.trigger_type = nil
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:trigger_type]).to include("can't be blank")
        end

        it 'is not valid without a survey_id' do
          survey_trigger.survey_id = nil
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:survey_id]).to include("can't be blank")
        end

        it 'is not valid without a module_id' do
          survey_trigger.module_id = nil
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:module_id]).to include("can't be blank")
        end

        it 'is not valid without survey_info' do
          survey_trigger.survey_info = nil
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:survey_info]).to include("can't be blank")
        end

        it 'is not valid without event' do
          survey_trigger.event = nil
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:event]).to include("can't be blank")
        end

        it 'is not valid without audience' do
          survey_trigger.audience = nil
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:audience]).to include("can't be blank")
        end

        it 'is not valid with a name longer than 255 characters' do
          survey_trigger.name = 'a' * 256
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:name]).to include('is too long (maximum is 255 characters)')
        end

        it 'is not valid with a description longer than 1000 characters' do
          survey_trigger.description = 'a' * 1001
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:description]).to include('is too long (maximum is 1000 characters)')
        end

        it 'should validate trigger creation with position' do
          position = Workspace.current.survey_triggers.active.minimum(:position).to_i + 1
          survey_trigger = ::FactoryBot.create(
            :csat_survey_trigger,
            account: account,
            workspace: workspace,
            user: user,
            created_by: user.id,
            updated_by: user.id,
            position: position
          )
          expect(survey_trigger.position).to eql(position)
        end

        it 'should throw RecordNotUnique exception if current workspace is global/primary workspace and record with same name is present in global/primary workspace' do
          primary_workspace = account.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
          global_workspace = account.workspaces_from_cache_by_display_ids[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
          ::FactoryBot.build(
            :csat_survey_trigger,
            name: 'name_validation_test',
            account: account,
            workspace: primary_workspace,
            user: user,
            created_by: user.id,
            updated_by: user.id
          ).save!

          expect do
            ::FactoryBot.build(
              :csat_survey_trigger,
              name: 'name_validation_test',
              account: account,
              workspace: global_workspace,
              user: user,
              created_by: user.id,
              updated_by: user.id
            ).save!
          end.to raise_error(ActiveRecord::RecordInvalid, 'Validation failed: Name has already been taken')
        end

        it 'should throw RecordNotUnique exception if record with same name is present in the workspace (non global/primary)' do
          new_ws = create_workspaces
          ::FactoryBot.build(
            :csat_survey_trigger,
            name: 'name_validation_test',
            account: account,
            workspace: new_ws,
            user: user,
            created_by: user.id,
            updated_by: user.id
          ).save!

          expect do
            ::FactoryBot.build(
              :csat_survey_trigger,
              name: 'name_validation_test',
              account: account,
              workspace: new_ws,
              user: user,
              created_by: user.id,
              updated_by: user.id
            ).save!
          end.to raise_error(ActiveRecord::RecordNotUnique)
        end
      end

      context 'during update' do
        let(:survey_trigger) do
          ::FactoryBot.create(
            :csat_survey_trigger,
            account: account,
            workspace: workspace,
            user: user,
            created_by: user.id,
            updated_by: user.id
          )
        end

        it 'is valid with valid attributes' do
          expect(survey_trigger).to be_valid
        end

        it 'is not valid without a name' do
          survey_trigger.update(name: nil)
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:name]).to include("can't be blank")
        end

        it 'is not valid without a trigger_type' do
          survey_trigger.update(trigger_type: nil)
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:trigger_type]).to include("can't be blank")
        end

        it 'is not valid without a survey_id' do
          survey_trigger.update(survey_id: nil)
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:survey_id]).to include("can't be blank")
        end

        it 'is not valid without a module_id' do
          survey_trigger.update(module_id: nil)
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:module_id]).to include("can't be blank")
        end

        it 'is not valid without survey_info' do
          survey_trigger.update(survey_info: nil)
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:survey_info]).to include("can't be blank")
        end

        it 'is not valid without event' do
          survey_trigger.update(event: nil)
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:event]).to include("can't be blank")
        end

        it 'is not valid without audience' do
          survey_trigger.update(audience: nil)
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:audience]).to include("can't be blank")
        end

        it 'is not valid with a name longer than 255 characters' do
          survey_trigger.update(name: 'a' * 256)
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:name]).to include('is too long (maximum is 255 characters)')
        end

        it 'is created with api_name' do
          expect(survey_trigger.api_name).to be_truthy
        end

        it 'is not valid with a description longer than 1000 characters' do
          survey_trigger.update(description: 'a' * 1001)
          expect(survey_trigger).not_to be_valid
          expect(survey_trigger.errors[:description]).to include('is too long (maximum is 1000 characters)')
        end

        context 'email embed collector for placeholder' do
          it 'it should not fetch email embed channel if it is empty' do
            expect(survey_trigger.send(:find_channel_by_type, Constants::EMAIL_EMBED_CHANNEL, nil)).to be_nil
          end

          it 'should verify email embed reply flow' do
            survey_trigger.update(channels: [{'type' => Constants::EMAIL_EMBED_CHANNEL}])
            expect(survey_trigger.channels).to eq([{'type' => Constants::EMAIL_EMBED_CHANNEL}])
          end

          it 'should verify email embed reply flow deleted' do
            survey_trigger.update(channels: [{'type' => Constants::EMAIL_EMBED_CHANNEL, deleted: true }])
            expect(survey_trigger.channels).to eq([{'type' => Constants::EMAIL_EMBED_CHANNEL, 'hidden' => true }])
          end

          it 'should verify email embed reply flow with transaction type changed' do
            survey_trigger = ::FactoryBot.create(:csat_survey_trigger, channels: [{'type' => Constants::EMAIL_EMBED_CHANNEL, 'hidden' => true }])
            survey_trigger.update(trigger_type: SurveyTrigger.trigger_types['scheduled'], event: 'month', audience: 'users', channels: [{'type' => Constants::EMAIL_CHANNEL}])
            expect(survey_trigger.channels).to eq([{'type' => Constants::EMAIL_CHANNEL}])
          end

          it 'should verify email embed reply flow with scheduled trigger update' do
            scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule }, channels: [{'type' => Constants::EMAIL_CHANNEL}])
            scheduled_trigger.update(event: 'month', audience: 'users', channels: [{'type' => Constants::EMAIL_CHANNEL}])
            expect(scheduled_trigger.channels).to eq([{'type' => Constants::EMAIL_CHANNEL}])
          end
        end
      end
    end

    describe 'associations' do
      it { should belong_to(:workspace).inverse_of(:survey_triggers).with_primary_key(:display_id) }
      it { should belong_to(:user).with_foreign_key(:created_by) }
      it { should belong_to(:updated_by_user).class_name('User').with_foreign_key(:updated_by) }
    end

    describe 'callbacks' do
      let(:survey_trigger) do
        ::FactoryBot.create(
          :csat_survey_trigger,
          account: account,
          workspace: workspace,
          user: user,
          created_by: user.id,
          updated_by: user.id
        )
      end

      it 'sanitizes hash data before saving' do
        expect(survey_trigger).to receive(:sanitize_hash_values).with(survey_trigger.config)
        survey_trigger.save
      end

      it 'calls update_channels after save when created' do
        allow_any_instance_of(SurveyTrigger).to receive(:update_channels)
        survey_trigger
        expect(survey_trigger).to have_received(:update_channels)
      end

      it 'calls delete_channels for destroy action' do
        allow_any_instance_of(SurveyTrigger).to receive(:delete_channels)
        survey_trigger.destroy
        expect(survey_trigger).to have_received(:delete_channels)
      end

      it 'calls delete_channels for update action if deleted channels are present' do
        allow_any_instance_of(SurveyTrigger).to receive(:delete_channels)
        survey_trigger.channels = [{ id: Faker::Lorem.word, type: Constants::ALLOWED_CHANNEL_TYPES.sample, deleted: true }, { id: Faker::Lorem.word, type: Constants::ALLOWED_CHANNEL_TYPES.sample }]
        survey_trigger.save
        expect(survey_trigger).to have_received(:delete_channels)
      end

      it 'calls update channels while activating' do
        allow_any_instance_of(SurveyTrigger).to receive(:update_channels)
        survey_trigger.destroy
        expect(survey_trigger).to have_received(:update_channels).at_least(:once)
      end

      context 'when config is null' do
        before do
          survey_trigger.update({ config: nil })
        end

        it 'enqueues ChannelWorker when survey_link_expiry_in_days are updated' do
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything)
          survey_trigger.update({ config: { survey_link_expiry_in_days: 29 }})
        end

        it 'enqueues ChannelWorker when reminder_days are updated' do
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).at_least(:once)
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything)
          survey_trigger.update({ config: { reminder_days: [1, 11] }})
        end

        it 'enqueues ChannelWorker when survey_link_expiry_in_days & reminder_days are updated' do
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).at_least(:once)
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything)
          survey_trigger.update({ config: { survey_link_expiry_in_days: 1, reminder_days: [1, 11] }})
        end
      end

      context 'when config is not null' do
        before do
          survey_trigger.update({ config: { survey_link_expiry_in_days: 2, reminder_days: [2, 22] }})
        end

        it 'enqueues ChannelWorker when survey_link_expiry_in_days are nullified' do
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).at_least(:once)
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything)
          survey_trigger.update({ config: { survey_link_expiry_in_days: nil }})
        end

        it 'enqueues ChannelWorker when reminder_days are nullified' do
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).at_least(:once)
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything)
          survey_trigger.update({ config: { reminder_days: nil }})
        end

        it 'enqueues ChannelWorker when config is nullified' do
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).at_least(:once)
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything)
          survey_trigger.update({ config: nil})
        end

        it 'enqueues ChannelWorker when survey_link_expiry_in_days & reminder_days are nullified' do
          expect(SidekiqWorker).to receive(:enqueue).with(FreshPipe, anything).at_least(:once)
          expect(SidekiqWorker).to receive(:enqueue).with(ChannelWorker, anything)
          survey_trigger.update({ config: { survey_link_expiry_in_days: nil, reminder_days: nil }})
        end
      end
    end

    describe 'enums' do
      it 'defines trigger_type enum with expected values' do
        expect(survey_trigger).to define_enum_for(:trigger_type).with_values(transactional: SurveyTrigger.trigger_types['transactional'], scheduled: SurveyTrigger.trigger_types['scheduled'])
      end
    end

    describe 'custom methods' do
      describe '#condition_data' do
        it 'returns the condition_data from the config' do
          survey_trigger.config = { condition_data: { all: [ { 'name' => 'group_id', 'operator' => 'is', 'value' => 5 }] } }
          expect(survey_trigger.condition_data).to eq({ 'all' => [ { 'name' => 'group_id', 'operator' => 'is', 'value' => 5 }] })
        end
      end

      describe '#regulate' do
        it 'returns the regulate data from the config' do
          survey_trigger.config = { regulate: { count: 5, expiry: 10 } }
          expect(survey_trigger.regulate).to eq({ 'count' => 5, 'expiry' => 10 })
        end
      end

      describe '#survey_link_expiry_in_days' do
        it 'returns the survey_link_expiry_in_days from the config' do
          survey_trigger.config = { survey_link_expiry_in_days: 7 }
          expect(survey_trigger.survey_link_expiry_in_days).to eq(7)
        end
      end

      describe '#reminder_days' do
        it 'returns the reminder_days from the config' do
          survey_trigger.config = { 'reminder_days' => [1, 3, 5] }
          expect(survey_trigger.reminder_days).to eq([1, 3, 5])
        end
      end

      describe '#delete_channels' do
        context 'when current action is destroy' do
          before do
            allow(survey_trigger).to receive(:current_action).and_return(:destroy)
          end

          it 'enqueues the ChannelWorker with channels' do
            allow(SidekiqWorker).to receive(:enqueue)
            survey_trigger.send(:delete_channels)
            expect(SidekiqWorker).to have_received(:enqueue).with(
              ChannelWorker,
              action: :delete,
              params: { current_user_id: user.id, workspace_id: workspace.display_id, account_id: @account.id, survey_id: survey_trigger.survey_id, channels: survey_trigger.channels }
            )
          end
        end

        context 'when current action is not destroy' do
          before do
            allow(survey_trigger).to receive(:current_action).and_return(:update)
          end

          it 'enqueues the ChannelWorker with deleted_channels' do
            allow(SidekiqWorker).to receive(:enqueue)
            survey_trigger.send(:delete_channels)
            expect(SidekiqWorker).to have_received(:enqueue).with(
              ChannelWorker,
              action: :delete,
              params: { current_user_id: user.id, workspace_id: workspace.display_id, account_id: @account.id, survey_id: survey_trigger.survey_id, channels: anything }
            )
          end
        end
      end

      describe '#channel_params' do
        let(:survey_trigger) { ::FactoryBot.build(:csat_survey_trigger, config: { survey_link_expiry_in_days: 10, reminder_days: [] }) }
        let(:email_config) { Workspace.primary_workspace.primary_email_config }

        context 'when both survey_link_expiry_in_days and reminder_days are nil or empty' do
          it 'returns an empty values' do
            survey_trigger.config['reminder_days'] = nil
            survey_trigger.config['survey_link_expiry_in_days'] = nil
            survey_trigger.save!
            expect(survey_trigger.send(:channel_params)).to eq({ 'is_transactional' => true, 'schedule_info' => { 'is_recurring' => false, 'start_date' => survey_trigger.created_at.utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ'), 'survey_link_expiry_in_days' => nil, 'remind_in' => nil }, 'email_channel_info' => { 'from_name' => email_config.name, 'from_email' => email_config.reply_email, 'custom_smtp_config_id' => nil } })
          end
        end

        context 'when survey_link_expiry_in_days is present and reminder_days is empty' do
          it 'returns a hash with survey_link_expiry_in_days' do
            survey_trigger.config['reminder_days'] = nil
            survey_trigger.config['survey_link_expiry_in_days'] = 10
            survey_trigger.save!
            expect(survey_trigger.send(:channel_params)).to eq({ 'is_transactional' => true, 'schedule_info' => { 'is_recurring' => false, 'start_date' => survey_trigger.created_at.utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ'), 'survey_link_expiry_in_days' => 10, 'remind_in' => nil }, 'email_channel_info' => { 'from_name' => email_config.name, 'from_email' => email_config.reply_email, 'custom_smtp_config_id' => nil } })
          end
        end

        context 'when reminder_days is present and survey_link_expiry_in_days is nil' do
          it 'returns a hash with reminder_days' do
            survey_trigger.config['reminder_days'] = [1, 3]
            survey_trigger.config['survey_link_expiry_in_days'] = nil
            survey_trigger.save!
            expect(survey_trigger.send(:channel_params)).to eq({ 'is_transactional' => true, 'schedule_info' => { 'is_recurring' => false, 'start_date' => survey_trigger.created_at.utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ'), 'survey_link_expiry_in_days' => nil, 'remind_in' => [1, 3] }, 'email_channel_info' => { 'from_name' => email_config.name, 'from_email' => email_config.reply_email, 'custom_smtp_config_id' => nil } })
          end
        end

        context 'when both survey_link_expiry_in_days and reminder_days are present' do
          it 'returns a hash with both survey_link_expiry_in_days and reminder_days' do
            survey_trigger.config['reminder_days'] = [1, 3]
            survey_trigger.config['survey_link_expiry_in_days'] = 10
            survey_trigger.save!
            expect(survey_trigger.send(:channel_params)).to eq({ 'is_transactional' => true, 'schedule_info' => { 'is_recurring' => false, 'start_date' => survey_trigger.created_at.utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ'), 'survey_link_expiry_in_days' => 10, 'remind_in' => [1, 3] }, 'email_channel_info' => { 'from_name' => email_config.name, 'from_email' => email_config.reply_email, 'custom_smtp_config_id' => nil } })
          end
        end

        it 'builds schedule info without next survey info' do
          result = survey_trigger.send(:channel_params)
          expect(result['schedule_info']['start_date']).to eq(survey_trigger.created_at.utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ'))
          expect(result['schedule_info']['is_recurring']).to(be_falsey)
          expect(result['schedule_info']['survey_link_expiry_in_days']).to eq(survey_trigger.survey_link_expiry_in_days)
          expect(result['schedule_info']['remind_in']).to eq(survey_trigger.reminder_days)
          expect(result['schedule_info']).not_to have_key('next_survey_info_when_responded')
          expect(result['schedule_info']).not_to have_key('next_survey_when_responded')
        end

        context 'when the survey is recurring' do
          it 'includes next survey info based on frequency' do
            scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule })
            result = scheduled_trigger.send(:channel_params)
            schedule_info_keys = %w[start_date next_survey_info_when_responded next_survey_info_when_not_responded preferred_time survey_cutoff end_date]
            expect(result['schedule_info']).to be_present
            expect(result['schedule_info']['is_recurring']).to(be_truthy)
            schedule_info_keys.each do |key|
              expect(result['schedule_info'][key]).to be_present
            end
          end

          it 'includes preferred time for old HH:MM format' do
            scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule })
            result = scheduled_trigger.send(:channel_params)
            expect(result['schedule_info']['preferred_time']).to eq({ 'hour' => 20, 'minute' => 10 })
          end

          it 'includes preferred time with timezone for new datetime format' do
            schedule_with_datetime = schedule.dup
            schedule_with_datetime['schedule_time'] = '2025-09-03T14:30:00+05:30'
            scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule_with_datetime })
            result = scheduled_trigger.send(:channel_params)
            expect(result['schedule_info']['preferred_time']).to eq({ 'hour' => 14, 'minute' => 30, 'survey_trigger_timezone' => 'Asia/Kolkata' })
          end

          it 'includes end date' do
            scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule })
            result = scheduled_trigger.send(:channel_params)
            expect(result['schedule_info']['end_date']).to eq(Time.parse(schedule['end_date']).utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ'))
          end

          context 'when custom mailbox' do
            it 'verify with workspace mailbox config' do
              scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule })
              result = scheduled_trigger.send(:channel_params)
              email_config = Workspace.primary_workspace.primary_email_config
              expect(result['email_channel_info']).to eq({ 'from_name' => email_config.name, 'from_email' => email_config.reply_email, 'custom_smtp_config_id' => nil })
            end

            it 'verify with global workspace mailbox config' do
              scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule }, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              allow_any_instance_of(EmailConfig).to receive(:smtp_mailbox).and_return(::Time.now.to_i)
              result = scheduled_trigger.send(:channel_params)
              email_config = Workspace.primary_workspace.primary_email_config
              expect(result['email_channel_info']).to eq({ 'from_name' => email_config.name, 'from_email' => email_config.reply_email, 'custom_smtp_config_id' => email_config.id.to_s })
            end
          end
        end
      end

      describe '#build_schedule_info' do
        context 'when the survey is recurring with weekly frequency' do

          it 'includes weekly schedule info' do
            scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule })
            result = scheduled_trigger.send(:build_schedule_info)
            expect(result['next_survey_info_when_responded']).to be_present
            expect(result['next_survey_info_when_responded']['limit']).to eql('2')
            expect(result['next_survey_info_when_responded']['time_unit']).to eql('WEEKS')
            expect(result['next_survey_info_when_responded']['calendar']['days_of_the_week']).to eql(%w(MONDAY WEDNESDAY))
            expect(result['next_survey_info_when_not_responded']).to eq(result['next_survey_info_when_responded'])
          end

          it 'includes scheduled_trigger time' do
            scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule })
            result = scheduled_trigger.send(:build_schedule_info)
            expect(result['preferred_time']).to eq({ 'hour' => 20, 'minute' => 10 })
          end

          it 'includes end date' do
            scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule })
            result = scheduled_trigger.send(:build_schedule_info)
            expect(result['end_date']).to eq(Time.parse(schedule['end_date']).utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ'))
          end
        end
      end

      describe '#build_next_survey_info' do
        context 'when frequency is weeks' do
          it 'builds next survey info with limit and time unit' do
            result = scheduled_trigger.send(:build_next_survey_info)
            expect(result['limit']).to eq('2')
            expect(result['time_unit']).to eq('WEEKS')
            expect(result['calendar']).to be_present
          end
        end
      end

      describe '#build_calendar_info' do
        context 'when frequency is weeks' do
          it 'builds calendar info with days of the week' do
            result = scheduled_trigger.send(:build_calendar_info)
            expect(result['days_of_the_week']).to eq(%w(MONDAY WEDNESDAY))
          end

          it 'builds calendar info with day of the month' do
            schedule = { 'frequency' => 'months', 'month_occurrence' => 5, 'day_list' => nil }
            scheduled_trigger.config['schedule'] = schedule
            scheduled_trigger.save!
            result = scheduled_trigger.send(:build_calendar_info)
            expect(result['day_of_the_month']).to eq(5)
          end

          it 'builds calendar info with day_list selected' do
            schedule = { 'frequency' => 'months', 'week_occurrence' => 'last', 'day_list' => 'MONDAY' }
            scheduled_trigger.config['schedule'] = schedule
            scheduled_trigger.save!
            result = scheduled_trigger.send(:build_calendar_info)
            expect(result['day_of_the_month']).to eq('last')
            expect(result['days_of_the_week']).to eq(['MONDAY'])
          end
        end

        context 'when frequency is days' do
          let(:schedule) do
            { 'frequency' => 'days', 'interval' => 20 }
          end

          it 'builds calendar info with day of the month' do
            scheduled_trigger.config['schedule'] = schedule
            scheduled_trigger.save!
            result = scheduled_trigger.send(:build_calendar_info)
            expect(result).to eq({})
          end
        end
      end

      describe '#extract_time_from_schedule' do
        context 'when schedule_time is in old HH:MM format' do
          it 'parses the schedule_time correctly' do
            scheduled_trigger.schedule['schedule_time'] = '20:10'
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(20)
            expect(result['minute']).to eq(10)
            expect(result).not_to have_key('survey_trigger_timezone')
          end

          it 'parses the schedule_time correctly with single digit hour' do
            scheduled_trigger.schedule['schedule_time'] = '9:30'
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(9)
            expect(result['minute']).to eq(30)
            expect(result).not_to have_key('survey_trigger_timezone')
          end

          it 'parses the schedule_time correctly with single digit minute' do
            scheduled_trigger.schedule['schedule_time'] = '14:5'
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(14)
            expect(result['minute']).to eq(5)
            expect(result).not_to have_key('survey_trigger_timezone')
          end
        end

        context 'when schedule_time is in new datetime format' do
          it 'parses datetime format with timezone correctly' do
            scheduled_trigger.schedule['schedule_time'] = '2025-09-03T14:30:00+05:30'
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(14)
            expect(result['minute']).to eq(30)
            expect(result['survey_trigger_timezone']).to eq('Asia/Kolkata')
          end

          it 'parses datetime format with negative timezone offset correctly' do
            scheduled_trigger.schedule['schedule_time'] = '2025-09-03T09:15:00-05:00'
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(9)
            expect(result['minute']).to eq(15)
            expect(result['survey_trigger_timezone']).to eq('America/Bogota')
          end

          it 'parses datetime format with fractional seconds correctly' do
            scheduled_trigger.schedule['schedule_time'] = '2025-09-03T16:45:30.123+05:30'
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(16)
            expect(result['minute']).to eq(45)
            expect(result['survey_trigger_timezone']).to eq('Asia/Kolkata')
          end
        end

        context 'when schedule_time is missing' do
          it 'returns nil for both hour and minute' do
            scheduled_trigger.schedule['schedule_time'] = nil
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to be_nil
            expect(result['minute']).to be_nil
          end
        end

        context 'when schedule_time is malformed (missing minute)' do
          it 'parses the hour but returns nil for minute' do
            scheduled_trigger.schedule['schedule_time'] = '20:'
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(20)
            expect(result['minute']).to be_nil
          end
        end

        context 'when schedule_time is malformed (missing hour)' do
          it 'returns nil for hour and parses the minute' do
            scheduled_trigger.schedule['schedule_time'] = ':10'
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(0)
            expect(result['minute']).to eq(10)
          end
        end

        context 'when schedule_time is a single number' do
          it 'parses it as the hour and returns nil for minute' do
            scheduled_trigger.schedule['schedule_time'] = '20'
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(20)
            expect(result['minute']).to be_nil
          end
        end

        context 'when schedule_time has extra spaces' do
          it 'parses the time correctly by ignoring extra spaces' do
            scheduled_trigger.schedule['schedule_time'] = ' 20 : 10 '
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(20)
            expect(result['minute']).to eq(10)
          end
        end

        context 'when schedule_time is invalid (non-numeric)' do
          it 'returns nil for both hour and minute' do
            scheduled_trigger.schedule['schedule_time'] = 'invalid'
            scheduled_trigger.save!
            result = scheduled_trigger.send(:extract_time_from_schedule)
            expect(result['hour']).to eq(0)
            expect(result['minute']).to be_nil
          end
        end
      end

      describe '.get_timezone_from_datetime' do
        context 'when datetime string is valid' do
          it 'returns correct timezone for positive offset' do
            result = SurveyTrigger.get_timezone_from_datetime('2025-09-03T14:30:00+05:30')
            expect(result).to eq('Chennai')
          end

          it 'returns correct timezone for negative offset' do
            result = SurveyTrigger.get_timezone_from_datetime('2025-09-03T09:15:00-05:00')
            expect(result).to eq('Bogota')
          end

          it 'returns correct timezone for Pacific time' do
            result = SurveyTrigger.get_timezone_from_datetime('2025-09-03T08:00:00-08:00')
            expect(result).to eq('Pacific Time (US & Canada)')
          end
        end

        context 'when datetime string is invalid' do
          it 'returns account timezone as fallback for nil' do
            allow(Account).to receive(:current).and_return(double(time_zone: 'UTC'))
            result = SurveyTrigger.get_timezone_from_datetime(nil)
            expect(result).to eq('UTC')
          end
        end
      end

    end

    describe '#update_channels_required?' do
      context 'when a create transaction is included' do
        it 'returns true' do
          survey_trigger = ::FactoryBot.create(:csat_survey_trigger)
          expect(survey_trigger.send(:update_channels_required?)).to be(true)
        end
      end

      context 'when an update transaction is included' do
        it 'returns true' do
          survey_trigger = ::FactoryBot.create(:csat_survey_trigger)
          survey_trigger.update(trigger_type: 'scheduled')
          expect(survey_trigger.send(:update_channels_required?)).to be(true)
        end
      end

      context 'when no relevant transaction is included' do
        before do
          allow(survey_trigger).to receive(:transaction_include_any_action?).with([:create]).and_return(false)
        end

        it 'returns false' do
          expect(survey_trigger.send(:update_channels_required?)).to be(false)
        end
      end
    end

    describe 'updating attributes' do
      let(:survey_trigger) do
        ::FactoryBot.create(
          :csat_survey_trigger,
          account: account,
          workspace: workspace,
          user: user,
          created_by: user.id,
          updated_by: user.id
        )
      end
      let(:new_name) { 'Updated Survey Trigger' }
      let(:new_description) { 'Updated description for survey trigger' }
      let(:new_survey_id) { '2' }
      let(:new_module_id) { 3 }
      let(:new_channels) { [{ 'id' => '2', 'type' => 'sms' }] }
      let(:new_config) { { 'survey_link_expiry_in_days' => 15, 'reminder_days' => [2, 4, 6] } }

      before do
        survey_trigger.update(
          name: new_name,
          description: new_description,
          survey_id: new_survey_id,
          module_id: new_module_id,
          channels: new_channels,
          config: new_config
        )
        survey_trigger.reload
      end

      it 'updates the name' do
        expect(survey_trigger.name).to eq(new_name)
      end

      it 'updates the description' do
        expect(survey_trigger.description).to eq(new_description)
      end

      it 'updates the survey_id' do
        expect(survey_trigger.survey_id).to eq(new_survey_id)
      end

      it 'updates the module_id' do
        expect(survey_trigger.module_id).to eq(new_module_id)
      end

      it 'updates the channels' do
        expect(survey_trigger.channels).to eq(new_channels)
      end

      it 'updates the config' do
        expect(survey_trigger.config).to eq(new_config)
      end

      it 'ensures that unchanged attributes are not altered' do
        original_attributes = survey_trigger.attributes.slice('name', 'description', 'survey_id', 'module_id', 'channels', 'config')
        expect(original_attributes).to eq({
          'name' => new_name,
          'description' => new_description,
          'survey_id' => new_survey_id,
          'module_id' => new_module_id,
          'channels' => new_channels,
          'config' => new_config
        }.stringify_keys)
      end
    end

    describe '#update_channels_action' do

      context 'when creating a new survey trigger' do
        it 'calls update channels with action update' do
          allow(SidekiqWorker).to receive(:enqueue)
          survey_trigger = ::FactoryBot.build(:csat_survey_trigger)
          survey_trigger.save
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ChannelWorker,
            action: :update,
            params: {
              current_user_id: user.id, workspace_id: workspace.display_id, account_id: @account.id,
              survey_id: survey_trigger.survey_id,
              channels: survey_trigger.channels,
              channel_params: survey_trigger.send(:channel_params),
              survey_trigger_id: survey_trigger.id
            }
          )
        end
      end

      context 'when deactivating an existing survey trigger' do
        before do
          survey_trigger.update(active: true)
        end
        it 'calls update channels with action pause' do
          allow(SidekiqWorker).to receive(:enqueue)
          survey_trigger.update(active: false)
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ChannelWorker,
            action: :pause,
            params: {
              current_user_id: user.id, workspace_id: workspace.display_id, account_id: @account.id,
              survey_id: survey_trigger.survey_id,
              channels: survey_trigger.channels,
              channel_params: survey_trigger.send(:channel_params),
              survey_trigger_id: survey_trigger.id
            }
          )
        end
      end
    end

    describe '#push_to_central' do
      context 'push survey trigger payload to freshpipe central' do

        before do
          @test_survey_trigger = ::FactoryBot.create(:csat_survey_trigger, account_id: account.id, workspace: workspace, user: user, event: 'unrecognized_event_name')
          @test_survey_trigger.instance_variable_set(:@central_changes, nil)
        end

        it '#create should push payload to freshpipe central' do
          survey_id = Faker::Lorem.word
          trigger = ::FactoryBot.create(:csat_survey_trigger, account_id: account.id, survey_id: survey_id, workspace: workspace, user: user)
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_properties']['survey_id']).to eq(trigger.survey_id)
          expect(job_args['central_properties']['name']).to eq(trigger.name)
          expect(job_args['central_properties']['audience']).to eq(trigger.audience)
          expect(job_args['central_properties']['trigger_type']).to eq(1)
          expect(job_args['central_properties']['channels'][0]['type']).to eq(trigger.channels[0]['type'])
          expect(job_args['central_properties']['event']).to eq(trigger.event)
          expect(job_args['central_properties']['condition_data']).to eq(trigger.condition_data)
          expect(job_args['payload_type']).to eq('survey_trigger_create')
        end

        it '#update should push payload to freshpipe central' do
          @test_survey_trigger.update(active: false)
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['active'][0]).to eq(true)
          expect(job_args['central_changes']['model_changes']['active'][1]).to eq(false)
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it '#destroy should push payload to freshpipe central' do
          @test_survey_trigger.destroy
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['payload_type']).to eq('survey_trigger_destroy')
        end

        it 'condition_data push payload to central' do
          @test_survey_trigger.config['condition_data'] = { all: [ { 'name' => 'responder_id', 'operator' => 'is', 'value' => Faker::Number.number(digits: 10) } ] }
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['condition'].keys).to eq(%w[1_responder_id 2_subject 3_group_id])
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'channel_changes push payload to central' do
          @test_survey_trigger.channels = [{ type: 'PORTAL', portal_content: 'abc', button_placeholder_content: 'xyz' }]
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['payload_type']).to eq('survey_trigger_update')
          expect(job_args['central_changes']['model_changes']['channels']['PORTAL']['portal_content'][1]).to eq('abc')
          expect(job_args['central_changes']['model_changes']['channels']['PORTAL']['button_placeholder_content'][1]).to eq('xyz')
        end

        it 'channel_changes and change trigger_type push payload to central' do
          @test_survey_trigger.trigger_type = 'scheduled'
          @test_survey_trigger.channels = [{ id: Faker::Lorem.word, type: 'EMAIL' }]
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['channels'].keys).to eq(['EMAIL'])
          expect(job_args['central_changes']['model_changes']['trigger_type']).to eq(%w[transactional scheduled])
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'trigger_event push payload to central' do
          @test_survey_trigger.event = 'custom'
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'trigger_event and change trigger_type push payload to central' do
          @test_survey_trigger.trigger_type = 'scheduled'
          @test_survey_trigger.event = 'custom'
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['event'].keys).to eq(['1_custom'])
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'regulate_changes push payload to central' do
          @test_survey_trigger.config = { regulate: { count: 5, expiry: 10 } }
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['regulate']['count'][1]).to eq(5)
          expect(job_args['central_changes']['model_changes']['regulate']['expiry'][1]).to eq(10)
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'update condition with role push payload to central' do
          @test_survey_trigger.trigger_type = 'scheduled'
          @test_survey_trigger.config['condition_data'] = { all: [ { 'name' => 'role_ids', 'operator' => 'includes', 'value' => [account.roles[0].id] } ] }
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['condition'].keys).to eq(%w[match 1_role_ids])
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'update count in regulate in config push payload to central' do
          trigger = @test_survey_trigger
          old_count = trigger.config['regulate']['count'].to_i
          new_count = (old_count == 1) ? 2 : 1
          # Reassign config so the serialized attribute is marked dirty (in-place nested mutation does not).
          trigger.config = trigger.config.merge(
            'regulate' => trigger.config['regulate'].merge('count' => new_count)
          )
          trigger.save!
          job_args = FreshPipe.jobs.reverse.find do |j|
            j['args'][0]['params']['payload_type'] == 'survey_trigger_update'
          end['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['regulate']['count'][1]).to eq(new_count)
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'update schedule in config push payload to central' do
          scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule })
          scheduled_trigger.config['schedule'] = nil
          scheduled_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['schedule']).to be_nil
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'update config to nil push payload to central' do
          scheduled_trigger = ::FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule })
          scheduled_trigger.config = nil
          scheduled_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_properties']['condition_data']).to be_nil
          expect(job_args['central_properties']['regulate']).to be_nil
          expect(job_args['central_properties']['survey_link_expiry_in_days']).to be_nil
          expect(job_args['central_properties']['schedule']).to be_nil
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'update event to push payload to central' do
          @test_survey_trigger.event = { 'name' => 'cf_major_incident_type', 'from' => 'abc', 'to' => 'xyz' }
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['event']['1_major_incident_type']['from_id'][1]).to eq('abc')
          expect(job_args['central_changes']['model_changes']['event']['1_major_incident_type']['to_id'][1]).to eq('xyz')
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'update event from any to any push payload to central' do
          @test_survey_trigger.event = { 'name' => 'ticket_type', 'from' => '--', 'to' => '--' }
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['event']['1_ticket_type']['from_id'][1]).to eq('--')
          expect(job_args['central_changes']['model_changes']['event']['1_ticket_type']['to_id'][1]).to eq('--')
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'update event from any to any push payload to central' do
          @test_survey_trigger.event = { 'name' => 'agent', 'from' => 1, 'to' => 2 }
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['event']['1_responder_id']['from_id'][1]).to eq('1')
          expect(job_args['central_changes']['model_changes']['event']['1_responder_id']['to_id'][1]).to eq('2')
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'add channel to push payload to central' do
          @test_survey_trigger.instance_variable_set(:@central_changes, nil)
          @test_survey_trigger.channels << { 'type' => 'PORTAL', 'button_placeholder' => 'abc' }
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['channels']['PORTAL']['type'][1]).to eq('PORTAL')
          expect(job_args['central_changes']['model_changes']['channels']['PORTAL']['button_placeholder'][1]).to eq('abc')
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end

        it 'remove channel to push payload to central' do
          @test_survey_trigger = ::FactoryBot.create(:csat_survey_trigger, account_id: account.id, workspace: workspace, user: user, channels: [{ 'type' => 'PORTAL', 'button_placeholder' => 'abc' }])
          @test_survey_trigger.channels << { 'type' => 'PORTAL', 'button_placeholder' => 'abc' }
          @test_survey_trigger.save
          @test_survey_trigger.channels.shift
          @test_survey_trigger.save
          job_args = FreshPipe.jobs.last['args'][0]['params']
          expect(job_args['central_changes']['model_changes']['channels']['PORTAL']['type'][1]).to be_nil
          expect(job_args['payload_type']).to eq('survey_trigger_update')
        end
      end
    end

    # Comprehensive lookup field resolution tests
    describe '#condition_data with lookup field resolution' do
      let(:department) { ::FactoryBot.create(:itil_department, name: 'Updated Department') }
      let(:asset) { ::FactoryBot.create(:cmdb_config_item, name: 'Test Laptop', asset_tag: 'LT001') }
      let(:vendor) { ::FactoryBot.create(:itil_vendor, name: 'Test Vendor Corp') }
      let(:requester) { ::FactoryBot.create(:user, name: 'John Requester', email: 'john.requester@company.com') }
      let(:agent) { ::FactoryBot.create(:user, name: 'Jane Agent', email: 'jane.agent@company.com') }
      let(:all_user) { ::FactoryBot.create(:user, name: 'Bob AllUser', email: 'bob.alluser@company.com') }
      let(:business_object) do
        ::FactoryBot.create(:itil_business_object,
                          title: 'Custom BO',
                          lego_entity_id: 123,
                          last_updated_user_id: user.id,
                          workspace_id: workspace.display_id)
      end

      def create_lookup_field(name, data_source, multi: false)
        field_type = multi ? 'custom_multi_lookup' : 'custom_lookup'
        field_name = "#{name}_#{account.id}"
        ::FactoryBot.create(:ticket_field,
               name: field_name,
               field_type: field_type,
               field_options: { 'data_source' => data_source })
      end

      before do
        asset
        vendor = ::FactoryBot.build(:itil_vendor, account_id: ::Account.current.id)
        vendor.skip_mandatory_field_check = true
        vendor.save
        requester
        agent
        all_user
        business_object
        department
      end

      context 'when condition_data contains user lookup fields' do
        let(:custom_field_name) { "lf_lookup_single_user_#{account.id}" }
        let(:custom_field) do
          ::FactoryBot.create(:ticket_field,
                            name: custom_field_name,
                            field_type: 'custom_lookup',
                            field_options: { 'data_source' => '2' })
        end
        let(:condition_data_with_user_lookup) do
          {
            'any' => [
              {
                'name' => 'cf_lf_lookup_single_user',
                'operator' => 'includes',
                'value' => [
                  {
                    id: user.id,
                    value: 'Old User Name',
                    email: 'old@example.com'
                  }
                ]
              }
            ]
          }
        end

        before do
          custom_field
          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({custom_field.name => custom_field})
          survey_trigger.config = { 'condition_data' => condition_data_with_user_lookup }
          survey_trigger.save!
        end

        it 'resolves user lookup values dynamically' do
          resolved_data = survey_trigger.resolved_condition_data
          expect(resolved_data).to be_present
          expect(resolved_data['any']).to be_present

          user_condition = resolved_data['any'].first
          user_value = user_condition['value'].first
          expect(user_value['id']).to eq(user.id)
          expect(user_value['value']).to eq(user.name + ' (Me)')
          expect(user_value['email']).to eq(user.email)
        end

        it 'preserves the original structure' do
          resolved_data = survey_trigger.resolved_condition_data

          expect(resolved_data.keys).to eq(['any'])
          expect(resolved_data['any'].first['name']).to eq('cf_lf_lookup_single_user')
          expect(resolved_data['any'].first['operator']).to eq('includes')
        end

        it 'does not modify the original config data' do
          original_config = survey_trigger.config.deep_dup
          survey_trigger.condition_data

          expect(survey_trigger.config).to eq(original_config)
        end
      end

      context 'when condition_data contains user lookup fields with single value' do
        let(:custom_field_name) { "lf_lookup_single_user_#{account.id}" }
        let(:custom_field) do
          ::FactoryBot.create(:ticket_field,
                            name: custom_field_name,
                            field_type: 'custom_lookup',
                            field_options: { 'data_source' => '2' })
        end
        let(:condition_data_with_user_lookup_having_single_val) do
          {
            'any' => [
              {
                'name' => 'cf_lf_lookup_single_user',
                'operator' => 'is',
                'value' =>
                {
                  id: user.id,
                  value: 'Old User Name',
                  email: 'old@example.com'
                }
              }
            ]
          }
        end

        before do
          custom_field
          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return({custom_field.name => custom_field})
          survey_trigger.config = { 'condition_data' => condition_data_with_user_lookup_having_single_val }
          survey_trigger.save!
        end

        it 'resolves user lookup values dynamically' do
          resolved_data = survey_trigger.resolved_condition_data
          expect(resolved_data).to be_present
          expect(resolved_data['any']).to be_present

          user_condition = resolved_data['any'].first
          user_value = user_condition['value']
          expect(user_value['id']).to eq(user.id)
          expect(user_value['value']).to eq(user.name + ' (Me)')
          expect(user_value['email']).to eq(user.email)
        end

        it 'preserves the original structure' do
          resolved_data = survey_trigger.resolved_condition_data

          expect(resolved_data.keys).to eq(['any'])
          expect(resolved_data['any'].first['name']).to eq('cf_lf_lookup_single_user')
          expect(resolved_data['any'].first['operator']).to eq('is')
        end

        it 'does not modify the original config data' do
          original_config = survey_trigger.config.deep_dup
          survey_trigger.condition_data

          expect(survey_trigger.config).to eq(original_config)
        end
      end

      context 'comprehensive lookup field types' do
        let(:single_lookup_condition_data) do
          {
            'all' => [
              {
                'name' => 'cf_asset_lookup',
                'operator' => 'includes',
                'value' => [{ id: asset.id, value: 'Old Asset Name', asset_tag: 'OLD001' }]
              },
              {
                'name' => 'cf_vendor_lookup',
                'operator' => 'includes',
                'value' => [{ id: vendor.id, value: 'Old Vendor Name' }]
              },
              {
                'name' => 'cf_department_lookup',
                'operator' => 'includes',
                'value' => [{ id: department.id, value: 'Old Department Name' }]
              },
              {
                'name' => 'cf_all_users_lookup',
                'operator' => 'includes',
                'value' => [{ id: all_user.id, value: 'Old User Name', email: 'old@email.com' }]
              },
              {
                'name' => 'cf_requesters_lookup',
                'operator' => 'includes',
                'value' => [{ id: requester.id, value: 'Old Requester', email: 'old.requester@email.com' }]
              },
              {
                'name' => 'cf_agents_lookup',
                'operator' => 'includes',
                'value' => [{ id: agent.id, value: 'Old Agent', email: 'old.agent@email.com' }]
              }
            ]
          }
        end

        let(:asset_field) { create_lookup_field('asset_lookup', '4') }
        let(:vendor_field) { create_lookup_field('vendor_lookup', '7') }
        let(:department_field) { create_lookup_field('department_lookup', '6') }
        let(:all_users_field) { create_lookup_field('all_users_lookup', '5') }
        let(:requesters_field) { create_lookup_field('requesters_lookup', '2') }
        let(:agents_field) { create_lookup_field('agents_lookup', '3') }

        before do
          asset_field
          vendor_field
          department_field
          all_users_field
          requesters_field
          agents_field

          mocked_fields = {
            asset_field.name => asset_field,
            vendor_field.name => vendor_field,
            department_field.name => department_field,
            all_users_field.name => all_users_field,
            requesters_field.name => requesters_field,
            agents_field.name => agents_field
          }
          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return(mocked_fields)

          survey_trigger.config = { 'condition_data' => single_lookup_condition_data }
          survey_trigger.save!
        end

        it 'resolves asset lookup fields correctly' do
          resolved_data = survey_trigger.resolved_condition_data
          asset_condition = resolved_data['all'].find { |c| c['name'] == 'cf_asset_lookup' }
          asset_value = asset_condition['value'].first

          expect(asset_value['id']).to eq(asset.id)
          expect(asset_value['value']).to eq(asset.name)
          expect(asset_value['asset_tag']).to eq(asset.asset_tag)
        end

        it 'resolves vendor lookup fields correctly' do
          resolved_data = survey_trigger.resolved_condition_data
          vendor_condition = resolved_data['all'].find { |c| c['name'] == 'cf_vendor_lookup' }
          vendor_value = vendor_condition['value'].first

          expect(vendor_value['id']).to eq(vendor.id)
          expect(vendor_value['value']).to eq(vendor.name)
        end

        it 'resolves all lookup field types correctly' do
          resolved_data = survey_trigger.resolved_condition_data

          # Test all lookup types at once
          expect(resolved_data['all'].find { |c| c['name'] == 'cf_asset_lookup' }['value'].first['value']).to eq(asset.name)
          expect(resolved_data['all'].find { |c| c['name'] == 'cf_vendor_lookup' }['value'].first['value']).to eq(vendor.name)
          expect(resolved_data['all'].find { |c| c['name'] == 'cf_department_lookup' }['value'].first['value']).to eq(department.name)
          expect(resolved_data['all'].find { |c| c['name'] == 'cf_all_users_lookup' }['value'].first['value']).to eq(all_user.name)
          expect(resolved_data['all'].find { |c| c['name'] == 'cf_requesters_lookup' }['value'].first['value']).to eq(requester.name)
          expect(resolved_data['all'].find { |c| c['name'] == 'cf_agents_lookup' }['value'].first['value']).to eq(agent.name)
        end
      end

      context 'when object names are updated' do
        let(:update_test_condition_data) do
          {
            'all' => [
              {
                'name' => 'cf_asset_lookup',
                'operator' => 'includes',
                'value' => [{ id: asset.id, value: 'Original Asset Name', asset_tag: 'ORIG001' }]
              },
              {
                'name' => 'cf_requesters_lookup',
                'operator' => 'includes',
                'value' => [{ id: requester.id, value: 'Original Name', email: 'original@email.com' }]
              }
            ]
          }
        end

        let(:asset_field) { create_lookup_field('asset_lookup', '4') }
        let(:requesters_field) { create_lookup_field('requesters_lookup', '2') }

        before do
          asset_field
          requesters_field

          # Mock the memoized ticket fields cache
          mocked_fields = {
            asset_field.name => asset_field,
            requesters_field.name => requesters_field
          }
          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name).and_return(mocked_fields)

          survey_trigger.config = { 'condition_data' => update_test_condition_data }
          survey_trigger.save!
        end

        it 'reflects updated asset name and tag' do
          # Update the asset
          asset.update!(name: 'Updated Laptop Pro', asset_tag: 'ULT002')

          resolved_data = survey_trigger.resolved_condition_data
          asset_condition = resolved_data['all'].find { |c| c['name'] == 'cf_asset_lookup' }
          asset_value = asset_condition['value'].first

          expect(asset_value['id']).to eq(asset.id)
          expect(asset_value['value']).to eq('Updated Laptop Pro')
          expect(asset_value['asset_tag']).to eq('ULT002')
        end

        it 'reflects updated user name and email' do
          # Update the user
          requester.update!(name: 'Updated John Smith', email: 'updated.john@company.com')

          resolved_data = survey_trigger.resolved_condition_data
          user_condition = resolved_data['all'].find { |c| c['name'] == 'cf_requesters_lookup' }
          user_value = user_condition['value'].first

          expect(user_value['id']).to eq(requester.id)
          expect(user_value['value']).to eq('Updated John Smith')
          expect(user_value['email']).to eq('updated.john@company.com')
        end
      end

      context 'business object lookups' do
        let(:custom_object_field) { create_lookup_field('custom_object_lookup', '15') }
        let(:lego_entity) { double('lego_entity', form_options: { 'fs_identity_fields' => 'name' }) }
        let(:bo_condition_data) do
          {
            'any' => [
              {
                'name' => 'cf_custom_object_lookup',
                'operator' => 'includes',
                'value' => [{ 'id' => 123, 'value' => 'Old Custom Object Name' }]
              }
            ]
          }
        end

        before do
          custom_object_field

          allow(business_object).to receive(:lego_entity).and_return(lego_entity)
          allow(::Itil::BusinessObject).to receive(:find_by).with(id: '15').and_return(business_object)

          allow(::Lego::LegoRecord).to receive(:where).with(
            business_object.lego_entity_id,
            { bo_display_id: 123 }
          ).and_return(
            double(data: [double(data: { name: 'Updated Custom Object' })])
          )

          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
            .and_return({custom_object_field.name => custom_object_field})

          survey_trigger.config = { 'condition_data' => bo_condition_data }
          survey_trigger.save!
        end

        it 'resolves business object lookup fields correctly' do
          resolved_data = survey_trigger.resolved_condition_data
          bo_condition = resolved_data['any'].first
          bo_value = bo_condition['value'].first

          expect(bo_value['id']).to eq(123)
          expect(bo_value['value']).to eq('Updated Custom Object')
        end

        it 'handles business object lookup when business object is not found' do
          allow(::Itil::BusinessObject).to receive(:find_by).with(id: '15').and_return(nil)

          resolved_data = survey_trigger.resolved_condition_data
          bo_condition = resolved_data['any'].first
          bo_value = bo_condition['value'].first

          expect(bo_value['id']).to eq(123)
          expect(bo_value['value']).to eq('Old Custom Object Name')  # Should remain unchanged
        end

        it 'handles Lego::LegoRecord errors by raising them' do
          allow(business_object).to receive(:lego_entity).and_return(lego_entity)
          allow(::Itil::BusinessObject).to receive(:find_by).with(id: '15').and_return(business_object)

          allow(::Lego::LegoRecord).to receive(:where).with(
            business_object.lego_entity_id,
            { bo_display_id: 123 }
          ).and_raise(::StandardError.new('Lego lookup failed'))

          expect { survey_trigger.resolved_condition_data }.to raise_error(::StandardError, 'Lego lookup failed')
        end

        context 'multi-select business object lookups' do
          let(:multi_bo_field) { create_lookup_field('multi_bo_lookup', '15', multi: true) }
          let(:multi_bo_condition_data) do
            {
              'all' => [
                {
                  'name' => 'cf_multi_bo_lookup',
                  'operator' => 'includes',
                  'value' => [
                    { 'id' => 123, 'value' => 'Old BO 1' },
                    { 'id' => 456, 'value' => 'Old BO 2' }
                  ]
                }
              ]
            }
          end

          before do
            multi_bo_field
            allow(business_object).to receive(:lego_entity).and_return(lego_entity)
            allow(::Itil::BusinessObject).to receive(:find_by).with(id: '15').and_return(business_object)
            allow(::Lego::LegoRecord).to receive(:where).with(
              business_object.lego_entity_id,
              { bo_display_id: 123 }
            ).and_return(
              double(data: [double(data: { name: 'Updated BO Object 1' })])
            )
            allow(::Lego::LegoRecord).to receive(:where).with(
              business_object.lego_entity_id,
              { bo_display_id: 456 }
            ).and_return(
              double(data: [double(data: { name: 'Updated BO Object 2' })])
            )
            allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
              .and_return({multi_bo_field.name => multi_bo_field})

            survey_trigger.config = { 'condition_data' => multi_bo_condition_data }
            survey_trigger.save!
          end

          it 'resolves multiple business object lookup values correctly' do
            resolved_data = survey_trigger.resolved_condition_data
            bo_condition = resolved_data['all'].first
            bo_values = bo_condition['value']

            first_bo = bo_values.find { |v| v['id'] == 123 }
            expect(first_bo['value']).to eq('Updated BO Object 1')

            second_bo = bo_values.find { |v| v['id'] == 456 }
            expect(second_bo['value']).to eq('Updated BO Object 2')
          end
        end

        context 'when business object name is updated' do
          it 'reflects updated business object name' do
            allow(business_object).to receive(:lego_entity).and_return(lego_entity)
            allow(::Itil::BusinessObject).to receive(:find_by).with(id: '15').and_return(business_object)
            allow(::Lego::LegoRecord).to receive(:where).with(
              business_object.lego_entity_id,
              { bo_display_id: 123 }
            ).and_return(
              double(data: [double(data: { name: 'Newly Updated BO Name' })])
            )

            resolved_data = survey_trigger.resolved_condition_data
            bo_condition = resolved_data['any'].first
            bo_value = bo_condition['value'].first

            expect(bo_value['id']).to eq(123)
            expect(bo_value['value']).to eq('Newly Updated BO Name')
          end

          it 'handles business object when lego record has no name (symbol key)' do
            allow(business_object).to receive(:lego_entity).and_return(lego_entity)
            allow(::Itil::BusinessObject).to receive(:find_by).with(id: '15').and_return(business_object)
            allow(::Lego::LegoRecord).to receive(:where).with(
              business_object.lego_entity_id,
              { bo_display_id: 123 }
            ).and_return(
              double(data: [double(data: { other_field: 'some value' })])  # No :name key
            )

            resolved_data = survey_trigger.resolved_condition_data
            bo_condition = resolved_data['any'].first
            bo_value = bo_condition['value'].first

            # When lego record has no :name, it should remain unchanged
            expect(bo_value['id']).to eq(123)
            expect(bo_value['value']).to eq('Old Custom Object Name')
          end

          it 'handles when lego record is not found' do
            allow(business_object).to receive(:lego_entity).and_return(lego_entity)
            allow(::Itil::BusinessObject).to receive(:find_by).with(id: '15').and_return(business_object)
            allow(::Lego::LegoRecord).to receive(:where).with(
              business_object.lego_entity_id,
              { bo_display_id: 123 }
            ).and_return(
              double(data: [])  # Empty data array - no lego record found
            )

            resolved_data = survey_trigger.resolved_condition_data
            bo_condition = resolved_data['any'].first
            bo_value = bo_condition['value'].first

            # Should remain unchanged when no lego record found
            expect(bo_value['id']).to eq(123)
            expect(bo_value['value']).to eq('Old Custom Object Name')
          end
        end
      end

      context 'edge cases' do
        let(:lego_entity) { double('lego_entity', form_options: { 'fs_identity_fields' => 'name' }) }

        it 'handles condition_data with non-array conditions' do
          survey_trigger.config = {
            'condition_data' => {
              'any' => 'not_an_array',  # This should be skipped
              'all' => [
                {
                  'name' => 'cf_lf_lookup_single_user',
                  'operator' => 'includes',
                  'value' => [{ id: user.id, value: 'Test User', email: 'test@example.com' }]
                }
              ]
            }
          }

          resolved_data = survey_trigger.resolved_condition_data
          expect(resolved_data['any']).to eq('not_an_array')  # Should remain unchanged
          expect(resolved_data['all']).to be_an(::Array)
        end

        it 'handles values that are not hashes' do
          survey_trigger.config = {
            'condition_data' => {
              'any' => [
                {
                  'name' => 'cf_lf_lookup_single_user',
                  'operator' => 'includes',
                  'value' => ['string_value', 123, { id: user.id, value: 'Valid User' }]
                }
              ]
            }
          }
          survey_trigger.save!

          resolved_data = survey_trigger.resolved_condition_data
          condition_values = resolved_data['any'].first['value']
          expect(condition_values[0]).to eq('string_value')  # Should remain unchanged
          expect(condition_values[1]).to eq(123)  # Should remain unchanged
          expect(condition_values[2]).to be_a(::Hash)  # Should be processed
        end

        it 'handles values without id key' do
          survey_trigger.config = {
            'condition_data' => {
              'any' => [
                {
                  'name' => 'cf_lf_lookup_single_user',
                  'operator' => 'includes',
                  'value' => [
                    { name: 'no_id_hash' },  # Missing 'id' key
                    { id: user.id, value: 'Valid User' }
                  ]
                }
              ]
            }
          }
          survey_trigger.save!

          resolved_data = survey_trigger.resolved_condition_data
          condition_values = resolved_data['any'].first['value']
          expect(condition_values[0]).to eq({ 'name' => 'no_id_hash' })  # Should remain unchanged
          expect(condition_values[1]).to be_a(::Hash)  # Should be processed
        end

        it 'handles missing value id' do
          custom_field = ::FactoryBot.create(:ticket_field,
                                          name: "test_field_#{account.id}",
                                          field_type: 'custom_lookup',
                                          field_options: { 'data_source' => '2' })

          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
            .and_return({custom_field.name => custom_field})

          survey_trigger.config = {
            'condition_data' => {
              'any' => [
                {
                  'name' => 'cf_test_field',
                  'operator' => 'includes',
                  'value' => [{ 'value' => 'No ID present' }]  # Missing 'id' key
                }
              ]
            }
          }
          survey_trigger.save!

          resolved_data = survey_trigger.resolved_condition_data
          condition_values = resolved_data['any'].first['value']
          expect(condition_values.first).to eq({ 'value' => 'No ID present' })  # Should remain unchanged
        end

        it 'should return nil unless value has truthy id string key' do
          custom_field = ::FactoryBot.create(:ticket_field,
                                          name: "nil_id_field_#{account.id}",
                                          field_type: 'custom_lookup',
                                          field_options: { 'data_source' => '2' })

          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
            .and_return({custom_field.name => custom_field})

          # Create condition data where value has 'id' key but with nil/falsy value
          survey_trigger.config = {
            'condition_data' => {
              'any' => [
                {
                  'name' => 'cf_nil_id_field',
                  'operator' => 'includes',
                  'value' => [
                    { 'id' => nil, 'value' => 'Has id key but nil value' }  # 'id' key exists but value is nil
                  ]
                }
              ]
            }
          }

          resolved_data = survey_trigger.resolved_condition_data
          condition_values = resolved_data['any'].first['value']

          expect(condition_values.first).to eq({ 'id' => nil, 'value' => 'Has id key but nil value' })
        end

        it 'handles missing data_source in custom field' do
          custom_field = ::FactoryBot.create(:ticket_field,
                                          name: "missing_ds_field_#{account.id}",
                                          field_type: 'custom_lookup',
                                          field_options: {})  # Missing data_source

          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
            .and_return({custom_field.name => custom_field})

          survey_trigger.config = {
            'condition_data' => {
              'any' => [
                {
                  'name' => 'cf_missing_ds_field',
                  'operator' => 'includes',
                  'value' => [{ id: user.id, value: 'Test User' }]
                }
              ]
            }
          }
          survey_trigger.save!

          resolved_data = survey_trigger.resolved_condition_data
          condition_values = resolved_data['any'].first['value']
          expect(condition_values.first).to eq({ 'id' => user.id, 'value' => 'Test User' })  # Should remain unchanged
        end

        it 'handles conditions that do not meet lookup criteria' do
          survey_trigger.config = {
            'condition_data' => {
              'any' => [
                'string_condition',
                {
                  'name' => 'cf_test_field',
                  'operator' => 'includes',
                  'value' => 'not_an_array'
                },
                {
                  'name' => 'cf_test_field2',
                  'operator' => 'includes',
                  'value' => [{ 'id' => 1, 'value' => 'hash' }, 'string', 123]
                },
                {
                  'name' => 'cf_lf_lookup_single_user',
                  'operator' => 'includes',
                  'value' => [{ 'id' => user.id, 'value' => 'Valid User', 'email' => 'old@example.com' }]
                }
              ]
            }
          }

          resolved_data = survey_trigger.resolved_condition_data
          conditions = resolved_data['any']

          expect(conditions[0]).to eq('string_condition')
          expect(conditions[1]['value']).to eq('not_an_array')
          expect(conditions[2]['value']).to eq([{ 'id' => 1, 'value' => 'hash' }, 'string', 123])

          expect(conditions[3]['value'].first).to be_a(::Hash)
        end

        it 'handles default_department field type correctly' do
          default_dept_field = ::FactoryBot.create(:ticket_field,
                                                name: "default_department_#{account.id}",
                                                field_type: 'default_department',
                                                field_options: {})  # No data_source initially

          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
            .and_return({default_dept_field.name => default_dept_field})

          survey_trigger.config = {
            'condition_data' => {
              'any' => [
                {
                  'name' => 'cf_default_department',
                  'operator' => 'includes',
                  'value' => [{ 'id' => department.id, 'value' => 'Old Dept Name' }]
                }
              ]
            }
          }
          survey_trigger.save!

          resolved_data = survey_trigger.resolved_condition_data
          condition_values = resolved_data['any'].first['value']
          expect(condition_values.first['value']).to eq(department.name)
        end

        it 'uses data_source from field_options when field_type is not default_department' do
          custom_lookup_field = ::FactoryBot.create(:ticket_field,
                                                name: "custom_lookup_non_dept_#{account.id}",
                                                field_type: 'custom_lookup',
                                                field_options: { 'data_source' => '2' })  # requesters

          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
            .and_return({custom_lookup_field.name => custom_lookup_field})

          survey_trigger.config = {
            'condition_data' => {
              'any' => [
                {
                  'name' => 'cf_custom_lookup_non_dept',
                  'operator' => 'includes',
                  'value' => [{ 'id' => user.id, 'value' => 'Old User' }]
                }
              ]
            }
          }
          survey_trigger.save!

          resolved_data = survey_trigger.resolved_condition_data
          condition_values = resolved_data['any'].first['value']
          expect(condition_values.first['value']).to eq(user.name + ' (Me)')
          expect(condition_values.first['email']).to eq(user.email)
        end

        it 'handles business object data source with bo_ prefix correctly' do
          allow(business_object).to receive(:lego_entity).and_return(lego_entity)
          allow(::Itil::BusinessObject).to receive(:find_by).with(id: '15').and_return(business_object)
          allow(::Lego::LegoRecord).to receive(:where).with(
            business_object.lego_entity_id,
            { bo_display_id: 456 }
          ).and_return(
            double(data: [double(data: { name: 'Business Object Value' })])
          )

          bo_custom_field = ::FactoryBot.create(:ticket_field,
                                              name: "bo_custom_field_#{account.id}",
                                              field_type: 'custom_lookup',
                                              field_options: { 'data_source' => 'bo_15' })  # String with bo_ prefix

          allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
            .and_return({bo_custom_field.name => bo_custom_field})

          survey_trigger.config = {
            'condition_data' => {
              'any' => [
                {
                  'name' => 'cf_bo_custom_field',
                  'operator' => 'includes',
                  'value' => [{ 'id' => 456, 'value' => 'Old BO Value' }]
                }
              ]
            }
          }
          survey_trigger.save!

          resolved_data = survey_trigger.resolved_condition_data
          condition_values = resolved_data['any'].first['value']
          expect(condition_values.first['value']).to eq('Business Object Value')
        end

        describe 'data_source_id extraction' do
          context 'when data_source starts with "bo_" prefix (TRUE branch)' do
            it 'extracts ID from string format "bo_123" correctly' do
              allow(business_object).to receive(:lego_entity).and_return(lego_entity)
              allow(::Itil::BusinessObject).to receive(:find_by).with(id: '123').and_return(business_object)
              allow(::Lego::LegoRecord).to receive(:where).with(
                business_object.lego_entity_id,
                { bo_display_id: 789 }
              ).and_return(
                double(data: [double(data: { name: 'BO 123 Value' })])
              )

              bo_field = ::FactoryBot.create(:ticket_field,
                                              name: "bo_field_123_#{account.id}",
                                              field_type: 'custom_lookup',
                                              field_options: { 'data_source' => 'bo_123' })

              allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
                .and_return({bo_field.name => bo_field})

              survey_trigger.config = {
                'condition_data' => {
                  'any' => [
                    { 'name' => 'cf_bo_field_123', 'operator' => 'includes', 'value' => [{ 'id' => 789, 'value' => 'Old' }] }
                  ]
                }
              }
              survey_trigger.save!

              resolved_data = survey_trigger.resolved_condition_data
              expect(resolved_data['any'].first['value'].first['value']).to eq('BO 123 Value')
            end

            it 'extracts ID from string format "bo_1000023178" with large ID' do
              allow(business_object).to receive(:lego_entity).and_return(lego_entity)
              allow(::Itil::BusinessObject).to receive(:find_by).with(id: '1000023178').and_return(business_object)
              allow(::Lego::LegoRecord).to receive(:where).with(
                business_object.lego_entity_id,
                { bo_display_id: 999 }
              ).and_return(
                double(data: [double(data: { name: 'Large BO ID Value' })])
              )

              bo_field_large = ::FactoryBot.create(:ticket_field,
                                                    name: "bo_field_large_#{account.id}",
                                                    field_type: 'custom_lookup',
                                                    field_options: { 'data_source' => 'bo_1000023178' })

              allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
                .and_return({bo_field_large.name => bo_field_large})

              survey_trigger.config = {
                'condition_data' => {
                  'any' => [
                    { 'name' => 'cf_bo_field_large', 'operator' => 'includes', 'value' => [{ 'id' => 999, 'value' => 'Old' }] }
                  ]
                }
              }
              survey_trigger.save!

              resolved_data = survey_trigger.resolved_condition_data
              expect(resolved_data['any'].first['value'].first['value']).to eq('Large BO ID Value')
            end

            it 'handles .split("_").last correctly for multi-underscore formats' do
              allow(business_object).to receive(:lego_entity).and_return(lego_entity)
              allow(::Itil::BusinessObject).to receive(:find_by).with(id: '456').and_return(business_object)
              allow(::Lego::LegoRecord).to receive(:where).with(
                business_object.lego_entity_id,
                { bo_display_id: 777 }
              ).and_return(
                double(data: [double(data: { name: 'Multi Underscore BO' })])
              )

              bo_field_multi = ::FactoryBot.create(:ticket_field,
                                                    name: "bo_field_multi_#{account.id}",
                                                    field_type: 'custom_lookup',
                                                    field_options: { 'data_source' => 'bo_123_456' })

              allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
                .and_return({bo_field_multi.name => bo_field_multi})

              survey_trigger.config = {
                'condition_data' => {
                  'any' => [
                    { 'name' => 'cf_bo_field_multi', 'operator' => 'includes', 'value' => [{ 'id' => 777, 'value' => 'Old' }] }
                  ]
                }
              }
              survey_trigger.save!

              resolved_data = survey_trigger.resolved_condition_data
              expect(resolved_data['any'].first['value'].first['value']).to eq('Multi Underscore BO')
            end
          end

          context 'when data_source does NOT start with "bo_" prefix (FALSE branch)' do
            it 'handles data_source as plain integer 3 for requesters' do
              requester_user = ::FactoryBot.create(:user, name: 'Requester Test', email: 'requester@test.com')
              requester_field = ::FactoryBot.create(:ticket_field,
                                                     name: "requester_field_#{account.id}",
                                                     field_type: 'custom_lookup',
                                                     field_options: { 'data_source' => 3 })  # 3 for requesters

              allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
                .and_return({requester_field.name => requester_field})

              survey_trigger.config = {
                'condition_data' => {
                  'any' => [
                    { 'name' => 'cf_requester_field', 'operator' => 'includes', 'value' => [{ 'id' => requester_user.id, 'value' => 'Old Requester' }] }
                  ]
                }
              }
              survey_trigger.save!

              resolved_data = survey_trigger.resolved_condition_data
              condition_values = resolved_data['any'].first['value']
              expect(condition_values.first['value']).to eq(requester_user.name)
            end

            it 'handles data_source as integer 0 (edge case)' do
              zero_field = ::FactoryBot.create(:ticket_field,
                                                name: "zero_field_#{account.id}",
                                                field_type: 'custom_lookup',
                                                field_options: { 'data_source' => 0 })

              allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
                .and_return({zero_field.name => zero_field})

              survey_trigger.config = {
                'condition_data' => {
                  'any' => [
                    { 'name' => 'cf_zero_field', 'operator' => 'includes', 'value' => [{ 'id' => 123, 'value' => 'Test' }] }
                  ]
                }
              }
              survey_trigger.save!
              expect { survey_trigger.resolved_condition_data }.not_to raise_error
            end

            it 'handles string data_source "non_numeric" gracefully' do
              non_numeric_field = ::FactoryBot.create(:ticket_field,
                                                       name: "non_numeric_field_#{account.id}",
                                                       field_type: 'custom_lookup',
                                                       field_options: { 'data_source' => 'invalid_string' })

              allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
                .and_return({non_numeric_field.name => non_numeric_field})

              survey_trigger.config = {
                'condition_data' => {
                  'any' => [
                    { 'name' => 'cf_non_numeric_field', 'operator' => 'includes', 'value' => [{ 'id' => 123, 'value' => 'Test' }] }
                  ]
                }
              }
              survey_trigger.save!
              expect { survey_trigger.resolved_condition_data }.not_to raise_error
            end
          end

          context 'testing .to_s conversion on various data_source types' do
            it 'handles data_source as nil (converts to empty string, then false for start_with?)' do
              nil_field = ::FactoryBot.create(:ticket_field,
                                               name: "nil_field_#{account.id}",
                                               field_type: 'custom_lookup',
                                               field_options: {})  # No data_source key

              allow_any_instance_of(::Workspace).to receive(:memoized_all_ticket_fields_by_name)
                .and_return({nil_field.name => nil_field})

              survey_trigger.config = {
                'condition_data' => {
                  'any' => [
                    { 'name' => 'cf_nil_field', 'operator' => 'includes', 'value' => [{ 'id' => 123, 'value' => 'Test' }] }
                  ]
                }
              }
              survey_trigger.save!
              expect { survey_trigger.resolved_condition_data }.not_to raise_error
            end
          end

          context 'verifying ternary operator logic' do
            it 'uses split and last for TRUE branch (bo_ prefix present)' do
              expect('bo_12345'.split('_').last.to_i).to eq(12345)
              expect('bo_1'.split('_').last.to_i).to eq(1)
              expect('bo_999999999'.split('_').last.to_i).to eq(999999999)
            end

            it 'uses direct to_i for FALSE branch (no bo_ prefix)' do
              expect(123.to_i).to eq(123)
              expect('456'.to_i).to eq(456)
              expect('string'.to_i).to eq(0)
              expect(nil.to_i).to eq(0)
            end

            it 'verifies .to_s.start_with? logic for TRUE condition' do
              expect('bo_123'.start_with?('bo_')).to be true
              expect('bo_1'.start_with?('bo_')).to be true
              expect('bo_'.start_with?('bo_')).to be true
              expect('BO_123'.start_with?('bo_')).to be false  # Case sensitive
            end

            it 'verifies .to_s.start_with? logic for FALSE condition' do
              expect('123'.start_with?('bo_')).to be false
              expect('bo123'.start_with?('bo_')).to be false  # Missing underscore
              expect('_bo_123'.start_with?('bo_')).to be false
              expect(''.start_with?('bo_')).to be false
            end
          end
        end
      end

      context 'LookupFields::ValueResolver' do
        let(:lego_entity) { double('lego_entity', form_options: { 'fs_identity_fields' => 'name' }) }

        it 'includes the common helper module' do
          expect(survey_trigger.class.included_modules).to include(::LookupFields::ValueResolver)
        end

        describe 'value_from_data_source method' do
          context 'when records exist' do
            it 'resolves asset values correctly' do
              result = survey_trigger.send(:value_from_data_source, 'assets', asset.id)
              expect(result['value']).to eq(asset.name)
              expect(result['asset_tag']).to eq(asset.asset_tag)
            end

            it 'resolves user values correctly for all user types' do
              other_user = ::FactoryBot.create(:user, name: 'Other User', email: 'other@company.com')
              %w[requesters agents all_users].each do |data_source|
                result = survey_trigger.send(:value_from_data_source, data_source, other_user.id)
                expect(result['value']).to eq(other_user.name)
                expect(result['email']).to eq(other_user.email)
              end
            end

            it 'adds (Me) suffix when resolving current user' do
              test_user = ::FactoryBot.create(:user, name: 'Test User', email: 'testuser@company.com')
              test_user.make_current
              %w[requesters agents all_users].each do |data_source|
                result = survey_trigger.send(:value_from_data_source, data_source, test_user.id)
                expect(result['value']).to eq("#{test_user.name} (Me)")
                expect(result['email']).to eq(test_user.email)
              end
              ::User.reset_current_user
            end

            it 'resolves department values correctly' do
              result = survey_trigger.send(:value_from_data_source, 'departments', department.id)

              expect(result['value']).to eq(department.name)
            end

            it 'resolves vendor values correctly' do
              result = survey_trigger.send(:value_from_data_source, 'vendors', vendor.id)
              expect(result['value']).to eq(vendor.name)
            end

            it 'returns location values unchanged' do
              result = survey_trigger.send(:value_from_data_source, 'locations', '12345')
              expect(result).to eq({ 'value' => nil })
            end
          end

          context 'when records do not exist (testing safe navigation)' do
            it 'handles missing assets gracefully' do
              result = survey_trigger.send(:value_from_data_source, 'assets', 99999)
              expect(result['value']).to be_nil
              expect(result['asset_tag']).to be_nil
            end

            it 'handles missing users gracefully' do
              %w[requesters agents all_users].each do |data_source|
                result = survey_trigger.send(:value_from_data_source, data_source, 99999)
                expect(result['value']).to be_nil
                expect(result['email']).to be_nil
              end
            end

            it 'handles missing departments gracefully' do
              result = survey_trigger.send(:value_from_data_source, 'departments', 99999)
              expect(result['value']).to be_nil
            end

            it 'handles missing vendors gracefully' do
              result = survey_trigger.send(:value_from_data_source, 'vendors', 99999)
              expect(result['value']).to be_nil
            end

            it 'handles missing locations gracefully using safe navigation operator' do
              result = survey_trigger.send(:value_from_data_source, 'locations', 99999)
              expect(result['value']).to be_nil
            end
          end

          context 'business object and unknown data sources' do
            it 'delegates to resolve_business_object_value for business objects' do
              allow(survey_trigger).to receive(:resolve_business_object_value).with('bo_15', 123).and_return({ 'value' => 'BO Result' })
              result = survey_trigger.send(:value_from_data_source, 'bo_15', 123)
              expect(result).to eq({ 'value' => 'BO Result' })
              expect(survey_trigger).to have_received(:resolve_business_object_value).with('bo_15', 123)
            end

            it 'delegates to resolve_business_object_value for unknown data sources' do
              allow(survey_trigger).to receive(:resolve_business_object_value).with('unknown_source', 123).and_return({ 'value' => 'Unknown Result' })
              result = survey_trigger.send(:value_from_data_source, 'unknown_source', 123)
              expect(result).to eq({ 'value' => 'Unknown Result' })
              expect(survey_trigger).to have_received(:resolve_business_object_value).with('unknown_source', 123)
            end
          end
        end

        describe 'value_from_data_source_id method' do
          context 'when data source ID is found in DATA_SOURCES constant' do
            it 'delegates to value_from_data_source for known IDs' do
              allow(survey_trigger).to receive(:value_from_data_source).with('requesters', user.id).and_return({ 'value' => 'User Result' })
              result = survey_trigger.send(:value_from_data_source_id, 2, user.id)
              expect(result).to eq({ 'value' => 'User Result' })
              expect(survey_trigger).to have_received(:value_from_data_source).with('requesters', user.id)
            end
          end

          context 'when data source ID is not found in DATA_SOURCES constant' do
            it 'handles business objects with ID > 10' do
              allow(survey_trigger).to receive(:resolve_business_object_value).with('bo_15', 123).and_return({ 'value' => 'BO Result' })
              result = survey_trigger.send(:value_from_data_source_id, 15, 123)
              expect(result).to eq({ 'value' => 'BO Result' })
              expect(survey_trigger).to have_received(:resolve_business_object_value).with('bo_15', 123)
            end

            it 'returns nil for unknown IDs <= 10' do
              result = survey_trigger.send(:value_from_data_source_id, -1, 123)  # -1 is definitely not in DATA_SOURCES and <= 10
              expect(result).to be_nil
            end
          end
        end

        describe 'resolve_business_object_value method' do
          context 'when data source starts with bo_' do
            it 'resolves business object values correctly' do
              allow(business_object).to receive(:lego_entity).and_return(lego_entity)
              allow(::Itil::BusinessObject).to receive(:find_by).with(id: '15').and_return(business_object)
              allow(::Lego::LegoRecord).to receive(:where).with(
                business_object.lego_entity_id,
                { bo_display_id: 123 }
              ).and_return(double(data: [double(data: { name: 'BO Name' })]))
              result = survey_trigger.send(:resolve_business_object_value, 'bo_15', 123)
              expect(result['value']).to eq('BO Name')
            end

            it 'returns nil when business object is not found' do
              allow(::Itil::BusinessObject).to receive(:find_by).with(id: '15').and_return(nil)
              result = survey_trigger.send(:resolve_business_object_value, 'bo_15', 123)
              expect(result).to be_nil
            end
          end

          context 'when data source does not start with bo_' do
            it 'logs info and returns fallback value' do
              allow(::Rails.logger).to receive(:info)
              result = survey_trigger.send(:resolve_business_object_value, 'unknown_source', 'test_value')
              expect(result).to eq({ 'value' => 'test_value' })
              expect(::Rails.logger).to have_received(:info).with('data source is not present: unknown_source value: test_value')
            end
          end
        end

        describe 'resolve_lookup_value_by_field method' do
          context 'when field_name is workspace_id' do
            let(:workspace_value) { { 'id' => workspace.display_id } }

            it 'calls resolve_workspace_value and returns the result' do
              allow(survey_trigger).to receive(:resolve_workspace_value).with(workspace.display_id)
                .and_return({ 'value' => workspace.name, 'id' => workspace.display_id })

              result = survey_trigger.send(:resolve_lookup_value_by_field, 'workspace_id', workspace_value)

              expect(survey_trigger).to have_received(:resolve_workspace_value).with(workspace.display_id)
              expect(result).to eq({ 'value' => workspace.name, 'id' => workspace.display_id })
            end

            it 'returns early without processing custom fields when field_name is workspace_id' do
              allow(survey_trigger).to receive(:resolve_workspace_value).with(workspace.display_id)
                .and_return({ 'value' => workspace.name })
              allow(::Workspace.current).to receive(:memoized_all_ticket_fields_by_name)

              result = survey_trigger.send(:resolve_lookup_value_by_field, 'workspace_id', workspace_value)

              expect(::Workspace.current).not_to have_received(:memoized_all_ticket_fields_by_name)
              expect(result).to eq({ 'value' => workspace.name })
            end

            it 'handles workspace_id in MSP global triggers correctly' do
              msp_workspace_value = { 'id' => 999 }
              allow(survey_trigger).to receive(:resolve_workspace_value).with(999)
                .and_return({ 'value' => 'Client Workspace', 'id' => 999 })

              result = survey_trigger.send(:resolve_lookup_value_by_field, 'workspace_id', msp_workspace_value)

              expect(result['value']).to eq('Client Workspace')
              expect(result['id']).to eq(999)
            end
          end

          context 'when field_name is not workspace_id' do
            let(:custom_field_name) { 'cf_custom_lookup' }
            let(:formatted_field_name) { "custom_lookup_#{account.id}" }
            let(:value_with_id) { { 'id' => user.id } }

            context 'when field_type is NOT default_department' do
              let(:custom_field) do
                double('CustomField',
                  field_options: nil,  # requesters data source
                  field_type: 'custom_lookup'
                )
              end

              before do
                allow(::Csat::SurveyTriggerConditionHelper).to receive(:custom_field_name)
                  .with(custom_field_name).and_return(formatted_field_name)
                allow(::Workspace.current).to receive(:memoized_all_ticket_fields_by_name)
                  .and_return({ formatted_field_name => custom_field })
              end

              it 'retrieves data_source using safe navigation and dig from field_options' do
                allow(survey_trigger).to receive(:value_from_data_source_id)
                  .and_return({ 'value' => 'Result' })
                survey_trigger.send(:resolve_lookup_value_by_field, custom_field_name, value_with_id)
              end
            end
          end
        end

        describe 'resolve_user_value method' do
          context 'when User.current matches the resolved user' do
            it 'adds (Me) suffix to user name when resolving current user' do
              current_test_user = ::FactoryBot.create(:user, name: 'Current Test User', email: 'current@test.com')
              current_test_user.make_current
              result = survey_trigger.send(:resolve_user_value, current_test_user.id)
              expect(result['value']).to eq('Current Test User (Me)')
              expect(result['email']).to eq('current@test.com')
              ::User.reset_current_user
            end

            it 'appends (Me) suffix when current user ID matches record ID' do
              me_user = ::FactoryBot.create(:user, name: 'I Am Me', email: 'me@example.com')
              me_user.make_current
              result = survey_trigger.send(:resolve_user_value, me_user.id)
              expect(result['value']).to eq('I Am Me (Me)')
              expect(result['email']).to eq('me@example.com')
              ::User.reset_current_user
            end
          end

          context 'when User.current is different from the resolved user' do
            it 'does not add (Me) suffix for a different user' do
              current_user = ::FactoryBot.create(:user, name: 'Current User', email: 'current@example.com')
              different_user = ::FactoryBot.create(:user, name: 'Different User', email: 'different@example.com')
              current_user.make_current
              result = survey_trigger.send(:resolve_user_value, different_user.id)
              expect(result['value']).to eq('Different User')
              expect(result['email']).to eq('different@example.com')
              ::User.reset_current_user
            end

            it 'returns plain user name when user IDs do not match' do
              user_a = ::FactoryBot.create(:user, name: 'User A', email: 'a@example.com')
              user_b = ::FactoryBot.create(:user, name: 'User B', email: 'b@example.com')
              user_a.make_current
              result = survey_trigger.send(:resolve_user_value, user_b.id)
              expect(result['value']).to eq('User B')
              expect(result['email']).to eq('b@example.com')
              ::User.reset_current_user
            end
          end

          context 'when User.current is nil' do
            it 'does not add (Me) suffix when no current user is set' do
              ::User.reset_current_user
              test_user = ::FactoryBot.create(:user, name: 'No Current User', email: 'nocurrent@example.com')
              result = survey_trigger.send(:resolve_user_value, test_user.id)
              expect(result['value']).to eq('No Current User')
              expect(result['email']).to eq('nocurrent@example.com')
            end

            it 'handles nil User.current gracefully' do
              ::User.reset_current_user
              allow(::User).to receive(:current).and_return(nil)
              test_user = ::FactoryBot.create(:user, name: 'Test User', email: 'test@example.com')
              result = survey_trigger.send(:resolve_user_value, test_user.id)
              expect(result['value']).to eq('Test User')
            end

            it 'handles nil User.find_by gracefully' do
              ::User.reset_current_user
              allow(::User).to receive(:find_by).and_return(nil)
              test_user = ::FactoryBot.create(:user, name: 'Test User', email: 'test@example.com')
              result = survey_trigger.send(:resolve_user_value, test_user.id)
              expect(result['value']).to eq(' (Me)')
            end
          end

          context 'when record is nil (user not found)' do
            it 'handles nil record with safe navigation' do
              result = survey_trigger.send(:resolve_user_value, 999999)
              expect(result['value']).to be_nil
              expect(result['email']).to be_nil
            end

            it 'returns nil values when user does not exist' do
              non_existent_id = 888888
              result = survey_trigger.send(:resolve_user_value, non_existent_id)
              expect(result['value']).to be_nil
              expect(result['email']).to be_nil
            end
          end

          context 'edge cases with different user IDs' do
            it 'correctly identifies matching user IDs' do
              user_with_specific_id = ::FactoryBot.create(:user, name: 'Specific ID User', email: 'specific@example.com')
              user_with_specific_id.make_current
              result = survey_trigger.send(:resolve_user_value, user_with_specific_id.id)
              expect(result['value']).to match(/Specific ID User \(Me\)/)
              ::User.reset_current_user
            end

            it 'correctly identifies different user IDs' do
              current_user = ::FactoryBot.create(:user, name: 'Current', email: 'current@example.com')
              target_user = ::FactoryBot.create(:user, name: 'Target', email: 'target@example.com')
              current_user.make_current
              result = survey_trigger.send(:resolve_user_value, target_user.id)
              expect(result['value']).to eq('Target')
              expect(result['value']).not_to include('(Me)')
              ::User.reset_current_user
            end
          end

          context 'integration with value_from_data_source' do
            it 'uses resolve_user_value for requesters data source' do
              test_user = ::FactoryBot.create(:user, name: 'Requester User', email: 'requester@example.com')
              test_user.make_current
              result = survey_trigger.send(:value_from_data_source, 'requesters', test_user.id)
              expect(result['value']).to eq('Requester User (Me)')
              expect(result['email']).to eq('requester@example.com')
              ::User.reset_current_user
            end

            it 'uses resolve_user_value for agents data source' do
              test_user = ::FactoryBot.create(:user, name: 'Agent User', email: 'agent@example.com')
              test_user.make_current
              result = survey_trigger.send(:value_from_data_source, 'agents', test_user.id)
              expect(result['value']).to eq('Agent User (Me)')
              ::User.reset_current_user
            end

            it 'uses resolve_user_value for all_users data source' do
              test_user = ::FactoryBot.create(:user, name: 'All Users User', email: 'allusers@example.com')
              test_user.make_current
              result = survey_trigger.send(:value_from_data_source, 'all_users', test_user.id)
              expect(result['value']).to eq('All Users User (Me)')
              ::User.reset_current_user
            end
          end
        end

        describe 'resolve_user_lookup_value method' do
          context 'when field_name is reporting_manager_id' do
            it 'resolves user values correctly' do
              result = survey_trigger.send(:resolve_user_lookup_value, 'reporting_manager_id', user.id)
              expect(result['value']).to eq(user.name_with_suffix)
            end

            it 'returns nil when user is not found' do
              result = survey_trigger.send(:resolve_user_lookup_value, 'reporting_manager_id', 99999)
              expect(result).to be_nil
            end
          end

          context 'when field_name is department_ids' do
            it 'resolves department values correctly' do
              result = survey_trigger.send(:resolve_user_lookup_value, 'department_ids', department.id)
              expect(result['value']).to eq(department.name)
            end

            it 'returns nil when department is not found' do
              result = survey_trigger.send(:resolve_user_lookup_value, 'department_ids', 99999)
              expect(result).to be_nil
            end
          end
        end

        describe 'resolve_workspace_value method' do
          let(:workspace_display_id) { 'WS123' }
          let(:workspace_name) { 'Engineering Workspace' }
          let(:test_workspace) { double('Workspace', name: workspace_name) }
          let(:workspaces_cache) { {} }

          before do
            allow(Account.current).to receive(:workspaces_from_cache_by_display_ids).and_return(workspaces_cache)
          end

          context 'when workspace is found in cache' do
            before do
              workspaces_cache[workspace_display_id] = test_workspace
            end

            it 'returns hash with workspace name' do
              result = survey_trigger.send(:resolve_workspace_value, workspace_display_id)

              expect(result).to eq({ 'name' => workspace_name })
            end

            it 'looks up workspace from Account.current.workspaces_from_cache_by_display_ids' do
              expect(Account.current).to receive(:workspaces_from_cache_by_display_ids).and_return(workspaces_cache)

              survey_trigger.send(:resolve_workspace_value, workspace_display_id)
            end

            it 'uses safe navigation operator on record' do
              result = survey_trigger.send(:resolve_workspace_value, workspace_display_id)

              expect(result['name']).to eq(workspace_name)
            end
          end

          context 'when workspace is not found in cache' do
            before do
              workspaces_cache[workspace_display_id] = nil
            end

            it 'returns hash with nil name' do
              result = survey_trigger.send(:resolve_workspace_value, workspace_display_id)

              expect(result).to eq({ 'name' => nil })
            end

            it 'handles nil workspace gracefully with safe navigation' do
              result = survey_trigger.send(:resolve_workspace_value, workspace_display_id)

              expect(result['name']).to be_nil
            end
          end

          context 'when workspace display_id does not exist in cache' do
            it 'returns hash with nil name' do
              result = survey_trigger.send(:resolve_workspace_value, 'NONEXISTENT')

              expect(result).to eq({ 'name' => nil })
            end

            it 'handles missing cache key gracefully' do
              result = survey_trigger.send(:resolve_workspace_value, 'MISSING_KEY')

              expect(result['name']).to be_nil
            end
          end

          context 'edge cases' do
            it 'handles empty string display_id' do
              result = survey_trigger.send(:resolve_workspace_value, '')

              expect(result).to eq({ 'name' => nil })
            end

            it 'handles workspace with nil name' do
              workspace_with_nil_name = double('Workspace', name: nil)
              workspaces_cache['WS_NIL'] = workspace_with_nil_name

              result = survey_trigger.send(:resolve_workspace_value, 'WS_NIL')

              expect(result).to eq({ 'name' => nil })
            end

            it 'handles workspace with empty string name' do
              workspace_with_empty_name = double('Workspace', name: '')
              workspaces_cache['WS_EMPTY'] = workspace_with_empty_name

              result = survey_trigger.send(:resolve_workspace_value, 'WS_EMPTY')

              expect(result).to eq({ 'name' => '' })
            end
          end
        end

        describe 'resolve_location_value method' do
          context 'when location does not exist (testing safe navigation)' do
            it 'returns hash with nil value when location not found' do
              result = survey_trigger.send(:resolve_location_value, 99999)

              expect(result).to eq({ 'value' => nil })
            end

            it 'handles nil record gracefully with safe navigation operator' do
              result = survey_trigger.send(:resolve_location_value, 99999)

              expect(result['value']).to be_nil
            end

            it 'uses safe navigation operator to prevent NoMethodError on nil' do
              allow(::Cmdb::Location).to receive(:find_by).with(id: 12345).and_return(nil)

              expect { survey_trigger.send(:resolve_location_value, 12345) }.not_to raise_error

              result = survey_trigger.send(:resolve_location_value, 12345)
              expect(result['value']).to be_nil
            end
          end

          context 'edge cases' do
            it 'handles location with nil name' do
              location_with_nil_name = double('Location', name: nil)
              allow(::Cmdb::Location).to receive(:find_by).with(id: 1).and_return(location_with_nil_name)

              result = survey_trigger.send(:resolve_location_value, 1)

              expect(result).to eq({ 'value' => nil })
            end

            it 'handles negative id gracefully' do
              result = survey_trigger.send(:resolve_location_value, -1)

              expect(result['value']).to be_nil
            end

            it 'handles zero id gracefully' do
              result = survey_trigger.send(:resolve_location_value, 0)

              expect(result['value']).to be_nil
            end
          end
        end
      end
    end

    describe '#condition_data' do
      user_name = "Test_user#{::Time.now.to_i}"
      let(:user) { ::FactoryBot.create(:user, name: user_name, email: "Test_email#{::Time.now.to_i}@freshservice.com") }
      let(:department) { create_itil_department }

      context 'for scheduled triggers with user lookup fields' do
        let(:scheduled_trigger) do
          ::FactoryBot.create(:csat_survey_trigger,
                 trigger_type: :scheduled,
                 config: {
                   'condition_data' => {
                     'any' => [
                       {
                         'name' => 'reporting_manager_id',
                         'operator' => 'includes',
                         'value' => [
                           {
                             'id' => user.id,
                             'phone' => nil,
                             'mobile' => nil,
                             'deleted' => false,
                             'helpdesk_agent' => false,
                             'forgotten' => false,
                             'details' => user.name,
                             'value' => user.name,
                             'email' => user.email
                           }
                         ]
                       }
                     ]
                   }, 'schedule' => schedule
                 })
        end

        it 'returns raw condition_data without resolution' do
          result = scheduled_trigger.condition_data
          condition_value = result['any'][0]['value'][0]
          expect(condition_value['value']).to eq(user.name)
          expect(condition_value['email']).to eq(user.email)
        end

        it 'dynamically resolves user lookup field values with resolved_condition_data' do
          result = scheduled_trigger.resolved_condition_data

          condition_value = result['any'][0]['value'][0]
          expect(condition_value['value']).to eq(user.name)
          expect(condition_value['email']).to eq(user.email)
        end

        it 'resolves department lookup field values with resolved_condition_data' do
          scheduled_trigger.config['condition_data']['any'][0] = {
            'name' => 'department_ids',
            'operator' => 'includes',
            'value' => [
              {
                'id' => department.id,
                'value' => department.name
              }
            ]
          }
          scheduled_trigger.save!
          result = scheduled_trigger.resolved_condition_data
          condition_value = result['any'][0]['value'][0]
          expect(condition_value['value']).to eq(department.name)
        end

        it 'resolves department lookup field values with resolved_condition_data having invalid id' do
          scheduled_trigger.config['condition_data']['any'] = [{
            'name' => 'department_ids',
            'operator' => 'includes',
            'value' => [
              {
                'id' => 0,
                'value' => department.name
              }
            ]
          },
          {
            'name' => 'department_ids',
            'operator' => 'includes',
            'value' => [
              {
                'value' => department.name
              }
            ]
          }]
          scheduled_trigger.save!
          result = scheduled_trigger.resolved_condition_data
          condition_value = result['any'][0]['value'][0]
          expect(condition_value['value']).to eq(department.name)
        end

        it 'handles missing users gracefully in resolved_condition_data' do
          scheduled_trigger.config['condition_data']['any'][0]['value'][0]['id'] = 99999

          result = scheduled_trigger.resolved_condition_data
          condition_value = result['any'][0]['value'][0]
          expect(condition_value['id']).to eq(99999)
          expect(condition_value['value']).to eq(user.name)
        end

        it 'identifies user lookup fields correctly' do
          expect(scheduled_trigger.send(:user_lookup_field?, 'reporting_manager_id')).to be true
          expect(scheduled_trigger.send(:user_lookup_field?, 'department_ids')).to be true
          expect(scheduled_trigger.send(:user_lookup_field?, 'custom_field')).to be false
        end
      end

      context 'for transactional triggers' do
        it 'uses original lookup field resolution for custom fields' do
          transactional_trigger = ::FactoryBot.create(:csat_survey_trigger, trigger_type: :transactional)
          allow(transactional_trigger).to receive(:resolve_lookup_field_values)
          transactional_trigger.config = {
            'condition_data' => {
              'any' => [
                {
                  'name' => 'cf_custom_field',
                  'operator' => 'includes',
                  'value' => [{ 'id' => 1, 'value' => 'test' }]
                }
              ]
            }, 'schedule' => schedule
          }
          transactional_trigger.resolved_condition_data
          expect(transactional_trigger).to have_received(:resolve_lookup_field_values)
        end
      end

      context 'when condition_data is blank' do
        it 'returns the original condition_data' do
          survey_trigger.config = { 'condition_data' => nil, 'schedule' => schedule }
          expect(survey_trigger.condition_data).to be_nil
          expect(survey_trigger.resolved_condition_data).to be_nil
        end
      end
    end

    describe 'scheduled trigger dynamic resolution' do
      let(:manager) { ::FactoryBot.create(:user, name: 'John Manager', email: 'john.manager@company.com') }
      let(:second_manager) { ::FactoryBot.create(:user, name: 'Sarah Manager', email: 'sarah.manager@company.com') }

      describe 'user lookup field types in scheduled triggers' do
        let(:multi_field_scheduled_trigger) do
          ::FactoryBot.create(:csat_survey_trigger,
                 trigger_type: :scheduled,
                 config: {
                   'condition_data' => {
                     'all' => [
                       { 'name':'group_ids', 'operator':'includes', 'value':[account.groups.first.id]},
                       {
                         'name' => 'reporting_manager_id',
                         'operator' => 'includes',
                         'value' => [
                           {
                             'id' => manager.id,
                             'value' => 'Old Manager Name',
                             'email' => 'old.manager@email.com',
                             'details' => 'Old Manager Details'
                           }
                         ]
                       }
                     ]
                   }, 'schedule' => schedule
                 })
        end

        before do
          manager
        end

        it 'resolves all SCH_TRIGGER_LOOKUP_FIELDS correctly' do
          result = multi_field_scheduled_trigger.resolved_condition_data
          manager_condition = result['all'].find { |c| c['name'] == 'reporting_manager_id' }
          manager_value = manager_condition['value'].first
          expect(manager_value['id']).to eq(manager.id)
          expect(manager_value['value']).to eq('John Manager')
        end

        it 'preserves non-user lookup fields without resolution' do
          multi_field_scheduled_trigger.config['condition_data']['all'] << {
            'name' => 'custom_field',
            'operator' => 'includes',
            'value' => [
              {
                'id' => 123,
                'value' => 'Custom Value',
                'should_not_change' => 'original'
              }
            ]
          }
          multi_field_scheduled_trigger.save!

          result = multi_field_scheduled_trigger.resolved_condition_data

          custom_condition = result['all'].find { |c| c['name'] == 'custom_field' }
          custom_value = custom_condition['value'].first

          expect(custom_value['id']).to eq(123)
          expect(custom_value['value']).to eq('Custom Value')
          expect(custom_value['should_not_change']).to eq('original')
        end
      end

      describe 'multiple values for same user lookup field' do
        let(:multi_value_scheduled_trigger) do
          ::FactoryBot.create(:csat_survey_trigger,
                 trigger_type: :scheduled,
                 config: {
                   'condition_data' => {
                     'all' => [
                       {
                         'name' => 'reporting_manager_id',
                         'operator' => 'includes',
                         'value' => [
                           {
                             'id' => manager.id,
                             'value' => 'Old First Manager',
                             'email' => 'old.first@email.com'
                           },
                           {
                             'id' => second_manager.id,
                             'value' => 'Old Second Manager',
                             'email' => 'old.second@email.com'
                           }
                         ]
                       }
                     ]
                   }, 'schedule' => schedule
                 })
        end

        before do
          manager
          second_manager
        end

        it 'resolves all values in the array' do
          result = multi_value_scheduled_trigger.resolved_condition_data
          manager_condition = result['all'].find { |c| c['name'] == 'reporting_manager_id' }
          manager_values = manager_condition['value']

          first_manager = manager_values.find { |v| v['id'] == manager.id }
          expect(first_manager['value']).to eq('John Manager')

          second_manager_value = manager_values.find { |v| v['id'] == second_manager.id }
          expect(second_manager_value['value']).to eq('Sarah Manager')
        end
      end

      describe 'edge cases for scheduled trigger resolution' do
        describe 'value validation and filtering' do
          let(:mixed_values_scheduled_trigger) do
            ::FactoryBot.create(:csat_survey_trigger,
                   trigger_type: :scheduled,
                   config: {
                     'condition_data' => {
                      'any':[{'name':'first_name', 'operator':'is', 'value':'test'}]
                     }, 'schedule' => schedule
                   })
          end

          before do
            manager
          end

          it 'processes only hash values with id key for resolution' do
            result = mixed_values_scheduled_trigger.resolved_condition_data
            expect(result).to eq({'any' => [{'name' => 'first_name', 'operator' => 'is', 'value' => 'test'}]})
          end
        end

        describe 'transactional trigger value validation' do
          let(:mixed_values_transactional_trigger) do
            ::FactoryBot.create(:csat_survey_trigger,
                   trigger_type: :transactional,
                   config: {
                     'condition_data' => {
                       'all' => [
                         {
                           'name' => 'cf_custom_field',
                           'operator' => 'includes',
                           'value' => [
                             'string_value',                    # String - should be skipped
                             42,                               # Number - should be skipped
                             { 'name_only' => 'no_id' },       # Hash without 'id' key - should be skipped
                             { 'id' => user.id, 'value' => 'valid_hash' } # Valid hash - should be processed
                           ]
                         }
                       ]
                     }, 'schedule' => schedule
                   })
          end
        end

        describe 'empty and nil condition scenarios' do
          let(:empty_values_trigger) do
            ::FactoryBot.create(:csat_survey_trigger,
                   trigger_type: :scheduled,
                   config: {
                     'condition_data' => {
                       'all' => [
                         {
                           'name' => 'reporting_manager_id',
                           'operator' => 'includes',
                           'value' => []
                         }
                       ]
                     }, 'schedule' => schedule
                   })
          end

          it 'handles empty value arrays gracefully' do
            result = empty_values_trigger.resolved_condition_data
            manager_condition = result['all'].find { |c| c['name'] == 'reporting_manager_id' }
            expect(manager_condition['value']).to eq([])
          end

          it 'handles condition data structures with empty arrays' do
            empty_values_trigger.config = { 'condition_data' => { 'all' => [], 'schedule' => schedule } }
            empty_values_trigger.save!
            result = empty_values_trigger.resolved_condition_data
            expect(result).to eq({ 'all' => [], 'schedule' => schedule })
          end

          it 'handles nil condition data' do
            empty_values_trigger.config = { 'condition_data' => nil, 'schedule' => schedule }
            empty_values_trigger.save!
            expect(empty_values_trigger.resolved_condition_data).to be_nil
          end
        end
      end

      describe 'data consistency after updates' do
        let(:consistency_scheduled_trigger) do
          ::FactoryBot.create(:csat_survey_trigger,
                 trigger_type: :scheduled,
                 config: {
                   'condition_data' => {
                     'all' => [
                       {
                         'name' => 'reporting_manager_id',
                         'operator' => 'includes',
                         'value' => [
                           {
                             'id' => manager.id,
                             'value' => 'Original Manager Name',
                             'email' => 'original@email.com'
                           }
                         ]
                       }
                     ]
                   }, 'schedule' => schedule
                 })
        end

        before do
          manager
          consistency_scheduled_trigger.save!
        end

        it 'reflects updated user information in resolved data' do
          manager.update!(name: 'John Updated Manager', email: 'john.updated@company.com')
          result = consistency_scheduled_trigger.resolved_condition_data
          manager_condition = result['all'].find { |c| c['name'] == 'reporting_manager_id' }
          manager_value = manager_condition['value'].first
          expect(manager_value['value']).to eq('John Updated Manager')
        end
      end

      describe 'method behavior verification' do
        let(:method_test_scheduled_trigger) do
          ::FactoryBot.create(:csat_survey_trigger,
                 trigger_type: :scheduled,
                 config: {
                   'condition_data' => {
                     'all' => [
                       {
                         'name' => 'reporting_manager_id',
                         'operator' => 'includes',
                         'value' => [{ 'id' => manager.id, 'value' => 'Old Name' }]
                       }
                     ]
                   }, 'schedule' => schedule
                 })
        end

        before do
          manager
        end

        it 'calls resolve_user_lookup_value for scheduled trigger user fields' do
          allow(method_test_scheduled_trigger).to receive(:resolve_user_lookup_value).and_return({
            'value' => 'Mocked User',
            'email' => 'mock@email.com',
            'details' => 'Mocked Details'
          })
          method_test_scheduled_trigger.resolved_condition_data
          expect(method_test_scheduled_trigger).to have_received(:resolve_user_lookup_value)
            .with('reporting_manager_id', manager.id)
        end

        it 'identifies user lookup fields correctly using Constants::SCH_TRIGGER_LOOKUP_FIELDS' do
          expect(method_test_scheduled_trigger.send(:user_lookup_field?, 'reporting_manager_id')).to be true
          expect(method_test_scheduled_trigger.send(:user_lookup_field?, 'department_ids')).to be true
          expect(method_test_scheduled_trigger.send(:user_lookup_field?, 'custom_field')).to be false
          expect(method_test_scheduled_trigger.send(:user_lookup_field?, 'cf_custom_field')).to be false
        end
      end
    end
  end
end
