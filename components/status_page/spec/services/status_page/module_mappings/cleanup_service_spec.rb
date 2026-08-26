# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe StatusPage::ModuleMappings::CleanupService, type: :service do
  # Test double class to test the abstract base class
  let(:test_service_class) do
    Class.new(StatusPage::ModuleMappings::CleanupService) do
      def module_type_value
        StatusPage::Constants::MODULE_TYPES[:'Helpdesk::Ticket']
      end

      def nullify_refs(module_ids)
        # Test implementation - do nothing
      end
    end
  end

  let(:status_page_id) { Faker::Number.number(digits: 8).to_i }

  before do
    @account.features.status_page.create
  end

  describe 'BATCH_SIZE constant' do
    it 'defines BATCH_SIZE as 300' do
      expect(described_class::BATCH_SIZE).to eq(300)
    end
  end

  describe '#initialize' do
    it 'sets status_page_id when provided' do
      service = test_service_class.new(status_page_id: status_page_id)
      expect(service.send(:status_page_id)).to eq(status_page_id)
    end

    it 'sets status_page_id to nil when not provided' do
      service = test_service_class.new(status_page_id: nil)
      expect(service.send(:status_page_id)).to be_nil
    end
  end

  describe 'abstract methods' do
    it 'raises NotImplementedError for module_type_value' do
      service = described_class.new(status_page_id: status_page_id)
      expect { service.send(:module_type_value) }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError for nullify_refs' do
      service = described_class.new(status_page_id: nil)
      expect { service.send(:nullify_refs, [1, 2, 3]) }.to raise_error(NotImplementedError)
    end
  end
end
