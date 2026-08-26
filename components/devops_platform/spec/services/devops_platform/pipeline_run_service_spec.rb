# frozen_string_literal: true
require DevopsPlatform::Engine.root.join('spec', 'spec_helper')

RSpec.describe DevopsPlatform::PipelineRunService do
  let(:args) do
    {
      application_type: 'azure_devops',
      connection_id: 1,
      pipeline_run_url: Faker::Internet.url,
      entity_type: 'pipeline_run',
      application_config: { org_name: Faker::Lorem.word, project: Faker::Lorem.word }
    }
  end
  let(:change_id) { Faker::Number.number(digits: 10) }
  let(:change) { Account.current.itil_changes.first }

  before do
    allow_any_instance_of(DevopsPlatform::ProxyService).to receive(:perform).and_return(true)
  end

  context 'associate' do

    let(:action) { :associate }

    it 'should execute call method of DevopsPlatform::AssociateEntityService' do
      expect_any_instance_of(DevopsPlatform::AssociateEntityService).to receive(:call)
      described_class.call(action, change_id, args)
    end

    it 'should call associate_pipeline_run_payload method' do
      expect_any_instance_of(DevopsPlatform::PipelineRunService).to receive(:associate_pipeline_run_payload).and_call_original
      described_class.call(action, change_id, args)
    end

    it 'should return valid payload for request' do
      payload = described_class.new(action, change_id, args).send(:associate_pipeline_run_payload)
      expect(payload).to eq({
                              application_type: 'azure_devops',
                              connection_id: 1,
                              associate_urls: [args[:pipeline_run_url]],
                              associate_entity_type: 'pipeline_run',
                              entity_id: change_id,
                              application_config: args[:application_config]
                            })
    end
  end

  context 'disassociate' do

    let(:action) { :disassociate }

    it 'should execute call method of DevopsPlatform::DisassociateEntityService' do
      expect_any_instance_of(DevopsPlatform::DisassociateEntityService).to receive(:call)
      described_class.call(action, change_id, args)
    end

    it 'should call disassociate_pipeline_run_payload method' do
      expect_any_instance_of(DevopsPlatform::PipelineRunService).to receive(:disassociate_pipeline_run_payload).and_call_original
      allow_any_instance_of(DevopsPlatform::DisassociateEntityService).to receive(:call).and_return(nil)
      described_class.call(action, change_id, args.merge(entity: change))
    end

    it 'should return valid payload for request' do
      args1 = args.merge(disassociate_ids: [Faker::Number.number(digits: 10)], entity: change)
      payload = described_class.new(action, change_id, args1).send(:disassociate_pipeline_run_payload)
      expect(payload).to eq({
                              disassociate_entity_type: 'pipeline_run',
                              disassociate_ids: args1[:disassociate_ids],
                              entity_id: change_id,
                              entity: change
                            })

    end
  end

  context 'list' do

    let(:action) { :index }

    it 'should execute call method of DevopsPlatform::ListAssociatedEntityService' do
      expect_any_instance_of(DevopsPlatform::ListAssociatedEntityService).to receive(:call)
      described_class.call(action, change_id, args)
    end

    it 'should call index_pipeline_run_payload method' do
      expect_any_instance_of(DevopsPlatform::PipelineRunService).to receive(:index_pipeline_run_payload).and_call_original
      described_class.call(action, change_id, args)
    end

    it 'should return valid payload for request' do
      payload = described_class.new(action, change_id, args).send(:index_pipeline_run_payload)
      expect(payload).to eq({
                              action: action,
                              type: 'pipeline_run',
                              entity_id: change_id.to_i,
                              page: nil,
                              per_page: nil
                            })
    end
  end
end
