# frozen_string_literal: true
require 'spec_helper'

describe ServiceBot::Slack::DeepLinkUrlHelper do

  context "when tab name selected" do
    it "shows the home tabe url if tab_name is home" do
      result = ServiceBot::Slack::DeepLinkUrlHelper.tab_url('home')
      expect(result).to eql("slack://app?&id=#{SERVICE_BOT_CONFIG[:slack][:app_id]}&tab=home")
    end

    it "shows the message tab url if tab_name is message" do
      result = ServiceBot::Slack::DeepLinkUrlHelper.tab_url('message')
      expect(result).to eql("slack://app?&id=#{SERVICE_BOT_CONFIG[:slack][:app_id]}&tab=message")
    end
  end
end
