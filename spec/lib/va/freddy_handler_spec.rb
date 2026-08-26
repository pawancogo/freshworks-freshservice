# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::Handlers::FreddySuggest do
  include TicketHelper

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
  end

  context 'Freddy thank you detector' do
    it 'Check retry on exception' do
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(Circuitbox::OpenCircuitError.new(:freddy))
      evaluate_on = create_ticket({ status: 2 })
      agent = @account.agents.last
      note = evaluate_on.notes.build({note_body_attributes: {body: Faker::Lorem.sentence}, user_id: agent.user_id, private: false})
      note.save_note!
      evaluate_on.reload
      test_object = Va::Handlers::FreddySuggest.new({}, {})
      response = test_object.safe_send(:thanks_note, evaluate_on)
      expect(response).to be(false)
      evaluate_on.destroy
    end
    it 'Check request without exception' do
      response = {'confidence' => 90, 'reopen' => 0}.to_json
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(response)
      evaluate_on = create_ticket({ status: 2 })
      agent = @account.agents.last
      note = evaluate_on.notes.build({note_body_attributes: {body: Faker::Lorem.sentence}, user_id: agent.user_id, private: false})
      note.save_note!
      evaluate_on.reload
      test_object = Va::Handlers::FreddySuggest.new({}, {})
      response = test_object.safe_send(:thanks_note, evaluate_on)
      expect(response).to be(true)
      evaluate_on.destroy
    end
  end
end
