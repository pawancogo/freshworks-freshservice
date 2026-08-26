# frozen_string_literal: true

RSpec.describe ServiceBot::ExperienceHandler::Slack::ModalStateHelper do

  def message(text:)
    {
      action_block:  {
        payload:  {
          message:  text
        }
      }
    }
  end

  describe "#message_text" do
    context 'when message is present' do
      it 'processes mail, http and tel tag to link' do
        expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: message(text: {text: "sfklhreiowls <mailto:ksjklfsjlk@mail.com|ksjklfsjlk@mail.com> ldjkshdyopwjhe <http://gmail.com|gmail.com> sldkjowihwih"})).send(:message_text)).to match(%r/(<a.*?<\/a>)/)
      end
    end

    context 'when message is not present' do
      it "returns nil" do
        expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(params: message(text: nil)).send(:message_text)).to be_falsy
      end
    end
  end
end
