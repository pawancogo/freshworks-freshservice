# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Billing::Piercer do

  it 'should call subscription changed event' do
    params = process_event_response
    params[:content] = params[:payload][:event_payload][:content]
    allow_any_instance_of(Billing::Events::SubscriptionChanged).to receive(:pre_process).and_return(true)
    allow_any_instance_of(Billing::Events::SubscriptionChanged).to receive(:execute).and_return(true)
    allow_any_instance_of(Billing::Events::SubscriptionChanged).to receive(:post_process).and_return(true)
    Billing::Piercer.call(type: params[:type], content: params[:payload][:event_payload][:content], options: params )
  end

  it 'should throw error if the event is not present' do
    params = process_event_response({type: 'MRR_UPDATED'})
    params[:content] = params[:payload][:event_payload][:content]
    Billing::Piercer.call(type: params[:type], content: params[:payload][:event_payload][:content], options: params )
  end

end
