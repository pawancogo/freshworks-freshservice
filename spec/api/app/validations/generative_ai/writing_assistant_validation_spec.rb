# frozen_string_literal: true

RSpec.describe GenerativeAi::WritingAssistantValidation do
  let(:context) do
    {
      account_domain: Faker::Internet.domain_name,
      channel_name: Faker::Lorem.word,
      context_type: Faker::Lorem.word,
      ti: Random.uuid,
      user_id: Faker::Number.number(digits: 8).to_i
    }
  end

  it 'returns invalid when only text is present' do
    response = described_class.new({ text: Faker::Lorem.word }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :missing_field)
    expect(response.errors).to be_of_kind(:target_lang, :missing_field)
  end

  it 'returns invalid when only context is present' do
    response = described_class.new({ context: context }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:text, :missing_field)
    expect(response.errors).to be_of_kind(:target_lang, :missing_field)
  end

  it 'returns invalid when only target_lang is present' do
    response = described_class.new({ target_lang: ContactConstants::TIER_1_LANGUAGES.sample }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:text, :missing_field)
    expect(response.errors).to be_of_kind(:context, :missing_field)
  end

  it 'returns invalid when only tone is present' do
    response = described_class.new({ tone: 'professional' }, nil, true)
    expect(response).not_to be_valid(:tone_enhancer)
    expect(response.errors).to be_of_kind(:text, :missing_field)
    expect(response.errors).to be_of_kind(:context, :missing_field)
    expect(response.errors).to be_of_kind(:target_lang, :missing_field)
  end

  it 'returns invalid when text format is invalid' do
    response = described_class.new({ text: rand(1..100), context: context, target_lang: ContactConstants::TIER_1_LANGUAGES.sample }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:text, :datatype_mismatch)
  end

  it 'returns invalid when text length is greater than specified limit' do
    response = described_class.new({ text: Faker::Lorem.characters(number: 25001), context: context, target_lang: ContactConstants::TIER_1_LANGUAGES.sample }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:text, :too_long)
  end

  it 'renders error when tone is not in allowed list' do
    response = described_class.new({ text: Faker::Lorem.sentence, context: context, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, tone: Faker::Lorem.word }, nil, true)
    expect(response).not_to be_valid(:tone_enhancer)
    expect(response.errors).to be_of_kind(:tone, :not_included)
  end

  it 'renders error when context is invalid' do
    response = described_class.new({ text: Faker::Lorem.sentence, context: Faker::Lorem.word, target_lang: ContactConstants::TIER_1_LANGUAGES.sample }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'renders error when context is missing account_domain' do
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except(:account_domain) }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'renders error when account_domain is invalid' do
    context[:account_domain] = Faker::Number.number(digits: 8).to_i
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'renders error when context is missing channel_name' do
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except(:channel_name) }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'renders error when channel_name is invalid' do
    context[:channel_name] = Faker::Number.number(digits: 8).to_i
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'renders error when context is missing context_type' do
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except(:context_type) }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'renders error when context_type is invalid' do
    context[:context_type] = Faker::Number.number(digits: 8).to_i
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'renders error when context is missing ti' do
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except(:ti) }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'renders error when ti is invalid' do
    context[:ti] = Faker::Number.number(digits: 8).to_i
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'renders error when context is missing user_id' do
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context.except(:user_id) }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'renders error when user_id is invalid' do
    context[:user_id] = Faker::Lorem.word
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context }, nil, true)
    expect(response).not_to be_valid(:expand_text)
    expect(response.errors).to be_of_kind(:context, :datatype_mismatch)
  end

  it 'returns valid for expand_text' do
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context }, nil, true)
    expect(response).to be_valid(:expand_text)
  end

  it 'returns valid for rephrase_text' do
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context }, nil, true)
    expect(response).to be_valid(:rephrase_text)
  end

  it 'returns valid for tone_enhancer' do
    response = described_class.new({ text: Faker::Lorem.sentence, target_lang: ContactConstants::TIER_1_LANGUAGES.sample, context: context, tone: 'professional' }, nil, true)
    expect(response).to be_valid(:tone_enhancer)
  end
end
