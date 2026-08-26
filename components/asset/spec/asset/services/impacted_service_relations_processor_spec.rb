# frozen_string_literal: true
require_relative '../../spec_helper'

describe Asset::Services::ImpactedServiceRelationsProcessor do
  include Cmdb::CmdbTestHelper
  include Itil::ItilModuleHelper
  include Cmdb::ProductHelper
  include RolesHelper

  def form_arguments(*params)
    args = {}
    args[:account] = params[0]
    args[:root] = params[1]
    args[:level] = params[2]
    args[:node_type] = params[3]
    args[:current_user] = params[4]
    args[:max_result_count] = params[5]
    args
  end

  def check_expected_services(services, expected_services)
    received_services = []
    services.map { |service| received_services << service[:asset_id] }
    expect(received_services.sort).to eq expected_services
  end

  def create_assets(max_limit, ci_type)
    assets = []
    (0..max_limit).each do |index|
      assets << create_config_item({name: "A#{index}", ci_type_id: ci_type})
    end
    assets
  end

  def build_assets(max_limit)
    create_assets(max_limit, @account.ci_types.hardware)
  end

  def build_services(max_limit)
    create_assets(max_limit, @account.ci_types.services)
  end

  def create_test_relationship_type!(account, name_prefix, additional_info)
    account.relationship_types.create!(
      forward_relationship: "#{name_prefix}_fwd_#{SecureRandom.hex(8)}",
      backward_relationship: "#{name_prefix}_bwd_#{SecureRandom.hex(8)}",
      additional_info: additional_info
    )
  end

  context 'Relationship Network with assets only and no circular relationship present' do
    before do
      @account.make_current
      @account.reload
      # creating asset test nodes
      @assets = build_assets(6)
      @services = build_services(5)

      us_impact_relationship_one = create_test_relationship_type!(@account, 'isrp_us1', {'upstream_impact' => true, 'downstream_impact' => false})
      us_impact_relationship_two = create_test_relationship_type!(@account, 'isrp_us2', {'upstream_impact' => true, 'downstream_impact' => false})
      us_impact_relationship_three = create_test_relationship_type!(@account, 'isrp_us3', {'upstream_impact' => true, 'downstream_impact' => false})
      ds_impact_relationship_one = create_test_relationship_type!(@account, 'isrp_ds1', {'upstream_impact' => false, 'downstream_impact' => true})
      ds_impact_relationship_two = create_test_relationship_type!(@account, 'isrp_ds2', {'upstream_impact' => false, 'downstream_impact' => true})
      ds_impact_relationship_three = create_test_relationship_type!(@account, 'isrp_ds3', {'upstream_impact' => false, 'downstream_impact' => true})
      us_ds_impact_relationship = create_test_relationship_type!(@account, 'isrp_usds', {'upstream_impact' => true, 'downstream_impact' => true})

      # forming downstream relationships
      @assets[0].ci_relationships.create!(secondary: @services[0], relationship_id: us_impact_relationship_one.id)
      @assets[1].ci_relationships.create!(secondary: @services[1], relationship_id: ds_impact_relationship_one.id)
      @assets[2].ci_relationships.create!(secondary: @services[2], relationship_id: us_ds_impact_relationship.id)
      @assets[3].ci_relationships.create!(secondary: @services[4], relationship_id: ds_impact_relationship_two.id)
      @assets[4].ci_relationships.create!(secondary: @assets[5], relationship_id: ds_impact_relationship_three.id)
      @services[0].ci_relationships.create!(secondary: @assets[2], relationship_id: us_impact_relationship_one.id)
      @services[1].ci_relationships.create!(secondary: @assets[3], relationship_id: ds_impact_relationship_one.id)
      @services[2].ci_relationships.create!(secondary: @services[3], relationship_id: ds_impact_relationship_one.id)
      @services[3].ci_relationships.create!(secondary: @assets[6], relationship_id: ds_impact_relationship_two.id)

      # forming upstream relationships
      @assets[5].reverse_ci_relationships.create!(primary: @assets[3], relationship_id: us_ds_impact_relationship.id)
      @services[0].reverse_ci_relationships.create!(primary: @assets[2], relationship_id: ds_impact_relationship_two.id)
      @assets[6].reverse_ci_relationships.create!(primary: @services[0], relationship_id: us_impact_relationship_two.id)
      @services[4].reverse_ci_relationships.create!(primary: @services[5], relationship_id: us_impact_relationship_two.id)
      @services[2].reverse_ci_relationships.create!(primary: @services[5], relationship_id: us_impact_relationship_three.id)
      @services[1].reverse_ci_relationships.create!(primary: @assets[4], relationship_id: us_impact_relationship_three.id)
    end

    it 'should be empty when asset has no impacting relations' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[0], 5, @asset1.class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 0
    end

    it 'should return impacted assets upto level 5' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[1], 5, @assets[1].class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 3
      expected_services = [@services[1].id, @services[4].id, @services[5].id].sort
      check_expected_services(services, expected_services)
    end

    it 'should return impacted services restricted to supplied levels' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[2], 2, @assets[2].class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 4
      expected_services = [@services[3].id, @services[2].id, @services[0].id, @services[5].id].sort
      check_expected_services(services, expected_services)
    end

    it 'should return impacted services when service is passed as root' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @services[2], 5, @assets[2].class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 4
      expected_services = [@services[3].id, @services[0].id, @services[5].id, @services[2].id].sort
      check_expected_services(services, expected_services)
    end

    it 'should return impacted services when service is passed as root restricted to max result size' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @services[2], 5, @assets[2].class.to_s, nil, 2))
      services = isrp.find_impacted_services
      services.length.should eql 2
      expected_services = [@services[3].id, @services[2].id].sort
      check_expected_services(services, expected_services)
    end

    it 'should return empty when no module object is passed' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, nil, 2, @assets[0].class.to_s))
      services = isrp.find_impacted_services
      services.present?.should eql false
    end
  end

  context 'Relationship Network with assets circular relationship present' do
    before do
      @account.make_current
      @account.reload
      # creating asset test nodes
      @assets = build_assets(3)
      @services = build_services(2)

      us_impact_relationship = create_test_relationship_type!(@account, 'isrp_circ_us', {'upstream_impact' => true, 'downstream_impact' => false})
      non_us_ds_impact_relationship = create_test_relationship_type!(@account, 'isrp_circ_neutral', {'upstream_impact' => false, 'downstream_impact' => false})

      # forming circular relationships
      @assets[0].reverse_ci_relationships.create!(primary: @services[0], relationship_id: us_impact_relationship.id)
      @assets[1].reverse_ci_relationships.create!(primary: @services[1], relationship_id: us_impact_relationship.id)
      @assets[2].reverse_ci_relationships.create!(primary: @services[2], relationship_id: us_impact_relationship.id)
      @services[0].reverse_ci_relationships.create!(primary: @assets[1], relationship_id: us_impact_relationship.id)
      @services[1].reverse_ci_relationships.create!(primary: @assets[2], relationship_id: us_impact_relationship.id)
      @services[2].reverse_ci_relationships.create!(primary: @assets[0], relationship_id: us_impact_relationship.id)
      @assets[3].reverse_ci_relationships.create!(primary: @services[0], relationship_id: non_us_ds_impact_relationship.id)
    end

    it 'should be empty when asset has no impacting relations' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[3], 5, @assets[3].class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 0
    end

    it 'should return impacted assets upto level 5' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[0], 5, @assets[0].class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 3
      expected_services = [@services[1].id, @services[0].id, @services[2].id].sort
      check_expected_services(services, expected_services)
    end

    it 'should return impacted assets restricted to supplied levels' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[0], 3, @assets[0].class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 2
      expected_services = [@services[0].id, @services[1].id].sort
      check_expected_services(services, expected_services)
    end

    it 'should return impacted assets skipping the deleted nodes path for config_item' do
      @assets[1].update!(deleted: true)
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[0], 3, @assets[0].class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 1
      expected_services = [@services[0].id].sort
      check_expected_services(services, expected_services)
    end

    it 'should return impacted assets skipping the disabled nodes path for config_item' do
      @assets[1].update_columns(disabled: true)
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[0], 3, @assets[0].class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 1
      expected_services = [@services[0].id].sort
      check_expected_services(services, expected_services)
    end
  end

  context 'Relationship Network with agents in relation' do
    before do
      @account.make_current
      @account.reload
      # creating agent
      @agent1 = add_agent_to_account(@account, {first_name: 'testing1', last_name: 'testing1lname', email: Faker::Internet.email,
                                                                                              active: 1, role: 1 })
      # creating asset test nodes
      @assets = build_assets(2)
      @services = build_services(2)

      us_impact_relationship = create_test_relationship_type!(@account, 'isrp_agent_us', {'upstream_impact' => true, 'downstream_impact' => false})
      non_us_ds_impact_relationship = create_test_relationship_type!(@account, 'isrp_agent_neutral', {'upstream_impact' => false, 'downstream_impact' => false})

      # forming circular relationships
      @assets[0].reverse_ci_relationships.create!(primary: @services[0], relationship_id: us_impact_relationship.id)
      @assets[1].reverse_ci_relationships.create!(primary: @services[1], relationship_id: us_impact_relationship.id)
      @agent1.reverse_ci_relationships.create!(primary: @services[2], relationship_id: us_impact_relationship.id)
      @services[0].reverse_ci_relationships.create!(primary: @assets[1], relationship_id: us_impact_relationship.id)
      @services[1].reverse_ci_relationships.create!(primary: @agent1, relationship_id: us_impact_relationship.id)
      @services[2].reverse_ci_relationships.create!(primary: @assets[1], relationship_id: us_impact_relationship.id)
      @assets[2].reverse_ci_relationships.create!(primary: @services[0], relationship_id: non_us_ds_impact_relationship.id)
    end

    it 'should skip the agent path when node type asset is given and with restricted level' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[1], 3, @assets[2].class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 1
      expected_services = [@services[1].id].sort
      check_expected_services(services, expected_services)
    end

    it 'should skip the agent path when node type asset is given and without level restrictions' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[0], 5, @assets[1].class.to_s))
      services = isrp.find_impacted_services
      services.length.should eql 2
      expected_services = [@services[1].id, @services[0].id].sort
      check_expected_services(services, expected_services)
    end

    it 'should not skip the agent path when node type asset is not given and without level restrictions' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[0], 5))
      services = isrp.find_impacted_services
      services.length.should eql 3
      expected_services = [@services[1].id, @services[0].id, @services[2].id].sort
      check_expected_services(services, expected_services)
    end
  end

  context 'Validate Result pattern' do
    before do
      @account.make_current
      @account.reload
      # creating agent
      @agent1 = add_agent_to_account(@account, {first_name: 'testing1', last_name: 'testing1lname', email: Faker::Internet.email,
                                                active: 1, role: 1 })
      # creating asset test nodes
      @assets = build_assets(2)
      @services = build_services(2)

      us_impact_relationship = create_test_relationship_type!(@account, 'isrp_result_us', {'upstream_impact' => true, 'downstream_impact' => false})
      non_us_ds_impact_relationship = create_test_relationship_type!(@account, 'isrp_result_neutral', {'upstream_impact' => false, 'downstream_impact' => false})

      # forming circular relationships
      @assets[0].reverse_ci_relationships.create!(primary: @services[0], relationship_id: us_impact_relationship.id)
      @assets[1].reverse_ci_relationships.create!(primary: @services[1], relationship_id: us_impact_relationship.id)
      @agent1.reverse_ci_relationships.create!(primary: @services[2], relationship_id: us_impact_relationship.id)
      @services[0].reverse_ci_relationships.create!(primary: @assets[1], relationship_id: us_impact_relationship.id)
      @services[1].reverse_ci_relationships.create!(primary: @agent1, relationship_id: us_impact_relationship.id)
      @services[2].reverse_ci_relationships.create!(primary: @assets[1], relationship_id: us_impact_relationship.id)
      @assets[2].reverse_ci_relationships.create!(primary: @services[0], relationship_id: non_us_ds_impact_relationship.id)
    end

    it 'should return result in expected template' do
      isrp = Asset::Services::ImpactedServiceRelationsProcessor.new(form_arguments(Account.current, @assets[0], 5))
      User.reset_current
      services = isrp.find_impacted_services
      services.each do |service|
        expect(service[:asset_id]).to be_a_kind_of(Integer)
        expect(service[:display_id]).to be_a_kind_of(Integer)
        expect(service[:display_name]).to be_a_kind_of(String)
        expect(service[:asset_type_name]).to be_a_kind_of(String)
        expect(service[:asset_type_id]).to be_a_kind_of(Integer)
        expect(service[:asset_type_ref_id]).to be_a_kind_of(Integer)
        expect(service).not_to have_key(:asset_permission)
      end
      expect(services[0][:level_from_root]).to be 1
      expect(services[1][:level_from_root]).to be 3
      expect(services[2][:level_from_root]).to be 5
    end

  end

end
