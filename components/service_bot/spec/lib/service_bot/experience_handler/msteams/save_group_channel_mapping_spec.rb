# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Msteams::SaveGroupChannelMapping do
  describe '#channel name' do
    context 'when group id is received as string from experience associate group channel api' do
      it 'returns channel name' do
        allow_any_instance_of(ServiceBot::Actions::MsteamsGroups).to receive(:call).and_return(team_group_channels_response)
        expect(described_class.new(params: { action_block: { group_id: "7839834138326565143" } }).send(:channel_name)).to eq("General")
      end
    end

    context 'when channel id is received as integer from collab group channels api' do
      it 'returns channel name' do
        allow_any_instance_of(ServiceBot::Actions::MsteamsGroups).to receive(:call).and_return(team_group_channels_response)
        expect(described_class.new(params: { action_block: { group_id: 7839834138326565143 } }).send(:channel_name)).to eq("General")
      end
    end
  end

  describe '#team name' do
    context 'when group parent id is received as string from experience associate group channel api' do
      it 'returns team name' do
        allow_any_instance_of(ServiceBot::Actions::GroupParents).to receive(:call).and_return(group_parents_response)
        expect(described_class.new(params: { action_block: { group_parent_id: "4801" } }).send(:team_name)).to eq("Quality Assurance")
      end
    end

    context 'when group parent id is received as integer from collab group channels api' do
      it 'returns team name' do
        allow_any_instance_of(ServiceBot::Actions::GroupParents).to receive(:call).and_return(group_parents_response)
        expect(described_class.new(params: { action_block: { group_parent_id: 4801 } }).send(:team_name)).to eq("Quality Assurance")
      end
    end
  end

  def team_group_channels_response
    Faraday::Response.new(status: 200, body: {
      "data": {
        "items":
          [
            {
              "id": "7839834138326565143",
              "realm_channel_id": "19:016fb132824343f8a6cea127de0ad803@thread.tacv2",
              "realm_channel_name": "General",
              "type": "PUBLIC"
            },
            {
              "id": "7839866231326665631",
              "realm_channel_id": "19:5d469faa68ff4d548748f1d16f43b6ad@thread.tacv2",
              "realm_channel_name": "Digital Assets Web",
              "type": "PUBLIC"
            }
          ]
      }
    }
    )
  end

  def group_parents_response
    Faraday::Response.new(status: 200, body: {
      "data": {
        "items":
          [
            {
              "group_parent_id": "4801",
              "realm_team_id": "233415f5-39c4-4360-87a6-823821cb678f",
              "realm_team_name": "Quality Assurance",
              "is_bot_present": true,
            },
            {
              "external_id": "f965522c-9023-4254-83e2-64400ead77e2",
              "name": "Sales and Marketing",
              "realm_team_id": "f965522c-9023-4254-83e2-64400ead77e2",
              "realm_team_name": "Sales and Marketing",
              "is_bot_present": false,
              "is_archived": false
            }
          ]
      }
    })
  end
end
