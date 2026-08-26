# frozen_string_literal: true
require 'spec_helper'
module Csat
  RSpec.describe TransactionalFixtureService, type: :service do
    let(:service) { described_class.new(params: { workspace_id: Workspace.primary_workspace_display_id }).call }

    context 'signup' do
      before(:each) do
        allow_any_instance_of(Portal).to receive(:logo_url_from_cache).and_return('http://something.com/images/logo.svg')
        allow_any_instance_of(Portal).to receive(:favicon_url_from_cache).and_return('http://something.com/images/favicon.ico')
        allow_any_instance_of(SurveyService).to receive(:upload_image).and_return({ success: true })
      end

      it 'should not create trigger when survey is not seeded' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(proxy_obj(status: 400))
        expect(service).to be_nil
      end

      it 'should not create a trigger when the survey state is not changed' do
        proxy_instance = instance_double(Proxy)

        allow(proxy_instance).to receive(:call).and_return(
          proxy_obj(status: 201, body: { 'id': Time.now.to_i }),
          proxy_obj(status: 400)
        )
        allow(Proxy).to receive(:new).and_return(proxy_instance)
        expect(service).to be_nil
      end

      it 'should create a trigger when the survey created and state change' do
        proxy_instance = instance_double(Proxy)
        name = Faker::Name.name
        allow(proxy_instance).to receive(:call).and_return(
          proxy_obj(status: 201, body: { 'id' => Time.now.to_i, 'name' => name, 'workspace_id' => Workspace.primary_workspace_display_id }),
          proxy_obj(status: 202)
        )
        allow(Proxy).to receive(:new).and_return(proxy_instance)
        trigger_count = @account.survey_triggers.count
        service

        expect(@account.survey_triggers.count).to eql(trigger_count + 1)
        survey_trigger = @account.survey_triggers.last
        expect(survey_trigger.active).to be_truthy
        expect(survey_trigger.channels.length).to eq(3)
      end

      it 'should create a trigger when the survey created and state change when portal designer flag is set' do
        allow_any_instance_of(Portal).to receive(:portal_designer?).and_return(true)
        proxy_instance = instance_double(Proxy)
        name = Faker::Name.name
        allow(proxy_instance).to receive(:call).and_return(
          proxy_obj(status: 201, body: { 'id' => Time.now.to_i, 'name' => name, 'workspace_id' => Workspace.primary_workspace_display_id }),
          proxy_obj(status: 202)
        )
        allow(Proxy).to receive(:new).and_return(proxy_instance)
        trigger_count = @account.survey_triggers.count
        service

        expect(@account.survey_triggers.count).to eql(trigger_count + 1)
        survey_trigger = @account.survey_triggers.last
        expect(survey_trigger.active).to be_truthy
        expect(survey_trigger.channels.length).to eq(3)
      end

      it 'should create a trigger when the survey created and state change when portal template params is not set' do
        service = described_class.new(params: { workspace_id: Workspace.primary_workspace_display_id })
        allow(service).to receive(:portal_preferences).and_return(nil)
        proxy_instance = instance_double(Proxy)
        name = Faker::Name.name
        allow(proxy_instance).to receive(:call).and_return(
          proxy_obj(status: 201, body: { 'id' => Time.now.to_i, 'name' => name, 'workspace_id' => Workspace.primary_workspace_display_id }),
          proxy_obj(status: 202)
        )
        allow(Proxy).to receive(:new).and_return(proxy_instance)
        trigger_count = @account.survey_triggers.count
        service.call

        expect(@account.survey_triggers.count).to eql(trigger_count + 1)
        survey_trigger = @account.survey_triggers.last
        expect(survey_trigger.active).to be_truthy
        expect(survey_trigger.channels.length).to eq(3)
      end

      it 'should create a trigger when the survey created and state change when portal designer flag is not set' do
        proxy_instance = instance_double(Proxy)
        name = Faker::Name.name
        allow(proxy_instance).to receive(:call).and_return(
          proxy_obj(status: 201, body: { 'id' => Time.now.to_i, 'name' => name, 'workspace_id' => Workspace.primary_workspace_display_id }),
          proxy_obj(status: 202)
        )
        allow(Proxy).to receive(:new).and_return(proxy_instance)
        trigger_count = @account.survey_triggers.count
        service

        expect(@account.survey_triggers.count).to eql(trigger_count + 1)
        survey_trigger = @account.survey_triggers.last
        expect(survey_trigger.active).to be_truthy
        expect(survey_trigger.channels.length).to eq(3)
      end
    end

    private

    def proxy_obj(status:, body: nil)
      Faraday::Response.new(status: status, body: body)
    end
  end
end
