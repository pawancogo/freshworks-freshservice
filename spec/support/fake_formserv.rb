# frozen_string_literal: true
require 'sinatra/base'
require_relative 'fake_formserv_evalserv_helpers'
class FakeFormserv < Sinatra::Base
  include FakeFormservEvalservHelpers
  post '/api/v1/forms' do
    data = JSON.parse(request.body.string)
    data['docId'] = SecureRandom.uuid
    data = transform_data(data)
    File.open(File.join(File.dirname(__FILE__), '../fixtures/files/', temp_formserv_filename(data['docId'])), 'w') { |file| file.write(data.to_json) }
    content_type :json
    status 200
    data.to_json
  end

  get '/api/v1/forms/:form_id?' do
    if params[:form_id]
      # data = get_form_data(params[:form_id])
      data = JSON.parse(json_response 200, temp_formserv_filename(params[:form_id]))
      content_type :json
      status 200
      data.to_json
    else
      inline_json_response(405, {})
    end
  end

  get '/api/v1/forms/:form_id/fields/:field_id/associations/count' do
    content_type :json
    status 200
    { count: 0 }.to_json
  end

  get '/api/v1/forms/:form_id/fields/:field_id/associations' do
    content_type :json
    status 200
    { data: [], _links: {} }.to_json
  end

  put '/api/v1/forms/:form_id?' do
    if params[:form_id]
      data = JSON.parse(request.body.string)
      data['docId'] = params[:form_id]
      data = transform_data(data)
      File.open(File.join(File.dirname(__FILE__), '../fixtures/files/', temp_formserv_filename(params[:form_id])), 'w') { |file| file.write(data.to_json) }
      content_type :json
      status 200
      data.to_json
    else
      inline_json_response(405, {})
    end
  end

  delete '/api/v1/forms/:form_id?' do
    params[:form_id] ? inline_json_response(200, {}) : inline_json_response(405, {})
  end

  delete '/api/v1/forms/:form_id?/fields/:id?' do
    if params[:form_id] && params[:id]
      data = JSON.parse(json_response 200, temp_formserv_filename(params[:form_id]))
      data['fields'].reject! { |field| field['id'] == params['id'] }
      File.open(File.join(File.dirname(__FILE__), '../fixtures/files/', temp_formserv_filename(params[:form_id])), 'w') { |file| file.write(data.to_json) }
      content_type :json
      status 200
      {}.to_json
    else
      inline_json_response(405, {})
    end
  end

  post '/api/v1/forms/:form_id/fields' do
    data = JSON.parse(json_response 200, temp_formserv_filename(params[:form_id]))
    # data = get_form_data(params[:form_id])
    request_body = JSON.parse(request.body.string)
    updated_field = transform_field(request_body)
    if request_body['parent_id']
      field = data['fields'].find { |field| field['id'] == request_body['parent_id'] }
      field['fields'] << updated_field if field
    else
      data['fields'] << updated_field
    end
    File.open(File.join(File.dirname(__FILE__), '../fixtures/files/', temp_formserv_filename(params[:form_id])), 'w') { |file| file.write(data.to_json) }
    content_type :json
    status 200
    updated_field.to_json
  end

  put '/api/v1/forms/:form_id/fields/:field_id' do
    # data = get_form_data(params[:form_id])
    data = JSON.parse(json_response 200, temp_formserv_filename(params[:form_id]))
    request_body = JSON.parse(request.body.string)
    updated_field = transform_field(request_body)
    data['fields'].reject! { |field| field['id'] == params['field_id'] }
    data['fields'] << updated_field
    File.open(File.join(File.dirname(__FILE__), '../fixtures/files/', temp_formserv_filename(params[:form_id])), 'w') { |file| file.write(data.to_json) }
    content_type :json
    status 200
    updated_field.to_json
  end

  get '/api/v1/forms/:form_id/fields/:field_id' do
    data = JSON.parse(json_response 200, temp_formserv_filename(params[:form_id]))
    field = data['fields'].find { |field| field['id'] == params['field_id'] }
    content_type :json
    status 200
    field.to_json
  end

  patch '/api/v1/forms/:form_id/fields/:field_id/column-name' do
    file_path = File.join(File.dirname(__FILE__), '../fixtures/files/', temp_formserv_filename(params[:form_id]))
    data = File.exist?(file_path) ? JSON.parse(File.read(file_path)) : { 'fields' => [] }
    request_body = JSON.parse(request.body.string)
    new_column_name = request_body['column_name']
    field = find_field_recursive(data['fields'], params[:field_id])
    if field
      field['column_name'] = new_column_name
      File.write(file_path, data.to_json)
      content_type :json
      status 200
      field.to_json
    else
      inline_json_response(404, { error: 'field not found' })
    end
  end

  post '/evalserv/api/v1/expressions/evaluate' do
    content_type :json
    request_data = JSON.parse(request.body.read)

    result = case request_data['return_type']
    when 'text'
      evaluate_text_expression(request_data)
    when 'decimal', 'number'
      evaluate_numeric_expression(request_data)
    when 'boolean'
      evaluate_boolean_expression(request_data)
    when 'date', 'date_time'
      evaluate_date_expression(request_data)
    else
      'computed_value'
    end

    status 200
    { result: result }.to_json
  end

  post '/evalserv/api/v1/expressions/validate' do
    content_type :json
    status 200
  end

  post '/evalserv/api/v1/bulk-expressions/evaluate' do
    content_type :json
    request_data = JSON.parse(request.body.read)

    formulas = request_data['formulas'] || []
    inputs = request_data['inputs'] || []

    # Evaluate each formula for each input
    results = inputs.map do |input|
      formulas.map do |formula|
        # Convert 'expression' to 'expr' for helper methods
        formula_data = { 'expr' => formula['expression'], 'operand_values' => input }

        result = case formula['return_type']
        when 'text'
          evaluate_text_expression(formula_data)
        when 'decimal', 'number'
          bulk_evaluate_numeric(formula_data)
        when 'boolean'
          bulk_evaluate_boolean(formula_data)
        when 'date', 'date_time'
          bulk_evaluate_date(formula_data)
        else
          'computed_value'
        end

        { 'result' => result }
      end
    end

    status 200
    { 'results' => results }.to_json
  end

  private

  # Use TEST_ENV_NUMBER to isolate temp_formserv files per parallel worker.
  # Worker 1 (TEST_ENV_NUMBER=""): temp_formserv_<id>.json
  # Worker 2 (TEST_ENV_NUMBER="2"): temp_formserv2_<id>.json
  # Matches parallel:bootstrap which copies temp_formserv_* -> temp_formserv2_*, temp_formserv3_*, etc.
  def temp_formserv_filename(id)
    "temp_formserv#{ENV['TEST_ENV_NUMBER']}_#{id}.json"
  end

  def find_field_recursive(fields, field_id)
    fields.each do |field|
      return field if field['id'] == field_id
      if field['fields'].is_a?(Array)
        found = find_field_recursive(field['fields'], field_id)
        return found if found
      end
    end
    nil
  end

  def json_response(response_code, file_name)
    path = File.join(File.dirname(__FILE__), '../fixtures/files/', file_name)
    unless File.exist?(path)
      content_type :json
      halt 404, { error: 'Form not found' }.to_json
    end
    content_type :json
    status response_code
    File.open(path, 'rb').read
  end

  def inline_json_response(response_code, response_body = nil)
    content_type :json
    status response_code
    response_body.to_json if response_body
  end

  def transform_data(data)
    data['version'] = data['version'].to_i + 1
    data['updated_at'] = Time.now.utc.strftime('%Y-%m-%d %H:%M:%S')
    data['created_at'] = Time.now.utc.strftime('%Y-%m-%d %H:%M:%S')
    data['bundle_id'] = []
    data['avatars'] = {}
    data['fields'].each do |field|
      transform_field(field)
    end
    data
  end
  # rubocop:disable Metrics/AbcSize, MCop/CopDisableFinder
  def transform_field(field)
    field['id'] = SecureRandom.uuid unless field['id']
    field['column_name'] = nil unless field['column_name']
    field['created_at'] = Time.now.utc.strftime('%Y-%m-%d %H:%M:%S')
    field['updated_at'] = Time.now.utc.strftime('%Y-%m-%d %H:%M:%S')
    field['default_value'] = nil unless field['default_value']
    field['hint'] = nil unless field['hint']

    # Preserve reference if provided
    ref = field['reference'] || {}
    if (ref[:field_id]).present?
      field['reference'] = {
        'field_id'      => ref['field_id'],
        'form_id'       => ref['form_id'],
        'field_options' => ref['field_options'],
        'validations'   => ref['validations']
      }.compact
      field['derived'] = true
    else
      field['derived'] = field['derived'].nil? ? false : field['derived']
      field['reference'] ||= { 'field_id' => nil, 'form_id' => nil }
    end

    field['encrypted'] = false unless field['encrypted']
    # Convert evalserv format (#{}) to liquid format ({{}}) to match real Formserv behavior
    convert_expr_to_liquid_format(field)
    transform_nested_fields_and_choices(field)
    field
  end
  # rubocop:enable Metrics/AbcSize, MCop/CopDisableFinder

  # Convert evalserv format (#{}) to liquid format ({{}}) for formula field expressions
  # Only convert if expression contains #{} format (not already in {{}} format)
  def convert_expr_to_liquid_format(field)
    expr = field.dig('field_options', 'expr')
    return if expr.blank?
    return unless expr.include?('#{')  # Only convert if in evalserv format

    # Use regex to only replace #{...} patterns, not all closing braces
    field['field_options']['expr'] = expr.gsub(::FormService::Formula::FieldConstants::EVALSERV_FORMAT_REGEX, '{{\1}}')
  end

  def transform_nested_fields_and_choices(field)
    field['choices'].each do |choice|
      transform_choice(choice, field['id'])
    end
    field['fields'].each do |nested_field|
      transform_field(nested_field)
    end
    field['field_options'].each { |k, v| field['field_options'][k] = v.to_s if v.in? [true, false] }
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, MCop/CopDisableFinder
  def transform_choice(choice, field_id)
    choice['choices'] = []
    choice['id'] ||= SecureRandom.uuid
    choice['id'] = choice['value'] if choice['id'] == '_0'
    choice['id'] = choice['id'].to_s
    choice['custom'] ||= false
    choice['dependent_ids'] ||= {}
    choice['editable'] ||= false
    choice['internal_name'] ||= nil
    choice['fields'] ||= []
    choice['type'] ||= nil
    choice['field_id'] = (field_id || SecureRandom.uuid unless choice['field_id'])
    choice['choice_options'] ||= {}
    choice
  end
  # rubocop:enable Metrics/PerceivedComplexity,  Metrics/CyclomaticComplexity, MCop/CopDisableFinder
end
