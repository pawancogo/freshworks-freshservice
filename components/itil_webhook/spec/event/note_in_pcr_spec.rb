# frozen_string_literal: true
require 'spec_helper'
require_relative '../helpers/webhooks_spec_helper'

RSpec.describe Itil::Note, type: :helper do
  include ItilWebhook::WebhooksSpecHelper
  include Itil::ProblemHelper
  include Itil::ItilModuleHelper

  before do
    @test_agent = add_test_esm_agent(Account.current, get_ws_info)
    @test_agent.make_current
    ItilWebhook::Webhook.destroy_all
    create_test_webhook(:note_create, :problem)
  end

  describe 'Problem webhook' do

    it 'should trigger create event' do
      allow_any_instance_of(FreshpipeServices::PushToCentral).to(receive(:make_request)).
        and_return(instance_double(RestClient::Response, body: { data: { accepted: 200 } }.to_json, code: 200))
      problem = create_problem
      note = create_itil_note({ notable_id: problem.id, notable_type: problem.class.name, body: Faker::Name.name })
      perform_bulk_params = {
        parent_cls_name: problem.class.name,
        parent_id: note.safe_send('get_parent_id'),
        cls_name: note.class.name,
        id: note.id,
        payload_type: 'note_create',
        payload_subtype: 'problem',
        event_full_type: 'note_create##problem'
      }
      webhook_pusher = ItilWebhook::PushToCentral.new
      webhook_pusher.perform_bulk(perform_bulk_params)
      refute_nil webhook_pusher.instance_variable_get('@payload')
    end
  end
end
