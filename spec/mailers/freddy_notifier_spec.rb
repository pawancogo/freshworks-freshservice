# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FreddyNotifier, type: :mailer do

  let(:suggestion_types) { PredictiveIntelligence::Constants::SUGGESTION_NAME_BY_TYPE.values.to_sentence }
  let(:tfs_email) { described_class.tfs_eligibility_email({ fields: %w(group_id category) }) }
  let(:tfs_v2_email) { described_class.tfs_eligibility_email({ fields: %w(group_id category) }) }
  let(:predictive_intelligence_email) { described_class.predictive_intelligence_onboard_email({ freddy_suggestion: suggestion_types }) }

  it 'render tfs_eligibility_email template' do
    expect(tfs_email.subject).to eq(EmailHelper::TFS_ELIGIBILITY_SUBJECT)
    expect(tfs_email.body).to include(%w(group_id category).join(', '))
  end

  it 'render tfs_eligibility_email template' do
    allow(Account.current).to receive(:mee_tfs_v2_ui_erm?).and_return(true)
    expect(tfs_v2_email.subject).to eq(EmailHelper::TFS_ELIGIBILITY_SUBJECT)
  end

  it 'render predictive_intelligence_onboard_email template' do
    expect(predictive_intelligence_email.subject).to eq(EmailHelper::PREDICTIVE_INTELLIGENCE_SUBJECT)
    expect(predictive_intelligence_email.body).to include(suggestion_types)
  end
end
