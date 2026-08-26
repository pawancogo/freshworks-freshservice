# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent do
  include Catalog::ItemHelper
  include WorkspaceTestHelper

  def sr_create_intent_params(options = {})
    {
      product: 'freshservice',
      advice_callback_url: 'https://surya-2021-sep-23.freshgame.com/answer_bot/freddy/slack/intent',
      account_id: '1',
      group_id: '1000001738',
      query_text: 'test',
      query_text_locale: 'en',
      intent_preferences: {
        smalltalk_enabled: true,
        nlu_enabled: true,
        solution_articles_enabled: true,
        solution_articles_include_private: true,
        solution_articles_size: 10,
        service_items_enabled: true,
        service_items_include_private: true,
        service_items_size: 10,
        static_actions_enabled: true,
        static_action_classes: %w[
          fservice_agent_actions
          fservice_requester_actions
        ],
        canned_responses_enabled: false,
        canned_responses_size: nil,
        include_solution_article_description: true,
        include_service_item_description: true
      },
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: '1632490670.001600',
      channel_type: 'chat',
      channel_product: 'slack',
      channel_context: {
        user_email: @agent.email,
        channel_id: 7839866231326568286,
        channel_type: 'SLACK',
        account_id: 26663,
        request_id: '39796dd6-a812-4c4d-a284-99f716cd1fd9',
        portal_id: 1000001738,
        recieved_at: 1632490671197,
        fs_request_id: 'ae0c2daf-ce9b-9163-92d0-b8cf2e0806c6',
        user_id: 1000036334,
        event_type: 'message_received',
        scope: options[:scope] || 'DM',
        group_id: options[:group_id] || nil,
        channel_thread_id: options[:channel_thread_id] || nil,
        dm_thread_id: '1234',
        external_group_id: '5678'
      },
      responses: [
        {
          "intent_type": "create_service_request",
          "nlu_intent": "service_items",
          "intent_meta": {
            "service_item_id": options[:id],
            "status": :INVALID,
            "fields": [
              {
                "name": options[:field1],
                "value": "2001-03-21"
              },
              {
                "name": options[:field3],
                "value": "2001-03-21"
              },
              {
                "name": options[:field2],
                "value": "2001-03-21"
              }
            ]
          }
        }
      ],
      id: 'slack',
      context_switch_message: nil
    }.with_indifferent_access
  end

  describe '#call' do
    before(:each) do
      @workspace = create_workspace(primary: false)
      @workspace.make_current
      @category = create_service_category({workspace_id: @workspace.display_id})
      @agent.make_current
      Account.current.main_portal_from_cache.make_current
    end

    context 'when valid' do
      it 'places a service request and notifies the user and post emoji' do
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(double(call: true))
        item = @account.catalog_items.create({account_id: 1, category_id: @category.id, api_name: "hardware_provisioning::office_desktop", name: "item9", visibility: 2, workspace_id: @workspace.display_id})
        item.fields = [get_field({ type: :custom_date_time, generate_id: :true, required: true, date_only: true }), get_field({ type: :custom_date_time, generate_id: :true, required: true, date_only: true }), get_field({ type: :custom_date_time, generate_id: :true, required: true, date_only: true })]
        item.save!
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
        params = sr_create_intent_params({ id: item.id, field1: item.required_requester_fields.map(&:name)[0], field2: item.required_requester_fields.map(&:name)[1], field3: item.required_requester_fields.map(&:name)[2], scope: 'GROUP'})
        ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent.new(params: params).call
        expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to have_received(:new).with(params: params, emoji_name: 'admission_tickets')
      end

    end

    context 'when document generation flow' do
      it 'places a service request and notifies the user with msg' do
        item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox], item_type: Catalog::ItemConstants::ITEM_TYPE[:document], configs: {auto_gen_document: true}})
        item.fields = [get_field({type: :custom_date_time, generate_id: :true, required: true, date_only: true})]
        item.save!
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
        allow_any_instance_of(ServiceBot::Services::SrPlaceOrder).to receive(:execute).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
        subject = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent.new(params: sr_create_intent_params({ id: item.id, field1: item.required_requester_fields.map(&:name)[0], field2: item.required_requester_fields.map(&:name)[3] }))
        expect(subject.send(:success_msg_description)).to be('integrations.slack_template.document_autogen')
      end

      it 'places a service request and notifies the user with msg' do
        item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox], item_type: Catalog::ItemConstants::ITEM_TYPE[:document], configs: {auto_gen_document: true}})
        item.fields = [get_field({type: :custom_date_time, generate_id: :true, required: true, date_only: true})]
        item.save!
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
        allow_any_instance_of(ServiceBot::Services::SrPlaceOrder).to receive(:execute).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
        subject = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent.new(params: sr_create_intent_params({id: item.id, field1: item.required_requester_fields.map(&:name)[0], field2: item.required_requester_fields.map(&:name)[3]}))
        expect(subject.send(:success_msg_description)).to be('integrations.slack_template.document_autogen')
      end

      it 'places a service request and notifies the user with msg' do
        item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox], item_type: Catalog::ItemConstants::ITEM_TYPE[:document] })
        item.fields = [get_field({type: :custom_date_time, generate_id: :true, required: true, date_only: true})]
        item.save!
        allow_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid?).and_return(true)
        allow_any_instance_of(ServiceBot::Services::SrPlaceOrder).to receive(:execute).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
        subject = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent.new(params: sr_create_intent_params({ id: item.id, field1: item.required_requester_fields.map(&:name)[0], field2: item.required_requester_fields.map(&:name)[3] }))
        expect(subject.send(:success_msg_description)).to be('integrations.slack_template.sr_created')
      end
    end

    context 'when place request is invalid' do
      it 'shows the fill form button' do
        item = create_service_item_with_custom_date_only_field(@category.id)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent).to receive(:valid?).and_return(false)
        expect(ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill).to receive(:new).with(params: sr_create_intent_params({ id: item.id })).and_return(instance_double('SrPartialFormFill', call: nil))
        ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent.new(params: sr_create_intent_params({ id: item.id })).call
      end
    end

    context 'when mee_channel_form_filling_disabled is true and group scope' do
      it 'returns false for private? (covers the return false guard clause)' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:mee_channel_form_filling_disabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)

        item = create_service_item_with_custom_fields(@category.id, { label_value: [:number, :decimal, :checkbox] })
        item.fields = [get_field({ type: :custom_date_time, generate_id: :true, required: true, date_only: true })]
        item.save!

        params = sr_create_intent_params({
          id: item.id,
          field1: item.required_requester_fields.map(&:name)[0],
          field2: item.required_requester_fields.map(&:name)[1],
          scope: 'GROUP'
        })

        subject = ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequestIntent.new(params: params)
        result = subject.send(:private?)

        expect(result).to eq(false)
      end
    end
  end
end
