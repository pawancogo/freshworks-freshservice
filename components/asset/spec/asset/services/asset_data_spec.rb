# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Asset::Services::AssetData do
  include Cmdb::CmdbTestHelper
  include WorkspaceHelper
  include Cmdb::ProductHelper

  let_it_be(:asset) { create_config_item }

  it 'should return nil if asset is not found' do
    asset_data = Asset::Services::AssetData.new({}).call
    expect(asset_data).to be_nil
  end

  context '#asset_values' do
    before(:each) do
      @fields_hash = Asset::FieldsWrapper.new.asset_overview_fields
    end

    it 'should empty response if fields hash not provided' do
      asset_data = Asset::Services::AssetData.new({ asset: asset }).call
      expect(asset_data).to eql({})
    end

    it 'should  return the root field values with selected fields hash' do
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, is_translate: true }).call
      expect(asset_data['name']).to eql(asset.name)
    end

    it 'should  return the root field values with sources field' do
      probe = Cmdb::ConfigItemSource.find_by(value: 'Discovery Probe')
      agent = Cmdb::ConfigItemSource.find_by(value: 'Discovery Agent')
      asset.source_mappings.create(source_id: probe.choice_id)
      asset.source_mappings.create(source_id: agent.choice_id)
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: Asset::FieldsWrapper.new.asset_overview_fields, is_translate: true }).call
      expect(asset_data['sources']).to eql('Discovery Probe, Discovery Agent, User')
    end

    it 'should return the date_only field value in the expected format' do
      asset.update(end_of_life: DateTime.parse('28-12-2023'))
      expected_end_of_life = asset.end_of_life.strftime('%d %b, %Y')
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, is_translate: true, date_only_format: { format: :short_day_separated, include_year: true }}).call
      expect(asset_data['end_of_life']).to eql(expected_end_of_life)
    end

    it 'should return nil/-- for empty field values with respec to field type' do
      asset.update({asset_tag: nil, end_of_life: nil})
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, is_translate: true, date_only_format: { format: :short_day_separated, include_year: true }}).call
      expect(asset_data['asset_tag']).to be_nil
      expect(asset_data['end_of_life']).to be_nil
    end

    it 'should return field value when date_only_format is not provided' do
      asset.update(end_of_life: DateTime.parse('28-12-2023'))
      expected_end_of_life = asset.end_of_life
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, date_format: { format: :export_date_with_time }}).call
      expect(asset_data['end_of_life']).to eql(expected_end_of_life)
    end

    it 'should return field value when date_format is not provided' do
      asset.update(created_at: DateTime.parse('2023-09-15 08:00:45'))
      expected_created_at = asset.created_at
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, date_only_format: { format: :short_day_separated }}).call
      expect(asset_data['created_at']).to eql(expected_created_at)
    end

    it 'should format impact and discovery sources field values' do
      asset.update(author_type: 'Itil::Probe')
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, is_translate: true }).call
      expect(asset_data['impact']).to eql(I18n.t(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[asset.impact]))
      expect(asset_data['author_type']).to eql(asset.created_by_source)
    end

    it 'should return tranlsated value for boolean property if translation is enabled' do
      current_locale = I18n.locale
      I18n.locale = :de
      asset.update(is_discovery_enabled: false)
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, is_translate: true }).call
      expect(asset_data['is_discovery_enabled']).to eql('Nein')
    ensure
      I18n.locale = current_locale
    end

    it 'should return english text for boolean property if translation is not enabled' do
      asset.update(is_discovery_enabled: true)
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash }).call
      expect(asset_data['is_discovery_enabled']).to eql('Yes')
    end

    it 'should not capitalize customer provided value' do
      asset.update(asset_tag: 'lower case value')
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, is_translate: true }).call
      expect(asset_data['asset_tag']).to eql('lower case value')
    end

    it 'should return the profile link for user source data' do
      user = add_new_user(@account)
      user.make_current
      asset.update({ last_updated_source: 'User', last_updated_source_id: user.id })
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, is_translate: true }).call
      expect(asset_data['last_updated_source_id'][:value]).to eql(user.deactivated_name_with_crown_without_suffix)
      expect(asset_data['last_updated_source_id'][:href]).to eql("/users/#{user.id}")
    ensure
      User.reset_current
    end

    it 'should fetch created by - user' do
      user = add_new_user(@account)
      asset.update({ author_type: 'User', author_id: user.id })
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, is_translate: true }).call
      expect(asset_data['author_id'][:value]).to eql(user.deactivated_name_with_crown_without_suffix)
      expect(asset_data['author_id'][:href]).to eql("/users/#{user.id}")
    end

    it 'should send nil in created by - user if user is not found' do
      max_id = User.order(:id).last.id.to_i + 1
      asset.update({ author_type: 'User', author_id: max_id })
      asset_data = Asset::Services::AssetData.new({ asset: asset, fields: @fields_hash, is_translate: true }).call
      expect(asset_data['author_id']).to be_nil
    end
  end

end
