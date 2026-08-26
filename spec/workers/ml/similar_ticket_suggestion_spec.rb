# frozen_string_literal: true
require 'spec_helper'

describe Ml::SimilarTicketSuggestion do
  describe 'perform' do
    it 'calls Ml Similar Ticket Suggestion' do
      args = { current_user_id: 1, ml_response: {}, acl_applied: {} }
      helpdesk_instance = instance_double('Helpdesk::MlSimilarTicketSuggestion')
      expect(Helpdesk::MlSimilarTicketSuggestion).to receive(:new).with(args).and_return(helpdesk_instance)
      expect(helpdesk_instance).to receive(:call)
      Ml::SimilarTicketSuggestion.new.perform(args)
    end
  end
end
