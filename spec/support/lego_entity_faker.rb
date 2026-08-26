# frozen_string_literal: true

require 'securerandom'

class LegoEntityFaker
  class LegoFieldFaker
    include Itil::BusinessObject::BoConstants

    # Suffix keeps names unique across sibling LEGO fields on one entity (short Faker words collide often).
    UNIQUE_NAME_SUFFIX_HEX_BYTES = 4

    def initialize(field_type)
      @field_type = field_type
    end

    def create_field(field_options = nil)
      field_params = fetch_field_params(field_options)
      field = Lego::LegoEntityField.new(field_params)
      field.id = SecureRandom.hex
      field
    end

    def fetch_field_params(field_options = nil)
      base = Faker::Lorem.word.downcase
      uniq = SecureRandom.hex(UNIQUE_NAME_SUFFIX_HEX_BYTES)
      name = "#{base}_#{uniq}"
      opts = field_options.nil? ? fetch_field_options : field_options
      field_params = {
        name: name,
        label: name,
        required: true,
        type: FIELD_TYPES[@field_type],
        filterable: true,
        visible: true,
        editable: false,
        searchable: true,
        deleted: false,
        field_options: opts
      }
      field_params[:related_entity_id] = opts['related_entity_id'] if @field_type.eql?(:relationship)
      field_params
    end

    def fetch_field_options
      case @field_type
      when :auto_complete
        {
            'field_type' => '1',
            'source_id' => '1'
        }
      else
        {}
      end
    end
  end

  class LegoRecordFaker
    def initialize(entity_id)
      @entity_id = entity_id
    end

    def create_record(record_params)
      lego_record = Lego::LegoRecord.new({ entity_id: @entity_id, data: record_params })
      lego_record.id = "#{Faker::Number.number(digits: 2)}_#{Faker::Number.number(digits: 1)}"
      lego_record
    end

    def create_records(records)
      lego_records = []
      records.each do |record|
        lego_records << {
            'id' => "#{Faker::Number.number(digits: 2)}_#{Faker::Number.number(digits: 1)}",
            'entity_id' => @entity_id,
            'version' => 1,
            'data' => record.symbolize_keys!
        }
      end
      LegoRecords.new({ records: lego_records, _links: {} }, Lego::LegoRecord, @entity_id)
    end
  end

  def self.lego_entity(field_types)
    entity_params = {
    title: Faker::Name.name,
    description: Faker::Lorem.sentence,
    id_field: true,
    form_options: {
        searchable_entity: true,
        unique_attributes: 'name'
    }
    }
    lego_fields = []
    field_types.each do |field_type|
      lego_fields << LegoFieldFaker.new(field_type).create_field
    end
    lego_entity = Lego::LegoEntity.new(entity_params)
    lego_entity.id = Faker::Number.number(digits: 5)
    lego_entity.instance_variable_set('@fields', lego_fields)
    lego_entity
  end

  def self.lego_entity_field(field_type, field_options)
    LegoFieldFaker.new(field_type).create_field(field_options)
  end

  def self.lego_entity_record(entity_id, record_params)
    LegoRecordFaker.new(entity_id).create_record(record_params)
  end

  def self.lego_entity_records(entity_id, records)
    LegoRecordFaker.new(entity_id).create_records(records)
  end
end
