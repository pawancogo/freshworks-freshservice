# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::RequestedForConditionsConfiguration, instance_management: true do
  it 'should export requested for configuration' do
    cond_department = Account.current.departments.reorder('id').first
    cond_location = Account.current.cmdb_locations.reorder('id').first
    dd = {id: cond_department.id, name: cond_department.name}
    ld = {id: cond_location.id}
    ::Config.requested_for = build_configuration(inc_dep_cond: 1, inc_loc_cond: 1, department_details: dd, location_details: ld)
    cnf = ::Config.find_by(account_id: Account.current.id, config_type: ::Config::TYPES[:requested_for])
    test_instance = InstanceManagement::Modules::RequestedForConditionsConfiguration.new

    r = test_instance.export(cnf)

    cond_str = r.dig(:config, 'requested_for', 'conditions')
    expect(cond_str).to be_truthy
    expect(cond_str.include?(cond_department.api_name)).to be_truthy
    expect(cond_str.include?(cond_location.api_name)).to be_truthy
  end

  it 'should import requested for configuration' do
    cond_department = Account.current.departments.reorder('id').first
    cond_location = Account.current.cmdb_locations.reorder('id').first
    dd = {id: Faker::Number.number(digits: 5), name: Faker::Lorem.characters(number: 5)}
    ld = {id: Faker::Number.number(digits: 5)}
    ::Config.requested_for = build_configuration(inc_dep_cond: 1, inc_loc_cond: 1, department_details: dd, location_details: ld)
    cnf = ::Config.find_by(account_id: Account.current.id, config_type: ::Config::TYPES[:requested_for])

    dd = {id: cond_department.api_name, name: cond_department.name}
    ld = {id: ::InstanceManagement::Utils.apply_not_transformed_mark(cond_location.id)}
    exp = {config_type: ::Config::TYPES[:requested_for],
      config: build_configuration(inc_dep_cond: 1, inc_loc_cond: 1, department_details: dd, location_details: ld)}

    test_instance = InstanceManagement::Modules::RequestedForConditionsConfiguration.new

    test_instance.import(cnf, ::Config::TYPES[:requested_for], exp, {})

    cnf.reload
    cond_str = cnf.config.dig('requested_for', 'conditions')
    expect(cond_str).to be_truthy
    expect(cond_str.include?(cond_department.id.to_s)).to be_truthy
    expect(cond_str.include?(cond_location.id.to_s)).to be_truthy
  end

  it 'should fetch requested for configuration by api_name' do
    cond_department = Account.current.departments.reorder('id').first
    cond_location = Account.current.cmdb_locations.reorder('id').first
    api_name = ::Config::TYPES[:requested_for].to_s
    dd = {id: cond_department.id, name: cond_department.name}
    ld = {id: cond_location.id}
    ::Config.requested_for = build_configuration(inc_dep_cond: 1, inc_loc_cond: 1, department_details: dd, location_details: ld)

    test_instance = InstanceManagement::Modules::RequestedForConditionsConfiguration.new

    r = test_instance.find_configs_by_api_names([api_name])

    expect(r[api_name]).to be_truthy
  end

  def build_configuration(**options)
    conds = []
    if options[:inc_dep_cond]
      di = options[:department_details][:id]
      dn = options[:department_details][:name]
      conds << {'name' => 'department_id', 'operator' => 'is', 'value' => di.to_s, 'display_name' => dn}
    end
    if options[:inc_loc_cond]
      li = options[:location_details][:id]
      conds << {'name' => 'location_id', 'operator' => 'is', 'value' => li.to_s}
    end
    {
      'requested_for' => {
        'conditions' => conds.to_json,
        'data_source' => '5',
        'override_config' => false,
        'api_config' => {}
      }
    }
  end
end
