# frozen_string_literal: true
module KbaseInsightHelper
  def stub_freddy_insights_feature
    allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
  end

  def unstub_freddy_insights_feature
    allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(false)
  end
end
