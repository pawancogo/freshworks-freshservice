# frozen_string_literal: true
require_relative "../../spec_helper"

describe Change::ImpactedServiceAnalyser, "Automated Impacted Service Analyser" do
  include Itil::ChangeHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  it 'should associate services in forward relationship based on ci ids added' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    relationship_type = @account.relationship_types.sample
    relationship_type.downstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, ci.id, service.id)
    args = { assets_added: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.present?).to eq(true)
  end

  it 'should associate services in backward relationship based on ci ids added' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    relationship_type = @account.relationship_types.sample
    relationship_type.upstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, service.id, ci.id)
    args = { assets_added: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.present?).to eq(true)
  end

  it 'should remove services in forward relationship based on ci ids removed' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    change.update({ 'cmdb_requests_attributes' => { 'item_ids' => service.id.to_s, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service], 'added_by' => Cmdb::Request::ADDED_BY[:impacted_service_analyser] } })
    change.reload
    relationship_type = @account.relationship_types.sample
    relationship_type.downstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, ci.id, service.id)
    args = { assets_removed: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.where(item_id: service.id).present?).to eq(false)
  end

  it 'should remove services in backward relationship based on ci ids removed' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    change.update({ 'cmdb_requests_attributes' => { 'item_ids' => service.id.to_s, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service], 'added_by' => Cmdb::Request::ADDED_BY[:impacted_service_analyser] } })
    change.reload
    relationship_type = @account.relationship_types.sample
    relationship_type.upstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, service.id, ci.id)
    args = { assets_removed: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.where(item_id: service.id).present?).to eq(false)
  end

  it 'should handle refresh case' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    change.cmdb_requests_attributes = { 'item_ids' => ci.id.to_s }
    change.cmdb_requests_attributes = { 'item_ids' => service.id.to_s, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service], 'added_by' => Cmdb::Request::ADDED_BY[:impacted_service_analyser] }
    change.cmdb_requests.each { |request| request.save(validate: false) }
    change.reload
    described_class.new.perform({ id: change.id, refresh: true })
    expect(change.cmdb_impacted_service_requests.where(item_id: service.id).present?).to eq(false)
  end

  it 'should not add anything in case of exception' do
    allow_any_instance_of(described_class).to receive(:add_impacted_services).and_raise('Exception')
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    relationship_type = @account.relationship_types.sample
    relationship_type.upstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, service.id, ci.id)
    args = { assets_added: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.present?).to eq(false)
  end

  it 'should not add if the relationship item is not a config item' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    relationship_type = @account.relationship_types.sample
    relationship_type.upstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, @agent.id, ci.id, 'Agent')
    args = { assets_added: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.present?).to eq(false)
  end

  it 'should not do anything when removed if the relationship item is not a config item' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    relationship_type = @account.relationship_types.sample
    relationship_type.upstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, @agent.id, ci.id, 'Agent')
    args = { assets_removed: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.present?).to eq(false)
  end

  it 'should not add ci as impacted service if the forward relationship item is not a service item' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    ci2 = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    relationship_type = @account.relationship_types.sample
    relationship_type.downstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, ci.id, ci2.id)
    args = { assets_added: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.present?).to eq(false)
  end

  it 'should not add service if the impact direction is false' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    relationship_type = @account.relationship_types.sample
    relationship_type.downstream_impact = 'false'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, ci.id, service.id)
    args = { assets_added: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.present?).to eq(false)
  end

  it 'should not remove services if impact is false when cis removed' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    change.update({ 'cmdb_requests_attributes' => { 'item_ids' => service.id.to_s, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service], 'added_by' => Cmdb::Request::ADDED_BY[:impacted_service_analyser] } })
    change.reload
    relationship_type = @account.relationship_types.sample
    relationship_type.downstream_impact = 'false'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, ci.id, service.id)
    args = { assets_removed: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.where(item_id: service.id).present?).to eq(true)
  end

  it 'should not do anything if the impacted services is not already present' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    relationship_type = @account.relationship_types.sample
    relationship_type.downstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, ci.id, service.id)
    args = { assets_removed: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.where(item_id: service.id).present?).to eq(false)
  end

  it 'should do analysing even if the system user is nil' do
    allow_any_instance_of(Account).to receive(:system_user_from_cache).and_return(nil)
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    relationship_type = @account.relationship_types.sample
    relationship_type.downstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, ci.id, service.id)
    args = { assets_added: [ci.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.present?).to eq(true)
  end

  it 'should not remove impacted services if one asset is impacting and other one is not' do
    change = create_change
    ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
    ci2 = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
    relationship_type = @account.relationship_types.sample
    relationship_type.downstream_impact = 'true'
    relationship_type.save
    create_cmdb_ci_relationship(relationship_type.id, ci.id, service.id)
    create_cmdb_ci_relationship(relationship_type.id, ci2.id, service.id)
    args = { assets_added: [ci.id], assets_removed: [ci2.id], id: change.id }
    described_class.new.perform(args)
    expect(change.cmdb_impacted_service_requests.present?).to eq(true)
  end

  context 'business_impact_enhancements' do
    before do
      @change = create_change
      @ci = create_config_item({ ci_type_id: @account.ci_types.hardware.try(:id) })
      @relationship_type = @account.relationship_types.sample
      @relationship_type.downstream_impact = 'true'
      @relationship_type.save
    end

    let(:relationship_type) { @relationship_type }
    let(:ci) { @ci }
    let(:change) { @change }

    it 'should add multi level impacted services when adding an asset' do
      services = create_multi_level_services(@ci, 2)
      args = { assets_added: [ci.id], id: change.id }
      described_class.new.perform(args)
      expect(change.cmdb_impacted_service_requests.present?).to eq(true)
      expect(change.cmdb_impacted_service_requests.map(&:item_id)).to eq(services)
    end

    it 'should add 5 level impacted services when adding an asset' do
      services = create_multi_level_services(@ci)
      expect(services.size).to eq(5)
      args = { assets_added: [@ci.id], id: change.id }
      described_class.new.perform(args)
      expect(change.cmdb_impacted_service_requests.present?).to eq(true)
      expect(change.cmdb_impacted_service_requests.map(&:item_id)).to eq(services)
    end

    it 'should remove added 5 level impacted services if ci is removed' do
      services = create_multi_level_services(@ci)
      expect(services.size).to eq(5)
      args = { assets_added: [ci.id], id: change.id }
      described_class.new.perform(args)
      expect(change.cmdb_impacted_service_requests.present?).to eq(true)
      expect(change.cmdb_impacted_service_requests.map(&:item_id)).to eq(services)
      args = { assets_removed: [ci.id], id: change.id }
      described_class.new.perform(args)
      change.reload
      expect(change.cmdb_impacted_service_requests.present?).to eq(false)
    end

    it 'should not remove user added impacted services if ci is removed' do
      services = create_multi_level_services(@ci)
      expect(services.size).to eq(5)
      args = { assets_added: [ci.id], id: change.id }
      described_class.new.perform(args)
      expect(change.cmdb_impacted_service_requests.present?).to eq(true)
      expect(change.cmdb_impacted_service_requests.map(&:item_id)).to eq(services)
      change.reload
      service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
      change.update({ 'cmdb_requests_attributes' => { 'item_ids' => service.id.to_s, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service] } })
      change.reload
      args = { assets_removed: [ci.id], id: change.id }
      described_class.new.perform(args)
      change.reload
      expect(change.cmdb_impacted_service_requests.present?).to eq(true)
      expect(change.cmdb_impacted_service_requests.map(&:item_id)).to eq([service.id])
    end

    def create_multi_level_services(item, level = 5)
      services = []
      curr = item
      level.times do
        service = create_config_item({ ci_type_id: @account.ci_types.services.try(:id) })
        create_cmdb_ci_relationship(relationship_type.id, @ci.id, service.id)
        services << service.id
        curr = service
      end
      services
    end
  end
end
