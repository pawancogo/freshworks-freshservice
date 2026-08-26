# frozen_string_literal: true

load Rails.root.join('lib/email_helper.rb')

LibEmailHelper = EmailHelper

require 'spec_helper'

RSpec.describe LibEmailHelper, type: :lib do
  let(:helper_instance) do
    Class.new do
      include LibEmailHelper
    end.new
  end

  before(:each) do
    @account.make_current
  end

  context 'User activation email notifications' do
    it 'includes Freshworks Academy link in agent template for ITSM accounts' do
      allow(@account).to receive(:esm_cloud_type?).and_return(false)

      email_notifications = helper_instance.workspace_notifications
      user_activation_notification = email_notifications.find { |notification| notification[:notification_type] == EmailNotification::USER_ACTIVATION }
      expect(user_activation_notification).to be_present
      expect(user_activation_notification[:agent_template]).to be_present
      expect(user_activation_notification[:agent_template]).to include('Freshworks Academy')
      expect(email_notifications).to be_an(Array)
      expect(email_notifications.size).to eq(7)
    end

    it 'excludes Freshworks Academy link in agent template for ESM accounts' do
      allow(@account).to receive(:esm_cloud_type?).and_return(true)

      email_notifications = helper_instance.workspace_notifications
      user_activation_notification = email_notifications.find { |notification| notification[:notification_type] == EmailNotification::USER_ACTIVATION }
      expect(user_activation_notification).to be_present
      expect(user_activation_notification[:agent_template]).to be_present
      expect(user_activation_notification[:agent_template]).not_to include('Freshworks Academy')
      expect(email_notifications).to be_an(Array)
      expect(email_notifications.size).to eq(7)
    end
  end

  describe '#create_link' do
    let(:link_text) { 'Click here' }
    let(:url) { 'https://example.com/portal' }

    it 'calls link_to with the given link text and url' do
      expect(helper_instance).to receive(:link_to).with(
        link_text,
        url,
        target: '_blank',
        rel: 'noopener noreferrer'
      ).and_return('<a href="https://example.com/portal">Click here</a>')

      helper_instance.create_link(link_text, url)
    end

    it 'delegates to link_to with target _blank for new tab' do
      expect(helper_instance).to receive(:link_to) do |_text, _url, options|
        expect(options[:target]).to eq('_blank')
      end.and_return('')

      helper_instance.create_link(link_text, url)
    end

    it 'delegates to link_to with rel noopener noreferrer for security' do
      expect(helper_instance).to receive(:link_to) do |_text, _url, options|
        expect(options[:rel]).to eq('noopener noreferrer')
      end.and_return('')

      helper_instance.create_link(link_text, url)
    end

    it 'returns the result of link_to' do
      expected_html = '<a href="https://example.com/portal" target="_blank" rel="noopener noreferrer">Click here</a>'
      allow(helper_instance).to receive(:link_to).and_return(expected_html)

      result = helper_instance.create_link(link_text, url)

      expect(result).to eq(expected_html)
    end
  end
end
