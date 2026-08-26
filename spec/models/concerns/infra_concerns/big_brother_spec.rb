# frozen_string_literal: true

require 'spec_helper'

RSpec.describe InfraConcerns::BigBrother, type: :model do
  include UsersHelper

  let(:default_message_uuid) { 'test-message-uuid-12345' }

  before do
    @account = @account
    @current_user = @agent
    @group = Group.new(account: @account, name: Faker::Team.name)
    @message_uuid = default_message_uuid

    @account.make_current
    User.current = @current_user

    allow(EmailNotification).to receive(:disabled?).with(@account).and_return(false)
    allow(RequestStore).to receive(:read).with(:partner_migration).and_return(nil)

    Thread.current[:message_uuid] = @message_uuid
  end

  after(:each) do
    Thread.current[:message_uuid] = nil
  end

  describe '#_bb_record_stats' do
    context 'Happy Scenarios' do
      it 'logs big_brother message with correct UUID' do
        expect(FsLogger).to receive(:big_brother) do |message|
          expect(message).to match(/uid=#{@message_uuid}/)
        end
        @group.save!
      end

      context 'when event_uuid is also present' do
        before do
          @group.event_uuid = 'event-uuid-should-not-be-used'
          @special_uuid = 'thread-uuid-99999'
          Thread.current[:message_uuid] = @special_uuid
        end

        it 'prioritizes Thread.current[:message_uuid]' do
          expect(FsLogger).to receive(:big_brother) do |message|
            expect(message).to match(/uid=#{@special_uuid}/)
          end
          @group.save!
        end
      end

      context 'on existing records' do
        before do
          @group.save!
          @group.reload
        end

        context 'performing update' do
          before do
            @update_uuid = 'update-uuid-67890'
            Thread.current[:message_uuid] = @update_uuid
          end

          it 'logs message with update type (t=u)' do
            expect(FsLogger).to receive(:big_brother) do |message|
              expect(message).to match(/uid=#{@update_uuid}.*t=u/)
            end
            @group.update!(name: 'Updated Group Name')
          end
        end

        context 'performing destroy' do
          before do
            @destroy_uuid = 'destroy-uuid-11111'
            Thread.current[:message_uuid] = @destroy_uuid
          end

          it 'logs message with destroy type (t=d)' do
            expect(FsLogger).to receive(:big_brother) do |message|
              expect(message).to match(/uid=#{@destroy_uuid}.*t=d/)
            end
            @group.destroy!
          end
        end
      end
    end

    context 'Edge Cases' do
      context 'when message_uuid is nil' do
        let(:default_message_uuid) { nil }

        it 'logs with empty uid' do
          expect(FsLogger).to receive(:big_brother) do |message|
            expect(message).to match(/uid=,/)
          end
          @group.save!
        end
      end

      context 'when message_uuid is empty string' do
        let(:default_message_uuid) { '' }

        it 'logs with empty uid' do
          expect(FsLogger).to receive(:big_brother) do |message|
            expect(message).to match(/uid=,/)
          end
          @group.save!
        end
      end

      context 'when account_id is not defined' do
        before do
          @instance = Object.new
          @instance.extend(InfraConcerns::BigBrother)
          allow(@instance).to receive(:defined?).with(:account_id).and_return(false)
        end

        it 'does not log anything' do
          expect(FsLogger).not_to receive(:big_brother)
          expect { @instance.send(:_bb_record_stats) }.not_to raise_error
        end
      end

      context 'when User.current is nil' do
        before do
          User.current = nil
        end

        it 'logs with empty user fields' do
          expect(FsLogger).to receive(:big_brother) do |message|
            expect(message).to match(/u=,cu=,/)
          end
          @group.save!
        end
      end
    end

    context 'Import Flags' do
      context 'when EmailNotification is disabled' do
        before do
          allow(EmailNotification).to receive(:disabled?).with(@account).and_return(true)
        end

        it 'sets the import flag (i=1)' do
          expect(FsLogger).to receive(:big_brother) do |message|
            expect(message).to match(/i=1/)
          end
          @group.save!
        end
      end

      context 'when partner_migration is set' do
        before do
          allow(RequestStore).to receive(:read).with(:partner_migration).and_return(true)
        end

        it 'sets the import flag (i=1)' do
          expect(FsLogger).to receive(:big_brother) do |message|
            expect(message).to match(/i=1/)
          end
          @group.save!
        end
      end
    end
  end
end
