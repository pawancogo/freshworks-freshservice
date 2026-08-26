# frozen_string_literal: true
RSpec.describe Admin::GettingStartedHelper, type: :helper do

  describe '#partial_path' do
    it 'returns the onboarding partial path for primary workspace for ITSM' do
      allow(helper).to receive(:primary_workspace?).and_return(true)
      allow(Account.current).to receive(:mode).and_return('itsm')
      expect(helper.send(:partial_path)).to eq('itil/getting_started/enhanced_v5')
    end

    it 'returns the onboarding partial path for non primary workspace for ITSM' do
      allow(helper).to receive(:primary_workspace?).and_return(false)
      allow(Account.current).to receive(:mode).and_return('itsm')
      expect(helper.send(:partial_path)).to eq('itil/getting_started')
    end

    it 'returns the onboarding partial path for msp' do
      allow(helper).to receive(:primary_workspace?).and_return(false)
      allow(Account.current).to receive(:mode).and_return('msp')
      expect(helper.send(:partial_path)).to eq('itil/getting_started/enhanced_v5')
    end
  end

  describe 'Onboarding questionnaire data to interstellar' do
    let(:payload) { {  event_name: 'survey_for_freshservice', goals_with_Freshservice_for_MSPs: ['Incident Management', 'Service Desk Support'], team_size: '1 to 5', services_offered_by_msp: ['IT Service Desk', 'IT Project Management']  } }
    context 'MSP: Build Onboarding questionnaire payload and push' do
      before do
        allow(Account.current).to receive(:mode).and_return('msp')
      end

      it 'builds the payload with the given answers and send it to interstellar' do
        allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('production'))
        allow(helper).to receive(:params).and_return(item_value: { 'q1' => %w[option1 option2], 'q2' => ['option1'], 'q3' => %w[option1 option2] })
        expect(SidekiqWorker).to receive(:enqueue_at).with(kind_of(Time), Interstellar::CustomEventsWorker, payload)
        helper.send(:update_lead_to_crm)
      end

      it 'should not send payload for non production env' do
        allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('development'))
        expect(SidekiqWorker).not_to receive(:enqueue_at).with(kind_of(Time), Interstellar::CustomEventsWorker, payload)
        helper.send(:update_lead_to_crm)
      end

      it 'should handle build payload failures' do
        allow(helper).to receive(:params).and_return(item_value: { 'q1' => 'test', 'q2' => ['option1'], 'q3' => %w[option1 option2] })
        allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('production'))
        expect(SidekiqWorker).not_to receive(:enqueue_at).with(kind_of(Time), Interstellar::CustomEventsWorker, payload)
        helper.send(:update_lead_to_crm)
      end

      it 'should not build payload if onboarding questionnaire response is not available' do
        allow(helper).to receive(:params).and_return(item_value: nil)
        allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('production'))
        expect(SidekiqWorker).not_to receive(:enqueue_at).with(kind_of(Time), Interstellar::CustomEventsWorker, payload)
        helper.send(:update_lead_to_crm)
      end
    end

    context 'ITSM: Build Onboarding questionnaire payload and push' do
      before do
        allow(Account.current).to receive(:mode).and_return('itsm')
      end

      it 'should not push the data to interstellar for ITSM' do
        allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('production'))
        allow(helper).to receive(:params).and_return(item_value: { 'q1' => %w[option1 option2], 'q2' => ['option1'], 'q3' => %w[option1 option2] })
        expect(SidekiqWorker).not_to receive(:enqueue_at).with(kind_of(Time), Interstellar::CustomEventsWorker, payload)
        helper.send(:update_lead_to_crm)
      end
    end
  end

  describe '#setup_email_items_v2' do
    it 'returns the correct setup email items for v2' do
      expected_items = {
        gmail: { img: 'email/gmail_icon.svg', class: 'gmail', title: 'mailbox.gmail', desc: 'mailbox.connect_via_oauth' },
        outlook: { img: 'email/outlook_icon.svg', class: 'microsoft', title: 'mailbox.microsoft_outlook', desc: 'mailbox.connect_via_oauth' },
        other: { img: 'email/custom_email.svg', class: 'other', title: 'mailbox.custom_email_server', desc: 'mailbox.connect_via_smtp_imap' }
      }
      expect(helper.send(:setup_email_items_v2)).to eq(expected_items)
    end
  end
end
