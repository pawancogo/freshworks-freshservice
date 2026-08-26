# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe DevopsPlatform::DevopsService do

  before(:each) do
    @account.features.devops_platform.create
    @account.reset_feature_from_cache_variable
  end

  describe '#call' do
    before(:each) do
      allow_any_instance_of(DevopsPlatform::PullRequestService).to receive(:call)
      allow_any_instance_of(DevopsPlatform::WorkItemService).to receive(:call)
      @change = @account.itil_changes.first
      @change_id = @change.id
    end

    context 'Pull Requests' do

      before(:each) do
        @entity_type = ::DevopsPlatform::Constants::PULL_REQUEST
      end

      it 'When we try to associate Pull request to a change' do
        expect_any_instance_of(DevopsPlatform::PullRequestService).to receive(:initialize).with(:associate, @change_id, {entity_type: @entity_type})
        described_class.call(:associate, @change_id, {entity_type: @entity_type})
      end

      it 'When we try to disassociate Pull request to a change' do
        expect_any_instance_of(DevopsPlatform::PullRequestService).to receive(:initialize).with(:disassociate, @change_id, {entity_type: @entity_type, entity: @change})
        described_class.call(:disassociate, @change_id, {entity_type: @entity_type, entity: @change})
      end

      it 'When we try to list Pull requests associated to a change' do
        expect_any_instance_of(DevopsPlatform::PullRequestService).to receive(:initialize).with(:index, @change_id, {entity_type: @entity_type})
        described_class.call(:index, @change_id, {entity_type: @entity_type})
      end
    end

    context 'Work Items' do

      before(:each) do
        @entity_type = ::DevopsPlatform::Constants::WORK_ITEM
      end

      it 'When we try to associate Work Item to a change' do
        expect_any_instance_of(DevopsPlatform::WorkItemService).to receive(:initialize).with(:associate, @change_id, {entity_type: @entity_type})
        described_class.call(:associate, @change_id, {entity_type: @entity_type})
      end

      it 'When we try to disassociate Work Item to a change' do
        expect_any_instance_of(DevopsPlatform::WorkItemService).to receive(:initialize).with(:disassociate, @change_id, {entity_type: @entity_type, entity: @change})
        described_class.call(:disassociate, @change_id, {entity_type: @entity_type, entity: @change})
      end

      it 'When we try to index Work Item to a change' do
        expect_any_instance_of(DevopsPlatform::WorkItemService).to receive(:initialize).with(:index, @change_id, {entity_type: @entity_type})
        described_class.call(:index, @change_id, {entity_type: @entity_type})
      end
    end

    context 'Pipeline Run' do
      before(:each) do
        @entity_type = ::DevopsPlatform::Constants::PIPELINE_RUN
      end
      it 'should associate Pipeline Run to a change' do
        expect(DevopsPlatform::AssociateEntityService).to receive(:call)
        expect_any_instance_of(DevopsPlatform::PipelineRunService).to receive(:initialize).with(:associate, @change_id, { entity_type: @entity_type }).and_call_original
        described_class.call(:associate, @change_id, { entity_type: @entity_type })
      end

      it 'should disassociate Pipeline Run to a change' do
        expect(DevopsPlatform::DisassociateEntityService).to receive(:call)
        expect_any_instance_of(DevopsPlatform::PipelineRunService).to receive(:initialize).with(:disassociate, @change_id, { entity_type: @entity_type, entity: @change }).and_call_original
        described_class.call(:disassociate, @change_id, { entity_type: @entity_type, entity: @change })
      end

      it 'should return index Pipeline Runs of a change' do
        expect(DevopsPlatform::ListAssociatedEntityService).to receive(:call)
        expect_any_instance_of(DevopsPlatform::PipelineRunService).to receive(:initialize).with(:index, @change_id, { entity_type: @entity_type }).and_call_original
        described_class.call(:index, @change_id, { entity_type: @entity_type })
      end
    end
  end
end
