# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::StatusPageValidation do
  context 'when private is not of boolean format' do
    it 'returns invalid' do
      response = described_class.new({ domain: "#{Faker::Internet.domain_word}.status.freshgenie.com", private: 'true' }, nil, true)
      expect(response).not_to be_valid
      expect(response.errors).to be_of_kind(:private, :datatype_mismatch)
    end
  end

  context 'when private is in valid format' do
    it 'returns valid' do
      response = described_class.new({domain: "#{Faker::Internet.domain_word}.status.freshgenie.com", private: true }, nil, true)
      expect(response).to be_valid
    end
  end

  it 'returns invalid when name and domain are not of string format' do
    response = described_class.new({name: rand(1..100), domain: rand(1..100)}, nil, true)
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:name, :datatype_mismatch)
    expect(response.errors).to be_of_kind(:domain, :datatype_mismatch)
  end

  it 'returns invalid when domain has invalid format' do
    response = described_class.new({name: Faker::Lorem.word, domain: Faker::Internet.domain_word}, nil, true)
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:domain, :invalid_format)
  end

  it 'returns invalid when custom domain is invalid' do
    response = described_class.new({name: Faker::Lorem.word, domain: "#{Faker::Internet.domain_word}.status.freshgenie.com",
      custom_domain: Faker::Lorem.word}, nil, true)
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:custom_domain, :invalid_format)
  end

  it 'returns valid when only custom domain is present' do
    response = described_class.new({custom_domain: "#{Faker::Internet.domain_word}.#{Faker::Internet.domain_name}"}, nil, true)
    expect(response).to be_valid
  end

  it 'returns valid when only domain is present' do
    response = described_class.new({domain: "#{Faker::Internet.domain_word}.status.freshgenie.com"}, nil, true)
    expect(response).to be_valid
  end

  it 'returns invalid when only name is present' do
    response = described_class.new({name: Faker::Lorem.word}, nil, true)
    expect(response).to be_valid
  end

  it 'returns valid when name and domain are valid' do
    response = described_class.new({name: Faker::Lorem.word, domain: "#{Faker::Internet.domain_word}.status.freshgenie.com"}, nil, true)
    expect(response).to be_valid
  end

  it 'returns valid when custom domain is nil' do
    response = described_class.new({custom_domain: nil}, nil, true)
    expect(response).to be_valid
  end

  it 'returns valid when name, domain and custom domain are valid' do
    response = described_class.new({name: Faker::Lorem.word, domain: "#{Faker::Internet.domain_word}.status.freshgenie.com",
      custom_domain: "#{Faker::Internet.domain_word}.#{Faker::Internet.domain_name}"}, nil, true)
    expect(response).to be_valid
  end

  describe 'on create' do
    it 'returns invalid when name is not present' do
      response = described_class.new({domain: "#{Faker::Internet.domain_word}.status.freshgenie.com"}, nil, true)
      expect(response).not_to be_valid(:create)
      expect(response.errors).to be_of_kind(:name, :missing_field)
    end

    it 'returns invalid when domain is not present' do
      response = described_class.new({name: Faker::Lorem.word}, nil, true)
      expect(response).not_to be_valid(:create)
      expect(response.errors).to be_of_kind(:domain, :missing_field)
    end

    it 'returns invalid when only custom domain is present' do
      response = described_class.new({custom_domain: "#{Faker::Internet.domain_word}.#{Faker::Internet.domain_name}"}, nil, true)
      expect(response).not_to be_valid(:create)
      expect(response.errors).to be_of_kind(:name, :missing_field)
      expect(response.errors).to be_of_kind(:domain, :missing_field)
    end

    it 'returns invalid when custom domain is invalid' do
      response = described_class.new({name: Faker::Lorem.word, domain: "#{Faker::Internet.domain_word}.status.freshgenie.com",
        custom_domain: Faker::Lorem.word}, nil, true)
      expect(response).not_to be_valid(:create)
      expect(response.errors).to be_of_kind(:custom_domain, :invalid_format)
    end

    it 'returns valid when name and domain are valid' do
      response = described_class.new({name: Faker::Lorem.word, domain: "#{Faker::Internet.domain_word}.status.freshgenie.com"}, nil, true)
      expect(response).to be_valid(:create)
    end

    it 'returns valid when name, domain and custom domain are valid' do
      response = described_class.new({name: Faker::Lorem.word, domain: "#{Faker::Internet.domain_word}.status.freshgenie.com",
        custom_domain: "#{Faker::Internet.domain_word}.#{Faker::Internet.domain_name}"}, nil, true)
      expect(response).to be_valid(:create)
    end
  end
end
