# frozen_string_literal: true

describe Itil::Product do

  include Cmdb::ProductHelper

  let(:hardware_type) { @account.ci_types.hardware }
  let(:product) { create_itil_product }

  context 'Push associated assets to central on product update' do

    before do
      test_config_item = FactoryBot.build(:cmdb_config_item,
                                           name: Faker::Lorem.characters(number: 30),
                                           impact: "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
                                           asset_tag: 'ASSET-20',
                                           ci_type_id: @account.ci_types.hardware.id,
                                           level_field_attributes: { "product_#{hardware_type.id}" => "#{product.id}",
                                                                     "acquisition_date_#{hardware_type.id}_date" => (Time.zone.today + 1.year).strftime('%d-%m-%Y'),
                                                                     "acquisition_date_#{hardware_type.id}_time" => Time.zone.now.strftime('%H:%M'),
                                                                     "warranty_expiry_date_#{hardware_type.id}_date" => (Time.zone.today + 1.year).strftime('%d-%m-%Y'),
                                                                     "warranty_expiry_date_#{hardware_type.id}_time" => Time.zone.now.strftime('%H:%M'),
                                                                     "asset_state_#{hardware_type.id}" => '1',
                                                                     "last_audit_date_#{hardware_type.id}_date" => (Time.zone.today + 1.year).strftime('%d-%m-%Y'),
                                                                     "last_audit_date_#{hardware_type.id}_time" => Time.zone.now.strftime('%H:%M')
                                           },
                                           account_id: @account.id)
      test_config_item.save
    end

    it 'should enqueue job to push assets to central when observed attributes of product is changed' do
      Sidekiq::Testing.fake! do
        expect { product.update(name: "updated_name_#{Time.zone.now.to_i}") }.to change(AssociatedEntitiesCentralPush.jobs, :size).by(1)
      end
    end

    it 'should not enqueue update asset indices job when observed attributes of product is not changed' do
      Sidekiq::Testing.fake! do
        expect { product.update(status: 1) }.to change(AssociatedEntitiesCentralPush.jobs, :size).by(0)
      end
    end

    it 'should execute the public method on the config_item if push_to_central_v2 is public and defined' do
      Sidekiq::Testing.inline! do
        expect_any_instance_of(Cmdb::ConfigItem).to receive(:push_to_central_v2)
        product.update(name: "updated_name_#{Time.zone.now.to_i}")
      end
    end
  end
  context 'when send_to_esv2_and_central is called on Product' do
    it 'sends common Uuid to both search and central' do
      new_product = create_itil_product
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        new_product.send_to_esv2_and_central
        search_uuid = SearchV2::SearchPoller.jobs.first['args'][0]['uuid'].split('-').first
        central_uuid = FreshPipe.jobs.first['args'][0]['params']['event_uuid']
        expect(central_uuid).to eq(search_uuid)
      end
    end
  end

  describe '.search' do
    let(:account_id) { @account.id }
    let(:search_string) { 'test product' }
    let(:page) { 1 }
    let(:per_page) { 30 }

    context 'when ar_results is false and results are not empty' do
      it 'returns elasticsearch results directly without converting to ActiveRecord relation' do
        test_product = create_itil_product(name: 'Test Product for Search')
        mock_results = [test_product]
        expect_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(mock_results)
        result = Itil::Product.search(account_id, search_string, page, nil, per_page, false)
        expect(result).to eq(mock_results)
        expect(result).to be_an(Array)
        expect(result).not_to be_an(ActiveRecord::Relation)
      end
    end

    context 'when ar_results is true and results are not empty' do
      it 'returns ActiveRecord relation created from elasticsearch results' do
        test_product = create_itil_product(name: 'Test Product for AR Search')
        mock_results = [test_product]
        expect_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(mock_results)
        result = Itil::Product.search(account_id, search_string, page, nil, per_page, true)
        expect(result).to be_an(ActiveRecord::Relation)
        expect(result.to_a.map(&:id)).to include(test_product.id)
      end
    end
  end
end
