# frozen_string_literal: true

require 'rspec'
require 'spec_helper'

RSpec.describe Channel::FreddyController, type: :controller do
  include SolutionsHelper
  include Catalog::ItemHelper
  include TicketHelper

  before { setup }

  before_all do
    @portal = @account.main_portal_from_cache.make_current
    @user = add_new_user(@account, { active: true })
  end

  def payload(module_type: nil, ids: nil, user_id: nil, solution_article_ids: nil, service_item_ids: nil, scope: 'GROUP', meta: nil)
    {
      'ids': ids,
      'module': module_type,
      'user_id': user_id,
      'scope': scope,
      'solution_article_ids': solution_article_ids,
      'service_item_ids': service_item_ids,
      **(meta.present? ? { 'meta' => meta } : {})
    }.with_indifferent_access
  end

  describe '#acl' do
    context 'when user_id is not an integer' do
      it 'returns user id should only be an integer' do
        input_article = new_articles
        post :acl, format: 'json', params: construct_params(payload(module_type: 'solution_articles', ids: [input_article.id], user_id: Faker::Lorem.word))
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(400)
        expect(response_body).to eq({ description: 'Validation failed', errors: [{ 'field' => 'user_id', 'message' => 'should only be an integer', 'code' => 'invalid_value' }] })
      end
    end

    context 'when module type is not present' do
      it 'returns module type is mandatory field error' do
        input_article = new_articles
        post :acl, format: 'json', params: construct_params(payload(user_id: "#{@user.id}", ids: [input_article.id]))
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(400)
        expect(response_body).to eq({ description: 'Validation failed', errors: [{ 'field' => 'module', 'message' => "It should be one of these values: 'solution_articles,service_items,hybrid,groups,ticket'", 'code' => 'invalid_value' }] })
      end
    end

    context 'when module type value is not solution_articles' do
      it 'returns module type should be of type solution_articles error' do
        input_article = new_articles
        post :acl, format: 'json', params: construct_params(payload(module_type: 'tickets', user_id: "#{@user.id}", ids: [input_article.id]))
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(400)
        expect(response_body).to eq({ description: 'Validation failed', errors: [{ 'field' => 'module', 'message' => "It should be one of these values: 'solution_articles,service_items,hybrid,groups,ticket'", 'code' => 'invalid_value' }] })
      end
    end

    context 'when valid request is sent' do
      it 'returns ACL passed article list' do
        input_article = new_articles
        post :acl, format: 'json', params: construct_params(payload(module_type: 'solution_articles', user_id: "#{@user.id}", ids: [input_article.id]))[:params]
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(200)
        expect(response_body).to eq({ solution_articles: [{ 'id' => input_article.id, 'title' => 'sample', 'description' => ' sample ' }] })
      end
    end

    context 'when module type is ticket' do
      it 'returns ticket_ids passing ACL' do
        user = add_agent(@account, active: true)
        parent = create_ticket(requester_id: user.id)
        child = create_ticket(
          requester_id: user.id,
          workspace_id: parent.workspace_id,
          ticket_type: parent.ticket_type
        )
        allow(Freddy::SimilarTickets).to receive(:get_permissible_tickets).and_return([child])
        allow_any_instance_of(Freddy::Acl::Ticket).to receive(:ordered_permissible_tickets_for_display_ids).and_return([child])
        allow_any_instance_of(Freddy::Acl::Ticket).to receive(:downvoted_display_ids).and_return(Set.new)

        post :acl, format: :json, params: construct_params(
          payload(
            module_type: 'ticket',
            user_id: user.id,
            ids: [child.display_id],
            meta: { context_id: parent.display_id, context_type: 'similar_incident_suggester' }
          )
        )[:params]

        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(200)
        expect(response_body).to eq({ ticket_ids: [child.display_id] })
      end

      it 'returns ticket_ids using ACL-only when meta is omitted' do
        user = add_new_user(@account, active: true)
        ticket = create_ticket(requester_id: user.id)
        allow_any_instance_of(Freddy::Acl::Ticket).to receive(:ordered_permissible_tickets_for_display_ids).and_return([ticket])

        post :acl, format: :json, params: construct_params(
          payload(
            module_type: 'ticket',
            user_id: user.id,
            ids: [ticket.display_id]
          )
        )[:params]

        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(200)
        expect(response_body).to eq({ ticket_ids: [ticket.display_id] })
      end

      it 'returns 400 when ticket meta context_type is not allowed' do
        parent = create_ticket
        user = add_new_user(@account, active: true)
        child = create_ticket(
          requester_id: user.id,
          workspace_id: parent.workspace_id,
          ticket_type: parent.ticket_type
        )

        post :acl, format: :json, params: construct_params(
          payload(
            module_type: 'ticket',
            user_id: user.id,
            ids: [child.display_id],
            meta: { context_id: parent.display_id, context_type: 'writing_assistant' }
          )
        )[:params]

        expect(response.status).to eq(400)
        response_body = JSON.parse(response.body).symbolize_keys
        meta_error = response_body[:errors].find { |e| e['field'] == 'meta' }
        expect(meta_error).to be_present
        expect(meta_error['message']).to include('similar_incident_suggester')
      end
    end

    context 'when module type is hybrid' do
      it 'return ACL passed article and serviceitems list' do
        input_article = new_articles
        input_service_item = create_service_item(create_service_category.id)
        allow_any_instance_of(Catalog::Item).to receive(:multiturn_supported?).and_return(true)
        post :acl, format: 'json', params: construct_params(payload(module_type: 'hybrid', user_id: @user.id, ids: [], solution_article_ids: [input_article.id], service_item_ids: [input_service_item.id]))[:params]
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(200)
        expect(response_body).to eq({ solution_articles: [{ 'id' => input_article.id, 'title' => 'sample', 'description' => ' sample ' }], service_items: [{'description' => "#{input_service_item.description}", 'fields' => [], 'id' => input_service_item.id, 'link' => "https://localhost.freshgenie.com/support/catalog/items/#{input_service_item.id}", 'multiturn_supported' => true, 'short_description' => "#{input_service_item.short_description}", 'title' => "#{input_service_item.name}"}] })
      end
    end
  end

  describe '#generative_ai_callback' do
    context 'when contenxt is not present' do
      it 'returns context can not be empty error' do
        post :generative_ai_callback, format: 'json', params: construct_params(generated_text: 'This is Generated by Generative AI', format: :json)
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(400)
        expect(response_body).to eq({ description: 'Validation failed', errors: [{ 'code' => 'missing_field', 'field' => 'context', 'message' => 'This field cannot be empty' },
                                                                                 { 'code' => 'missing_field', 'field' => 'context_type', 'message' => 'This field cannot be empty' },
                                                                                 { 'code' => 'invalid_value', 'field' => 'channel_name', 'message' => 'It should not be blank as this is a mandatory field' }, { 'code' => 'invalid_value', 'field' => 'ti', 'message' => 'It should not be blank as this is a mandatory field' }] })
      end
    end

    context 'when channel_name is not present' do
      it 'returns channel_name can not be empty error' do
        post :generative_ai_callback, format: 'json', params: construct_params(context: { context_type: 'sa_generation', ti: 'XYZ' }, generated_text: 'This is Generated by Generative AI')
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(400)
        expect(response_body).to eq({ description: 'Validation failed', errors: [{ 'code' => 'invalid_value', 'field' => 'channel_name', 'message' => 'It should not be blank as this is a mandatory field' }] })
      end
    end

    context 'when ti is not present' do
      it 'returns ti can not be empty error' do
        post :generative_ai_callback, format: 'json', params: construct_params(context: { context_type: 'sa_generation', channel_name: 'XYZ' }, generated_text: 'This is Generated by Generative AI')
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response.status).to eq(400)
        expect(response_body).to eq({ description: 'Validation failed', errors: [{ 'code' => 'invalid_value', 'field' => 'ti', 'message' => 'It should not be blank as this is a mandatory field' }] })
      end
    end

    context 'when mandatory params are present' do
      it 'returns success message' do
        allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(true)
        post :generative_ai_callback, params: { context: { context_type: 'sa_generation', channel_name: 'XYZ', ti: 'XYZ' }, generated_text: 'This is Generated by Generative AI' }
        expect(response.status).to eq(200)
      end

      it 'returns success message when user id present' do
        allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(true)
        post :generative_ai_callback, params: { context: { context_type: 'sa_generation', channel_name: 'XYZ', ti: 'XYZ', user_id: @user.id }, generated_text: 'This is Generated by Generative AI' }
        expect(response.status).to eq(200)
      end
    end
  end

  def new_articles(visibility: :anyone)
    create_article(
      folder_id: create_folder(
        category_id: create_category.id,
        visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[visibility],
      ).id,
      status: 2,
      title: 'sample',
      description: 'sample'
    )
  end

  context 'Freddy Generative AI - Callback Service' do
    it 'should return error when context/channel_name key is not present in request params' do
      req_body = { generated_text: 'Response from ChatGPT' }
      post :generative_ai_callback, params: req_body, format: 'json'
      expect(response.status).to be(400)
      error_fields = JSON.parse(response.body)['errors'].map { |error| error['field'] }
      expect(error_fields).to include('context')
      expect(error_fields).to include('channel_name')
    end

    it 'should return 200 status when valid params are passed' do
      req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: 'response_suggester', channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
      allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
      post :generative_ai_callback, params: req_body, format: 'json'
      expect(response.status).to be(200)
    end
  end

  context 'callback logs' do

    it 'should log metrics to copilot log with callback event_type' do
      req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: 'response_suggester', channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
      metrics_instance = instance_double(Copilot::Metrics, call: nil)
      allow(Copilot::Metrics).to receive(:new).and_return(metrics_instance)
      allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
      post :generative_ai_callback, params: req_body, format: 'json'
      expect(Copilot::Metrics).to have_received(:new).with(hash_including(type: 'response_suggester', source: :freshservice, event_type: 'suggestion_availability'))
      expect(metrics_instance).to have_received(:call)
    end

    it 'should use normalized callback action for reply suggester context types' do
      %w[follow_up confirm_resolution acknowledgement more_info].each do |context_type|
        req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: context_type, channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
        metrics_instance = instance_double(Copilot::Metrics, call: nil)
        allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
        expect(Copilot::Metrics).to receive(:new).with(hash_including(type: 'response_suggester', source: :freshservice, event_type: 'response_suggester_callback')).and_return(metrics_instance)
        post :generative_ai_callback, params: req_body, format: 'json'
      end
    end

    it 'should use context_type specific callback action for non-reply-suggester types' do
      %w[ticket_summary writing_assistant freddy_pir].each do |context_type|
        req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: context_type, channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
        metrics_instance = instance_double(Copilot::Metrics, call: nil)
        allow(Copilot::Metrics).to receive(:new).and_return(metrics_instance)
        allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
        post :generative_ai_callback, params: req_body, format: 'json'
        expect(Copilot::Metrics).to have_received(:new).with(hash_including(type: context_type, source: :freshservice, event_type: "#{context_type}_callback"))
      end
    end
  end

  context 'VirtualAgent::Metrics logging' do
    context 'callback logs' do

      it 'should log metrics to virtual agent log with callback event_type' do
        req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: 'response_suggester', channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
        metrics_instance = instance_double(VirtualAgent::Metrics, call: nil)
        allow(VirtualAgent::Metrics).to receive(:new).and_return(metrics_instance)
        allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
        post :generative_ai_callback, params: req_body, format: 'json'
        expect(VirtualAgent::Metrics).to have_received(:new).with(hash_including(type: 'response_suggester', source: :freshservice, event_type: 'suggestion_availability'))
        expect(metrics_instance).to have_received(:call)
      end

      it 'should use normalized callback action for reply suggester context types' do
        %w[follow_up confirm_resolution acknowledgement more_info].each do |context_type|
          req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: context_type, channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
          metrics_instance = instance_double(VirtualAgent::Metrics, call: nil)
          allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
          expect(VirtualAgent::Metrics).to receive(:new).with(hash_including(type: context_type, source: :freshservice, event_type: 'response_suggester_callback')).and_return(metrics_instance)
          post :generative_ai_callback, params: req_body, format: 'json'
        end
      end

      it 'should use context_type specific callback action for non-reply-suggester types' do
        %w[ticket_summary writing_assistant freddy_pir].each do |context_type|
          req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: context_type, channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
          metrics_instance = instance_double(VirtualAgent::Metrics, call: nil)
          allow(VirtualAgent::Metrics).to receive(:new).and_return(metrics_instance)
          allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
          post :generative_ai_callback, params: req_body, format: 'json'
          expect(VirtualAgent::Metrics).to have_received(:new).with(hash_including(type: context_type, source: :freshservice, event_type: "#{context_type}_callback"))
        end
      end
    end
  end

  context 'push_copilot_reports' do

    it 'should set action to suggestion_availability for response_suggester context_type' do
      req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: 'response_suggester', channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
      allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
      expect(Freddy::CopilotReportsGenerate).to receive(:new).with(hash_including(params: hash_including(context: hash_including(action: 'suggestion_availability')))).and_return(double(call: nil))
      post :generative_ai_callback, params: req_body, format: 'json'
    end

    it 'should normalize reply suggester context types and set intent' do
      %w[follow_up confirm_resolution acknowledgement more_info].each do |context_type|
        req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: context_type, channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
        allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
        expect(Freddy::CopilotReportsGenerate).to receive(:new).with(hash_including(params: hash_including(context: hash_including(action: 'response_suggester_callback', context_type: 'response_suggester', intent: context_type)))).and_return(double(call: nil))
        post :generative_ai_callback, params: req_body, format: 'json'
      end
    end

    it 'should set context_type specific action for non-reply-suggester types' do
      %w[ticket_summary writing_assistant freddy_pir].each do |context_type|
        req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: context_type, channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
        allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
        expect(Freddy::CopilotReportsGenerate).to receive(:new).with(hash_including(params: hash_including(context: hash_including(action: "#{context_type}_callback")))).and_return(double(call: nil))
        post :generative_ai_callback, params: req_body, format: 'json'
      end
    end
    it 'should log metrics to both virtual agent and copilot log' do
      req_body = { generated_text: 'Response from ChatGPT', context: { user_id: 1, ticket_id: 1, context_type: 'response_suggester', channel_name: 'test_channel', account_domain: @account.full_domain, ti: '23412345324354_dummy' } }
      virtual_agent_metrics_instance = instance_double(VirtualAgent::Metrics, call: nil)
      copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
      allow(VirtualAgent::Metrics).to receive(:new).and_return(virtual_agent_metrics_instance)
      allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)
      allow_any_instance_of(Freddy::GenerativeAi::CallbackService).to receive(:call).and_return(nil)
      post :generative_ai_callback, params: req_body, format: 'json'
      expect(VirtualAgent::Metrics).to have_received(:new).with(hash_including(type: 'response_suggester', source: :freshservice))
      expect(virtual_agent_metrics_instance).to have_received(:call)
      expect(Copilot::Metrics).to have_received(:new).with(hash_including(type: 'response_suggester', source: :freshservice))
      expect(copilot_metrics_instance).to have_received(:call)
    end
  end
end
