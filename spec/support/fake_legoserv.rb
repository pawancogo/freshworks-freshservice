# frozen_string_literal: true

require 'sinatra/base'
class FakeLegoServ < Sinatra::Base
  post '/v2/entities' do
    data = JSON.parse(request.body.string)
    data = transform_data(data)
    content_type :json
    status 201
    File.open(File.join(File.dirname(__FILE__), '../fixtures/files/', temp_legoserv_filename(data['id'])), 'w') { |file| file.write(data.to_json) }
    data.to_json
  end

  put '/v2/entities/:entity_id?' do
    if params[:entity_id]
      data = JSON.parse(request.body.string)
      data = transform_data(data)
      content_type :json
      status 200
      File.open(File.join(File.dirname(__FILE__), '../fixtures/files/', temp_legoserv_filename(params[:entity_id])), 'w') { |file| file.write(data.to_json) }
      data.to_json
    else
      inline_json_response(405, {})
    end
  end

  get '/v2/entities/:entity_id?' do
    if params[:entity_id]
      data = JSON.parse(json_response 200, temp_legoserv_filename(params[:entity_id]))
      content_type :json
      status 200
      data.to_json
    else
      inline_json_response(405, {})
    end
  end

  delete '/v2/entities/:entity_id?' do
    if params[:entity_id]
      file_path = File.join(File.dirname(__FILE__), '../fixtures/files/', temp_legoserv_filename(params[:entity_id]))

      if File.exist?(file_path)
        FileUtils.rm(file_path)
        status 200
        body ''
      else
        status 404  # Not Found
        inline_json_response(404, { error: 'File not found' })
      end
    else
      status 400  # Bad Request
      inline_json_response(400, { error: 'Missing parameters' })
    end
  end

  get '/v2/entities' do
    status 200
    headers 'Content-Type' => 'application/json'
    body ().to_json
  end

  post '/v2/entities/:entity_id?/records' do
    if params[:entity_id]
      data = JSON.parse(request.body.string)
      data = transform_record(data)
      status 201
      headers 'Content-Type' => 'application/json'
      File.open(File.join(File.dirname(__FILE__), '../fixtures/files/', temp_legoserv_record_filename(params[:entity_id], data['display_id'])), 'w') { |file| file.write(data.to_json) }
      data.to_json
    else
      inline_json_response(405, {})
    end
  end

  get '/v2/entities/:entity_id?/records/:display_id?' do
    if params[:entity_id] && params[:display_id]
      data = JSON.parse(json_response 200, temp_legoserv_record_filename(params[:entity_id], params[:display_id]))
      content_type :json
      status 200
      data.to_json
    else
      inline_json_response(405, {})
    end
  end

  get '/v2/entities/:entity_id?/records/count' do
    if params[:entity_id]
      dir_path = File.join(File.dirname(__FILE__), '../fixtures/files/')
      pattern = File.join(dir_path, temp_legoserv_record_glob(params[:entity_id]))
      count = Dir.glob(pattern).count
      status 200
      headers 'Content-Type' => 'application/json'
      body({ count: count }.to_json)
    else
      inline_json_response(405, {})
    end
  end

  delete '/v2/entities/:entity_id?/records/:display_id' do
    if params[:entity_id] && params[:display_id]
      file_path = File.join(File.dirname(__FILE__), '../fixtures/files/', temp_legoserv_record_filename(params[:entity_id], params[:display_id]))

      if File.exist?(file_path)
        FileUtils.rm(file_path)
        status 200
        body ''
      else
        status 404  # Not Found
        inline_json_response(404, { error: 'File not found' })
      end
    else
      status 400  # Bad Request
      inline_json_response(400, { error: 'Missing parameters' })
    end
  end

  not_found do
    Rails.logger.error "Request Url not found: #{request.url}"
    content_type :json
    status 404
    { error: 'Not Found' }.to_json
  end

  def json_response(response_code, file_name)
    path = File.join(File.dirname(__FILE__), '../fixtures/files/', file_name)
    unless File.exist?(path)
      content_type :json
      halt 404, { error: 'Entity or record not found' }.to_json
    end
    content_type :json
    status response_code
    File.open(path, 'rb').read
  end

  # Use TEST_ENV_NUMBER to isolate temp_legoserv files per parallel worker.
  # Worker 1 (TEST_ENV_NUMBER=""): temp_legoserv_<id>.json
  # Worker 2 (TEST_ENV_NUMBER="2"): temp_legoserv2_<id>.json
  # Matches parallel:bootstrap which copies temp_legoserv_* -> temp_legoserv2_*, temp_legoserv3_*, etc.
  def temp_legoserv_filename(id)
    "temp_legoserv#{ENV['TEST_ENV_NUMBER']}_#{id}.json"
  end

  def temp_legoserv_record_filename(entity_id, display_id)
    "temp_legoserv#{ENV['TEST_ENV_NUMBER']}_#{entity_id}_#{display_id}.json"
  end

  def temp_legoserv_record_glob(entity_id)
    "temp_legoserv#{ENV['TEST_ENV_NUMBER']}_#{entity_id}_*.json"
  end

  def inline_json_response(response_code, response_body = nil)
    content_type :json
    status response_code
    response_body.to_json if response_body
  end

  def transform_record(data)
    record = {
      'data' => data['data'] || {},
      'created_time' => (Time.now.utc.to_f * 1000).to_i,
      'updated_time' => (Time.now.utc.to_f * 1000).to_i,
      'version' => data['version'].to_i + 1,
      'display_id' => data['display_id'] || SecureRandom.alphanumeric(6)

    }
    record
  end

  def transform_data(data)
    set_basic_attributes(data)
    set_timestamps(data)
    transform_form_options(data['form_options']) if data['form_options'].present?
    transform_fields(data['fields'])
    data
  end

  def set_basic_attributes(data)
    data['version'] = 2
    data['service_id'] = 3
    data['id'] = SecureRandom.random_number(1_000_000)
    data['tenant'] =  nil || data['product_tenant_id']
  end

  def transform_fields(fields)
    fields.each_with_index do |field, idx|
      transform_field(field, idx)
    end
  end

  def set_timestamps(data)
    current_time_in_ms = (Time.now.utc.to_f * 1000).to_i
    data['created_time'] = current_time_in_ms
    data['updated_time'] = current_time_in_ms
  end

  def transform_form_options(form_options)
    form_options['unique_attributes'] = 'name'
    form_options
  end

  def transform_field(field, idx, parent_id = nil)
    field['id'] ||= SecureRandom.uuid
    field['choices'] ||= []
    field['field_options'] ||= {}
    field['hint'] ||= nil
    field['link'] ||= nil
    field['parent_id'] ||= parent_id
    field['placeholder'] ||= nil
    field['position'] = idx + 1 unless field.key?('position')
    transform_nested_fields_and_choices(field, field['id'])
    field
  end

  def transform_nested_fields_and_choices(field, parent_id)
    return if field['fields'].blank?

    field['fields'].each_with_index do |nested_field, idx|
      transform_field(nested_field, idx, parent_id)
    end
  end
=begin
     All these apis called via lego-gem and these apis mostly handles http 2xx cases along with few 4xx cases but for cases where api need to send different response then this can be stubbed

     Stubs for LegoEntity
     allow_any_instance_of(Lego::LegoEntity).to receive(:save).and_return(return_value)
     allow_any_instance_of(Lego::LegoEntity).to receive(:find).and_return(return_value)
     allow_any_instance_of(Lego::LegoEntity).to receive(:id).and_return(return_value)

     Stubs for
     allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
     allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
     allow_any_instance_of(Lego::ArchivedRecord).to receive(:delete).and_return(true)
     allow(Lego::ArchivedRecord).to receive(:find).and_return(nil)
=end
end
