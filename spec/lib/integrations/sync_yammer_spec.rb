# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Integrations::SyncYammer do
  setup :activate_authlogic

  before do
    log_in(@agent)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
    application = Integrations::Application.find_by(name: 'yammer')
    @yammer_app = FactoryBot.build(:installed_application,
                                    'application_id' => application.id,
                                    'account_id' => @account.id,
                                    'configs' => {})
    @yammer_app.save(validate: false)
    credentials = {'access_token' => 'test_token'}
    Integrations::UserCredential.add_or_update(@yammer_app, @agent.id, credentials)
    allow_any_instance_of(Account).to receive_message_chain(:yammer_feeds,
                                                            :get_post_id).and_return([double(yammer_feed_id: '1')])
    allow_any_instance_of(Account).to receive_message_chain(:send,
                                                            :find_by).and_return(double(yammer_feed: double(create: 'yammer_sync')))
  end

  describe '#initialize' do
    context 'when yammer app is present' do
      context 'when action is not specified' do
        it 'initializes a new Yammer client' do
          allow_any_instance_of(Account).to receive_message_chain(:yammer_feeds,
                                                                  :get_post_id).and_return([double(yammer_feed_id: '1')])
          allow_any_instance_of(Account).to receive_message_chain(:send,
                                                                  :find_by).and_return(double(yammer_feed: double(create: 'yammer_sync')))
          allow(described_class).to receive(:create_yammer_feed_mapping).and_return({})
          yammer_sync = described_class.new(account_id: @account.id, body: 'body', parent_id: 'p1',
                                            module: 'itil_changes')
          expect(yammer_sync.yamr).to be_a(Yammer::Client)
        end

        it 'initializes a new Yammer client with tree' do
          allow_any_instance_of(Account).to receive_message_chain(:yammer_feeds,
                                                                  :get_post_id).and_return([double(yammer_feed_id: '1')])
          allow_any_instance_of(Account).to receive_message_chain(:send,
                                                                  :find_by).and_return(double(yammer_feed: double(create: 'yammer_sync')))
          allow(described_class).to receive(:create_yammer_feed_mapping).and_return({})
          yammer_sync = described_class.new(account_id: @account.id, body: 'body', parent_id: 'p1',
                                            module: 'itil_changes', tree: 'tree')
          expect(yammer_sync.yamr).to be_a(Yammer::Client)
        end

        it 'initializes a new Yammer client with parent' do
          allow_any_instance_of(Account).to receive_message_chain(:yammer_feeds,
                                                                  :get_post_id).and_return([double(yammer_feed_id: '1')])
          allow_any_instance_of(Account).to receive_message_chain(:send,
                                                                  :find_by).and_return(double(yammer_feed: double(create: 'yammer_sync')))
          allow(described_class).to receive(:create_yammer_feed_mapping).and_return({})
          yammer_sync = described_class.new(account_id: @account.id, body: 'body', parent_id: 'p1',
                                            module: 'itil_changes', parent_body: 'parent')
          expect(yammer_sync.yamr).to be_a(Yammer::Client)
        end
      end

      context 'when action is specified' do
        it 'initializes a new Yammer client' do
          allow_any_instance_of(Account).to receive_message_chain(:yammer_feeds,
                                                                  :get_post_id).and_return([double(yammer_feed_id: '1')])
          allow_any_instance_of(Account).to receive_message_chain(:send,
                                                                  :find_by).and_return(double(yammer_feed: double(create: 'yammer_sync')))
          yammer_sync = described_class.new(account_id: @account.id, body: 'body', parent_id: 'p1',
                                            module: 'itil_changes', action: true)
          expect(yammer_sync.yamr).to be_a(Yammer::Client)
        end

        it 'with message objects in response' do
          allow_any_instance_of(Account).to receive_message_chain(:yammer_feeds, :find_by).and_return(nil)
          allow_any_instance_of(Account).to receive_message_chain(:yammer_feeds,
                                                                  :get_post_id).and_return([double(yammer_feed_id: '1')])
          allow_any_instance_of(Account).to receive_message_chain(:send,
                                                                  :find_by).and_return(double(yammer_feed: double(create: 'yammer_sync')))
          allow_any_instance_of(described_class).to receive(:get_response_from_yammer)
            .and_return(double(body: {messages: [
                                 {created_at: Time.zone.now, id: '1', sender_id: @agent.id,
                                  body: {parsed: 'parsed body'}}, {created_at: Time.zone.now, id: '2', sender_id: @agent.id, body: {parsed: 'parsed body'}}
                               ]}))
          allow_any_instance_of(described_class).to receive(:check_for_mapping).and_return(false)
          allow_any_instance_of(Yammer::Client).to receive(:get_user).and_return(double(body: {contact: {email_addresses: [{address: @agent.email}]}}))
          allow_any_instance_of(Helpdesk::Services::Ticket).to receive(:save_ticket!).and_return(double(id: 't1'))
          yammer_sync = described_class.new(account_id: @account.id, body: 'body', parent_id: 'p1',
                                            module: 'itil_changes', action: true)
          expect(yammer_sync.yamr).to be_a(Yammer::Client)
        end
      end
    end
  end
end
