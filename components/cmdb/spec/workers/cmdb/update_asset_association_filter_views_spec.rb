# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::UpdateAssetAssociationFilterViews do
    include Cmdb::CmdbTestHelper
    include Cmdb::AssetAssociationsTestHelper

    hardware_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
    let(:ci_type) { create_ci_type( {parent_ci_type: hardware_type.id, ancestry: hardware_type.id, ancestry_depth: hardware_type.ancestry_depth + 1 } ) }

    def personalised_column(field_id)
      FactoryBot.create(:personalised_columns_view, user_id: @agent.id, account_id: @account.id, data_set:  {'fields' => [{'name' => 'name', 'position' => 1}, {'type_field_id' => field_id, 'position' => 2}]} )
     end

    it 'should remove the disabled asset type field from agents config when ci_type is disabled' do
      asset_type = @account.ci_types.find(ci_type.id)
      ci_type_field = asset_type.ci_type_fields.create({ name: "#{(Time.now.to_f * 1000000).to_i.to_s}", label:  "#{(Time.now.to_f * 1000000).to_i.to_s}", field_type: 'default_text'})
      personalised_column(ci_type_field.id)
      Sidekiq::Testing.inline! do
        @account.ci_types.find(ci_type.id).update(disabled:1)
      end
      personalised_columns_view = Account.current.personalised_columns_views.find_by(filter_type_id: 9).data_set['fields'].each { |field| field.deep_symbolize_keys! }
      personalised_columns_view.select { |f| [ci_type_field.id].include?f[:type_field_id] }.should eql []
    end

    it 'should remove the deleted asset type field from agents config when ci_type is deleted' do
      ci_type = create_ci_type
      ci_type_field = create_ci_type_field({ci_type_id: ci_type.id})
      personalised_column(ci_type_field.id)
      Sidekiq::Testing.inline! do
        ci_type.destroy
      end
      personalised_columns_view = Account.current.personalised_columns_views.find_by(filter_type_id: 9).data_set['fields'].each { |field| field.deep_symbolize_keys! }
      personalised_columns_view.select { |f|  [ci_type_field.id].include?f[:type_field_id] }.should eql []
    end

    it 'should remove the deleted asset type field from agents config when ci_type_field is deleted' do
      ci_type_field = create_ci_type_field
      personalised_column(ci_type_field.id)
      Sidekiq::Testing.inline! do
        ci_type_field.destroy
      end
      personalised_columns_view = Account.current.personalised_columns_views.find_by(filter_type_id: 9).data_set['fields'].each { |field| field.deep_symbolize_keys! }
      personalised_columns_view.select { |f|  [ci_type_field.id].include?f[:type_field_id] }.should eql []
    end
  end
