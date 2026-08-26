# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Message::Default do

  def params(event)
    { event: event, region:"US", request_id:"980a2fea-f58f-424a-8fc1-3f865db2a671", received_at:"1678726160334", channel_type:"MS_TEAMS", client:{ application_id:"3", account_id:"1", channel_id:"7839866231326600920", owner_application_id:"3", organisation_id:"551651349845013311", channel_unique_id:"206ffbd8-29e2-41a4-9a3b-224985ea9640", account_domain:"fs-virtual-agent-testing-1.freshmrr.com"}, app_users:[{ role:1, user_id:7839866231327281755, profile:{ image:"", bot:false, profile_id:7839866231327281396, name:"Surya Davinci", is_bot:false, profile_unique_id:"me@suryadavinci.onmicrosoft.com", external_user_id:"963fde72-bd75-40da-932e-9341306a31a5"}, email:"me@suryadavinci.onmicrosoft.com", external_user_id:"7839866231327281755"}], version:"channel", format:"json", controller:"channel/message", action:"message", message:{ event:"WORKSPACE_APP_CONNECTED", region:"US", request_id:"980a2fea-f58f-424a-8fc1-3f865db2a671", received_at:"1678726160334", channel_type:"MS_TEAMS", client:{ application_id:"3", account_id:"1", channel_id:"7839866231326600920", owner_application_id:"3", organisation_id:"551651349845013311", channel_unique_id:"206ffbd8-29e2-41a4-9a3b-224985ea9640", account_domain:"fs-virtual-agent-testing-1.freshmrr.com"}, app_users:[{ role:1, user_id:7839866231327281755, profile:{ image:"", bot:false, profile_id:7839866231327281396, name:"Surya Davinci", is_bot:false, profile_unique_id:"me@suryadavinci.onmicrosoft.com", external_user_id:"963fde72-bd75-40da-932e-9341306a31a5"}, email:"me@suryadavinci.onmicrosoft.com", external_user_id:"7839866231327281755"}]}}
  end

  context 'when event is USER_APP_CONNECTED' do
    it 'sends message to dm scope' do
      @agent.make_current
      expect(ServiceBot::Message::Default.new(params: params('USER_APP_CONNECTED')).call).to eq(true)
    end
  end

  context 'when event is USER_APP_DISCONNECTED' do
    it 'sends message to dm scope' do
      @agent.make_current
      expect(ServiceBot::Message::Default.new(params: params('USER_APP_DISCONNECTED')).call).to eq(true)
    end
  end

  context 'when event is WORKSPACE_APP_DISCONNECTED' do
    it 'sends messsage to dm scope' do
      @agent.make_current
      expect(ServiceBot::Message::Default.new(params: params('WORKSPACE_APP_DISCONNECTED')).call).to eq(true)
    end
  end
end
