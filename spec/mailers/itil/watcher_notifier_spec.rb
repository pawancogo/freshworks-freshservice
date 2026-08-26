# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::WatcherNotifier, type: :mailer do
  include ::Itil::ProblemHelper
  include ::Itil::ItilModuleHelper

  def get_notification_type_for_add_watcher
    # case mod.class.name
    # when Itil::Problem
    #   Itil::EmailNotification::PROBLEM_ADDED_AS_WATCHER
    # end
    Itil::EmailNotification::PROBLEM_ADDED_AS_WATCHER
  end

  def get_notification_type_for_remove_watcher
    # case mod.class.name
    # when Itil::Problem
    #   Itil::EmailNotification::PROBLEM_REMOVED_AS_WATCHER
    # end
    Itil::EmailNotification::PROBLEM_REMOVED_AS_WATCHER
  end

  let(:test_problem) { create_problem }

  let(:user) { add_test_agent(@account) }

  let(:watcher) { FactoryBot.build(:watcher, account_id: @account.id, watchable_id: test_problem.id, watchable_type: test_problem.class.name, user_id: user.id) }

  let(:to_emails) { [Faker::Internet.email, Faker::Internet.email] }

  let(:test_note) { create_itil_note({ notable_id: test_problem.id, notable_type: test_problem.class.name, body: Faker::Name.name, user_id: user.id, to_emails: to_emails }) }

  let(:notify_on_status_change) { described_class.notify_on_status_change(test_problem, watcher, Faker::Name.name  ) }

  let(:notify_watcher_on_removal) { described_class.notify_watcher_on_removal(test_problem, watcher.user) }

  let(:notify_new_watcher) { described_class.notify_new_watcher(test_problem, watcher, @agent.name) }

  let(:notify_on_reply) { described_class.notify_on_reply(test_problem, watcher, test_note) }

  it 'should render notify_new_watcher when agent notification is enabled' do
    expect(notify_new_watcher.to).to eq([watcher.user.email])
  end

  it 'should not render notify_new_watcher when agent notification is disabled' do
    allow_any_instance_of(Itil::EmailNotification).to receive(:agent_notification?).and_return(false)
    expect(notify_new_watcher.to).to be_nil
  end

  it 'should render notify_watcher_on_removal when agent notification is enabled' do
    expect(notify_watcher_on_removal.to).to eq([watcher.user.email])
  end

  it 'should not render notify_watcher_on_removal when agent notification is disabled' do
    allow_any_instance_of(Itil::EmailNotification).to receive(:agent_notification?).and_return(false)
    expect(notify_watcher_on_removal.to).to be_nil
  end

  it 'should verify notify_on_status_change notification' do
    expect(notify_on_status_change.subject).to eq("New Activity #{test_problem.encode_display_id} #{test_problem.subject} ")
    expect(notify_on_status_change.to.first).to eq(watcher.user.email)
  end

  it 'should verify notify_on_reply notification' do
    expect(notify_on_reply.subject).to eq("New Activity #{test_problem.encode_display_id} #{test_problem.subject} ")
    expect(notify_on_reply.to.first).to eq(watcher.user.email)
  end

  describe '#unsubscribe_url' do
    let(:notifier)    { described_class.new }
    let(:id)          { 42 }
    let(:module_name) { 'problem' }

    context 'when portal is nil (no argument passed)' do
      it 'uses account.host for the URL host' do
        url = notifier.send(:unsubscribe_url, @account, id, module_name)

        expect(url).to include(@account.host)
      end

      it 'uses account.url_protocol for the URL scheme' do
        url = notifier.send(:unsubscribe_url, @account, id, module_name)

        expect(url).to start_with("#{@account.url_protocol}://")
      end

      it 'encodes module, id and action=unwatch into the data query param' do
        url = notifier.send(:unsubscribe_url, @account, id, module_name)
        data = JSON.parse(CGI.unescape(url.split('data=').last))

        expect(data).to eq('module' => module_name, 'id' => id, 'action' => 'unwatch')
      end
    end

    context 'when portal is present' do
      let(:portal) { double('Portal', host: 'custom-portal.example.com', url_protocol: 'http') }

      it 'uses portal.host instead of account.host' do
        url = notifier.send(:unsubscribe_url, @account, id, module_name, portal)

        expect(url).to include('custom-portal.example.com')
        expect(url).not_to include(@account.host)
      end

      it 'uses portal.url_protocol instead of account.url_protocol' do
        url = notifier.send(:unsubscribe_url, @account, id, module_name, portal)

        expect(url).to start_with('http://')
      end

      it 'does not call account.host or account.url_protocol (safe-navigation short-circuits)' do
        expect(@account).not_to receive(:host)
        expect(@account).not_to receive(:url_protocol)

        notifier.send(:unsubscribe_url, @account, id, module_name, portal)
      end

      it 'still encodes the correct data query param' do
        url = notifier.send(:unsubscribe_url, @account, id, module_name, portal)
        data = JSON.parse(CGI.unescape(url.split('data=').last))

        expect(data).to eq('module' => module_name, 'id' => id, 'action' => 'unwatch')
      end
    end
  end
end
