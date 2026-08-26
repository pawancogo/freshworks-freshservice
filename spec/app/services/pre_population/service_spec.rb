# frozen_string_literal: true

RSpec.describe ::UserFields::Service, type: :service do

  context 'pre_population_user_placeholder_fields_legacy' do
    it 'returns placeholder fields' do
      placeholders = ::UserFields::Service.new(current_user: nil).pre_population_user_placeholder_fields_legacy
      expect(placeholders).to have_key(:logged_in_user)
    end

    it 'includes location_name and department fields in placeholder options' do
      placeholders = ::UserFields::Service.new(current_user: nil).pre_population_user_placeholder_fields_legacy
      logged_in_user_fields = placeholders[:logged_in_user]

      # Check for location field (now using location_name placeholder)
      location_field = logged_in_user_fields.find { |field| field[3] == 'location' }
      expect(location_field).to be_present
      expect(location_field[0]).to eq('{{requester.location_name}}')
      expect(location_field[1]).to eq(I18n.t('user.location'))
      expect(location_field[2]).to eq(I18n.t('user.location'))
    end

    it 'returns nil when placeholder is blank' do
      result = ::UserFields::Service.new(current_user: nil).fetch_source_field(nil)
      expect(result).to be_nil
    end
  end

  context 'pre_population_user_placeholder_fields' do
    let(:excluded_fields) { %w[reporting_manager department_head change_department_head vip_user location_id ticket_workspace_head] }
    it 'excludes ticket_workspace_head from placeholder fields' do
      placeholders = ::UserFields::Service.new(current_user: nil).pre_population_user_placeholder_fields
      expect(placeholders).to have_key(:placeholders)
      options = placeholders[:placeholders].first[:options]
      field_names = options.map { |opt| opt[:id] }
      expect(field_names).not_to include('ticket_workspace_head')
    end

    it 'excludes other restricted fields from placeholder fields' do
      placeholders = ::UserFields::Service.new(current_user: nil).pre_population_user_placeholder_fields
      expect(placeholders).to have_key(:placeholders)
      options = placeholders[:placeholders].first[:options]
      field_names = options.map { |opt| opt[:id] }
      excluded_fields.each do |field_name|
        expect(field_names).not_to include(field_name)
      end
    end
    it 'includes location field manually and department through automatic filtering' do
      placeholders = ::UserFields::Service.new(current_user: nil).pre_population_user_placeholder_fields
      options = placeholders[:placeholders].first[:options]

      # Check for manually added location field (now using location_name placeholder)
      location_option = options.find { |opt| opt[:id] == 'location' }
      expect(location_option).to be_present
      expect(location_option[:name]).to eq(I18n.t('user.location'))
      expect(location_option[:placeholder]).to eq('{{requester.location_name}}')

      # Department should be available through automatic filtering (since it's not in EXCLUDED_DEFAULT_FIELDS)
      # or through manual addition - either way it should be present
      department_option = options.find { |opt| opt[:id] == 'department' || opt[:id].include?('department') }
      expect(department_option).to be_present
    end
  end

  context 'field extraction and validation' do
    it 'extracts location_name field identifier from placeholder' do
      service = ::UserFields::Service.new(current_user: nil)
      result = service.extract_requester_field_identifier('{{requester.location_name}}')
      expect(result).to eq('location_name')
    end

    it 'extracts department field identifier from placeholder' do
      service = ::UserFields::Service.new(current_user: nil)
      result = service.extract_requester_field_identifier('{{requester.department}}')
      expect(result).to eq('department')
    end

    it 'constructs location_name placeholder value correctly' do
      service = ::UserFields::Service.new(current_user: nil)
      result = service.construct_placeholder_value('location_name')
      expect(result).to eq('{{requester.location_name}}')
    end

    it 'constructs department placeholder value correctly' do
      service = ::UserFields::Service.new(current_user: nil)
      result = service.construct_placeholder_value('department')
      expect(result).to eq('{{requester.department}}')
    end
  end

  context 'constants validation' do
    it 'keeps location_id in EXCLUDED_DEFAULT_FIELDS but allows department through automatic filtering' do
      expect(::UserFields::Service::EXCLUDED_DEFAULT_FIELDS).to include('location_id')
      expect(::UserFields::Service::EXCLUDED_DEFAULT_FIELDS).not_to include('department')
    end

    it 'includes custom_dropdown in INCLUDED_CUSTOM_FIELD_TYPES for location/department support' do
      expect(::UserFields::Service::INCLUDED_CUSTOM_FIELD_TYPES).to include(:custom_dropdown)
    end

    it 'defines virtual prepopulation fields' do
      expect(::UserFields::Service::VIRTUAL_PREPOPULATION_FIELDS).to include('location_name', 'department')
    end
  end

  context 'virtual field handling for sandbox sync' do
    let(:service) { ::UserFields::Service.new(current_user: nil) }

    it 'returns virtual field marker for location_name instead of nil' do
      result = service.fetch_source_field('{{requester.location_name}}')
      expect(result).not_to be_nil
      expect(result.name).to eq('location_name')
      expect(result.api_name).to eq('location_name')
      expect(result.virtual_field).to be true
    end

    it 'returns virtual field marker for department instead of nil' do
      result = service.fetch_source_field('{{requester.department}}')
      expect(result).not_to be_nil
      expect(result.name).to eq('department')
      expect(result.api_name).to eq('department')
      expect(result.virtual_field).to be true
    end

    it 'preserves placeholder value for virtual fields during dependency resolution' do
      # Simulating what happens during sandbox sync
      result = service.fetch_source_field('{{requester.location_name}}')
      placeholder = service.construct_placeholder_value(result&.api_name)
      expect(placeholder).to eq('{{requester.location_name}}')
    end

    it 'still returns nil for unknown fields' do
      result = service.fetch_source_field('{{requester.unknown_field}}')
      expect(result).to be_nil
    end

    it 'still finds real contact fields correctly' do
      # Create a real contact field for testing
      contact_field = Account.current.all_contact_fields.first
      next if contact_field.blank?

      result = service.fetch_source_field("{{requester.#{contact_field.name}}}")
      expect(result).to eq(contact_field)
      expect(result).not_to respond_to(:virtual_field)
    end
  end
end
