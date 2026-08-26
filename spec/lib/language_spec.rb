# frozen_string_literal: true

RSpec.describe Language do

  it 'should not return alpha language if current env is production' do
    allow(Rails.env).to receive(:production?).and_return(true)
    expect(Language.populate_available_locales['alpha'].blank?).to be_truthy
  end

  it 'should return alpha language in available language' do
    expect(Language::AVAILABLE_LOCALES_WITH_ID['alpha'][0]).to eq(38)
    expect(Language::AVAILABLE_LOCALES_WITH_ID['alpha'][1]).to eq('Alpha')
  end
end
