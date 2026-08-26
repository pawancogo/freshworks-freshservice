# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::LangDetectHandler do

  def params
    {
      context: {
        account_domain: "freshmrr-2023-jul-11.freshmrr.com",
        channel_name: "lang_detect_610001564_22774_b9a1bb8c-df80-412c-b968-a650af525d12",
        context_type: "lang_detect_internal",
        ti: "97505218-b1cc-448e-af03-76f60b8251b2",
        user_id: 22774
      },
      messages: [
        {
          ref: {
            entity: "ticket",
            entity_id: "3",
            id: "97505218-b1cc-448e-af03-76f60b8251b2"
          },
          detected_language: "en",
          is_reliable: true
        },
        {
          ref: {
            entity: "ticket_note",
            entity_id: "1",
            id: "97505218-b1cc-448e-af03-76f60b8251b2"
          },
          detected_language: "fr",
          is_reliable: true
        }
      ]
    }
  end
  def wrapped_params
    params.merge(freddy: params).with_indifferent_access
  end

  def stub_rts
    rts_double = instance_double('Rts::Sender', call: 'pushed')
    allow(Rts::Sender).to receive(:new).with(context: wrapped_params[:freddy][:context], message: wrapped_params[:freddy]).and_return(rts_double)
  end
  describe '#push_to_rts' do
    it 'pushes the context and messages to RTS' do
      stub_rts
      handler = Freddy::GenerativeAi::LangDetectHandler.new(params: wrapped_params)
      expect(handler.send(:push_to_rts)).to eq('pushed')
    end
    it 'does not push to rts if the call is internal' do
      stub_rts
      internal_params = wrapped_params
      internal_params[:context][:internal] = true
      handler = Freddy::GenerativeAi::LangDetectHandler.new(params: internal_params)
      expect(handler).to_not receive(:push_to_rts)
      handler.call
    end
  end
  describe '#call' do
    it 'calls lang updater for each message' do
      stub_rts
      updater_double_en = instance_double(Freddy::GenerativeAi::LangDetect::Updater, call: {})
      updater_double_fr = instance_double(Freddy::GenerativeAi::LangDetect::Updater, call: {})
      allow(Freddy::GenerativeAi::LangDetect::Updater).to receive(:new).with(message: wrapped_params[:messages][0]).and_return(updater_double_en)
      allow(Freddy::GenerativeAi::LangDetect::Updater).to receive(:new).with(message: wrapped_params[:messages][1]).and_return(updater_double_fr)
      Freddy::GenerativeAi::LangDetectHandler.new(params: wrapped_params).call
      expect(updater_double_en).to have_received(:call)
      expect(updater_double_fr).to have_received(:call)
    end
    it 'calls lang updater for each message with itsm_lang_detection_reliability_check flag enabled' do
      stub_rts
      internal_params = wrapped_params
      allow_any_instance_of(Account).to receive(:itsm_lang_detection_reliability_check?).and_return(true)
      internal_params[:messages][1][:is_reliable] = false
      ticket_double1 = instance_double('Helpdesk::Ticket')
      ticket_double2 = instance_double('Helpdesk::Ticket')
      allow(Helpdesk::Ticket).to receive(:find_by).with(display_id: "3").and_return(ticket_double1)
      allow(Helpdesk::Ticket).to receive(:find_by).with(display_id: "1").and_return(ticket_double2)
      allow(ticket_double1).to receive(:public_send).with(:update_ticket_lang, "en").and_return('update called')
      allow(ticket_double2).to receive(:public_send).with(:update_ticket_lang, "-").and_return('update called')
      expect(Freddy::GenerativeAi::LangDetect::Updater.new(message: internal_params[:messages][0]).call).to eq('update called')
      expect(Freddy::GenerativeAi::LangDetect::Updater.new(message: internal_params[:messages][1]).call).to eq(true)
    end
  end
end
