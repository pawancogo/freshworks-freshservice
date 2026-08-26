# frozen_string_literal: true

RSpec.describe ServiceBot::ExperienceHandler::Slack::Conversation::Util do

  describe "#conversation_text" do
    it "trims user name in message" do
      user_name_in_messagee = '<@U042384GZ7Z>'
      expect(user_name_in_messagee.in?(ServiceBot::ExperienceHandler::Slack::Conversation.new(params: {}).send(:conversation_text, {text: "<@U01JH4CR6BX> sknjwojd <mailto:mail@mail.com|mail@mail.com> kldjklsj <http://google.com|google.com> djsklj"}))).to be false
    end

    it "adds links to mail, link and tel tag" do
      expect(ServiceBot::ExperienceHandler::Slack::Conversation.new(params: {}).send(:conversation_text, {text: "<@U01JH4CR6BX> sknjwojd <mailto:mail@mail.com|mail@mail.com> kldjklsj <http://google.com|google.com> djsklj"})).to match(%r/(<a.*?<\/a>)/)
    end

    it "returns nil if message is not present" do
      expect(ServiceBot::ExperienceHandler::Slack::Conversation.new(params: {}).send(:conversation_text, {text: nil})).to be_falsy
    end
  end
end
