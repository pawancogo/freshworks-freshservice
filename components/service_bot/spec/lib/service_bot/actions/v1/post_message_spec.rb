# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::V1::PostMessage do
  def payload
    {channelId: nil, channelType: 'MS_TEAMS', to: @agent.email, message: {content: {type: 'INTERACTIVE'}}, override: {MS_TEAMS: {version: '2.0', type: 'ADAPTIVE CARD', template: {'type': 'AdaptiveCard', 'body': [{'type': 'TextBlock', 'size': 'Medium', 'weight': 'Bolder', 'text': '${title}'}, {'type': 'TextBlock', 'text': '${sub_title}', 'wrap': true}, {'type': 'Input.ChoiceSet', 'style': 'expanded', 'choices': [{'$data': '${choices}', 'title': '${display_text}', 'value': '${value}'}], 'id': 'feedback', 'isRequired': true, 'label': '${label}', 'errorMessage': '${error_message}'}, {'type': 'ActionSet', 'actions': [{'type': 'Action.Submit', 'title': 'Submit', 'associatedInputs': 'auto', 'data': {'action': 'why_i_cant_help_you_feedback', 'account_id': '${account_id}', 'trace_id': '${trace_id}'}}]}], '$schema': 'http://adaptivecards.io/schemas/adaptive-card.json', 'version': '1.3', 'msteams': {'width': 'Full'}}, values: '{\'title\':\'Please tell me why I could not help you.\',\'sub_title\':\'Your feedback will help improve the quality of suggestions.\',\'choices\':[{\'display_text\':\'Responses shown were completely unrelated to the query.\',\'value\':\'irrelevant_intent\'},{\'display_text\':\'Responses shown were related to the query, but not what I am looking for.\',\'value\':\'shown_irrelevant_responses\'}],\'error_message\':\'Please choose an option.\',\'account_id\':1,\'trace_id\':\'9e0f6e21-2b73-47c0-88d6-1b2924223563\',\'label\':\'choices\'}', replyToId: nil}}}
  end
  describe '#call' do
    it 'calls transaction api' do
      @agent.make_current
      stub_request(:post, "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:message_path]}").to_return(body: {}.to_json, status: 200)
      expect(ServiceBot::Actions::V1::PostMessage.new(payload: payload).call).to be_truthy
    end

    context 'when partner migration is enabled' do
      it 'does not call transaction api' do
        @agent.make_current
        allow(Current::PartnerMigration).to receive(:partner_migration_enabled?).and_return(true)
        stub_request(:post, "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:message_path]}")

        post_message = ServiceBot::Actions::V1::PostMessage.new(payload: payload)
        result = post_message.call

        expect(result).to be_nil
        expect(WebMock).not_to have_requested(:post, "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:message_path]}")
      end
    end
  end
end
