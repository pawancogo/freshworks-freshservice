# frozen_string_literal: true

require 'spec_helper'
require_relative '../helpers/webhooks_spec_helper'
RSpec.describe ItilWebhook::WebhooksController, type: :controller, v2_controller: true do
  routes { ItilWebhook::Engine.routes }
  include JsonPattern
  include UsersHelper
  include ControllerTestHelper
  include ItilWebhook::WebhooksSpecHelper

  before { setup }

  def setup
    super
    allow_any_instance_of(Account).to(receive(:has_features?)).with([:itil_modules]).and_return(true)
    @test_agent = add_test_esm_agent(Account.current, get_ws_info)
    login_as(@test_agent)
    @test_agent.make_current
    ItilWebhook::Webhook.destroy_all
  end

  describe 'webhook' do
    describe 'positive test cases' do
      it 'should create webhook' do
        stub_whaas_subscription_service
        event_type = :ticket_create
        subscription_url = 'https://test.com'
        result = nil

        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post :create, construct_params({ subscription_url: subscription_url,
                                           payload_type: event_type,
                                           secret: Faker::Lorem.characters(number: 10) })
          job = Sidekiq::Queues.jobs_by_worker['ItilWebhook::SubscriptionWorker']
          assert_equal 201, response.status
          assert_equal 1, job.size
          result = response_result['webhook']
        end

        refute_nil result['id']
        assert_equal subscription_url, result['subscription_url']
        assert_equal event_type.to_s, result['payload_type']
      end

      it 'should read 1 webhook' do
        event_type = :ticket_create
        w = create_test_webhook(event_type)
        get :show, controller_params(id: w.id)
        assert_response :success
        result = response_result['webhook']
        assert_equal w.id, result['id']
        assert_equal event_type.to_s, result['payload_type']
        assert_equal w.subscription_url, result['subscription_url']
        assert_equal '*' * 8, result['secret']
      end

      it 'should read all webhook' do
        3.times { create_test_webhook }
        get :index, controller_params
        webhooks = response_result['webhooks']
        assert_equal 3, webhooks.size
      end

      it 'should delete webhook' do
        webhook = create_test_webhook
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          delete :destroy, construct_params(id: webhook.id)
          job = Sidekiq::Queues.jobs_by_worker['ItilWebhook::SubscriptionWorker']
          assert_equal 1, job.size
          assert_equal 204, response.status
        end
      end
    end

    describe 'negative test cases' do
      it 'should not create webhook when whaas doesnt create subscription entry at their end' do
        stub_whaas_subscription_service_for_error
        event_type = :ticket_create
        subscription_url = 'https://test.com'

        post :create, construct_params({ subscription_url: subscription_url,
                                         payload_type: event_type,
                                         secret: Faker::Lorem.characters(number: 10) })

        assert_equal 400, response.status
      end

      it 'should not create webhook when subscription url is given bad' do
        stub_whaas_subscription_service_for_error
        event_type = :ticket_create
        subscription_url = 'bad'

        post :create, construct_params({ subscription_url: subscription_url,
                                         payload_type: event_type,
                                         secret: Faker::Lorem.characters(number: 10) })

        assert_equal 400, response.status
      end

      it 'should not create webhook when subscription url is not given' do
        stub_whaas_subscription_service_for_error
        event_type = :ticket_create

        post :create, construct_params({ payload_type: event_type,
                                         secret: Faker::Lorem.characters(number: 10) })

        assert_equal 400, response.status
      end

      it 'should not create webhook when subscription url has tags' do
        stub_whaas_subscription_service_for_error
        event_type = :ticket_create
        subscription_url = 'https://test.com<a>hi<a>'

        post :create, construct_params({ subscription_url: subscription_url,
                                         payload_type: event_type,
                                         secret: Faker::Lorem.characters(number: 10) })

        assert_equal 400, response.status
      end

      it 'should not create webhook when secret url has tags' do
        stub_whaas_subscription_service_for_error
        event_type = :ticket_create
        subscription_url = 'https://test.com'

        post :create, construct_params({ subscription_url: subscription_url,
                                         payload_type: event_type,
                                         secret: '<a>hi<br>' })

        assert_equal 400, response.status
      end

      it 'should not create webhook when already max webhooks are created' do
        ItilWebhook::Constants::MAX_SUBSCRIPTIONS_PER_MODULE.times { create_test_webhook }
        event_type = :ticket_create
        subscription_url = 'https://test.com'

        post :create, construct_params({ subscription_url: subscription_url,
                                         payload_type: event_type,
                                         secret: Faker::Lorem.characters(number: 10) })
        assert_equal 400, response.status
        response_result
      end

      it 'should not delete webhook in very edge case where webhook soft delete failed' do
        webhook = create_test_webhook
        allow_any_instance_of(ItilWebhook::Webhook).to(receive(:soft_delete).and_return(false))
        delete :destroy, construct_params(id: webhook.id)
        assert_equal 500, response.status
      end
    end

    it 'checks engine url' do
      assert_equal '/api/v2/webhooks', ItilWebhook::Engine.routes.url_helpers.webhooks_path
      get :show, controller_params(id: Faker::Number.number(digits: 2))
      refute_nil @controller.send('engine_url_for')
    end
  end
end
