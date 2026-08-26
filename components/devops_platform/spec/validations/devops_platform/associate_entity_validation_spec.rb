# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe DevopsPlatform::AssociateEntityValidation do

  it 'returns invalid when application_type is not in string format' do
    response = described_class.new({application_type: rand(1..100), connection_id: rand(1..100), entity_id: rand(1..100), entity_type: 'pull-requests', pull_request_urls: []})
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:application_type, :not_included)
  end

  it 'returns invalid when connection_id  and change_id is negative' do
    response = described_class.new({application_type: 'azure_devops', connection_id: -1, entity_type: 'pull-requests', pull_request_urls: [], application_config: {org_name: Faker::Lorem.word, project: Faker::Lorem.word} })
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:connection_id, :datatype_mismatch)
  end

  it 'return invalid when application_type has invalid value' do
    response = described_class.new({application_type: 'test', connection_id: -1,  entity_type: 'pull-requests', pull_request_urls: [] })
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:application_type, :not_included)
  end

  it 'return invalid when application_config has invalid value' do
   response = described_class.new({application_type: 'github', connection_id: -1, entity_type: 'test', pull_request_urls: [], application_config: {org_name: Faker::Lorem.word, project: Faker::Lorem.word} })
   expect(response).not_to be_valid
   expect(response.errors).to be_of_kind(:application_config, :datatype_mismatch)
  end

  it 'return invalid when pipeline_run_url has invalid value' do
    response = described_class.new({ application_type: 'azure_devops', connection_id: rand(1..100), entity_type: 'pipeline_run', pipeline_run_url: Faker::Lorem.word, application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word } })
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:pipeline_run_url, :invalid_format)
  end

  it 'should only allow pipeline_run_url as a Url string' do
    response = described_class.new({ application_type: 'azure_devops', connection_id: rand(1..100), entity_type: 'pipeline_run', pipeline_run_url: [], application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word } })
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:pipeline_run_url, :blank)
    response = described_class.new({ application_type: 'azure_devops', connection_id: rand(1..100), entity_type: 'pipeline_run', pipeline_run_url: Faker::Internet.url, application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word } })
    expect(response).to be_valid
  end

  it 'return valid when all request params are valid' do
    response = described_class.new({application_type: 'github', connection_id: rand(1..100), entity_type: 'pull-requests', pull_request_urls: ['https://github.com/pull/22'], application_config: {org_name: Faker::Lorem.word, repo: Faker::Lorem.word} })
    expect(response).to be_valid
  end

  it 'return valid when application_config has host_name for jira' do
    response = described_class.new({application_type: 'jira', connection_id: rand(1..100), entity_type: 'test', pull_request_urls: [], application_config: {host_name: Faker::Lorem.word} })
    expect(response).to be_valid
  end

  it 'return invalid when application_config has invalid data for jira' do
    response = described_class.new({application_type: 'jira', connection_id: rand(1..100), entity_type: 'test', pull_request_urls: [], application_config: {host: Faker::Lorem.word} })
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:application_config, :datatype_mismatch)
    error = response.errors.where(:application_config).first
    expect(error.options).to eq({ code: :missing_field, expected_data_type: String, nested_field: :host_name })
  end

  it 'should allow integer string in connection_id' do
    response = described_class.new({ application_type: 'github', connection_id: '1', entity_type: 'pull-requests', pull_request_urls: ['https://github.com/pull/22'], application_config: { org_name: Faker::Lorem.word, repo: Faker::Lorem.word } })
    expect(response).to be_valid
  end

  it 'should not allow non integer string in connection_id' do
    response = described_class.new({ application_type: 'github', connection_id: 'a', entity_type: 'pull-requests', pull_request_urls: ['https://github.com/pull/22'], application_config: { org_name: Faker::Lorem.word, repo: Faker::Lorem.word } })
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:connection_id, :datatype_mismatch)
  end

  it 'should not allow nil value in pipeline_run_url' do
    response = described_class.new({ application_type: 'azure_devops', connection_id: rand(1..100), entity_type: 'pipeline_run', pipeline_run_url: nil, application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word } })
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:pipeline_run_url, :blank)
  end

  it 'should not allow non url string in pipeline_run_url' do
    response = described_class.new({ application_type: 'azure_devops', connection_id: rand(1..100), entity_type: 'pipeline_run', pipeline_run_url: 'test', application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word } })
    expect(response).not_to be_valid
    expect(response.errors).to be_of_kind(:pipeline_run_url, :invalid_format)
  end
end
