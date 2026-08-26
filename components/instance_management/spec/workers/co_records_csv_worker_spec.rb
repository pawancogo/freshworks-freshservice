# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::CoRecordsCsvWorker, type: :worker, instance_management: true do
  it 'should enqueue only max concurrency number of jobs to be started and handle retries' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    uid = SecureRandom.hex
    skp = {import_uid: uid, source_account_id: @account.id, target_account_id: @account.id,
      stage: InstanceManagement::CoRecordsCsvWorker::STAGES[:pass0]}
    output = []
    ts = DateTime.now.strftime('%Q').to_i
    meta = {'csvs' =>
      {'111111111111' =>
        [
          {'file_name' => '1734295198517.csv', 'status' => 'ERROR', 'ts' => ts, 'responses' => [], 'job_id' => '465ccffc-08ff-48e6-9e9c-ba661f6d7085'},
          {'file_name' => '1734295198520.csv', 'status' => 'ERROR', 'ts' => ts, 'responses' => [{'message' => 'LEGO down'}]},
          {'file_name' => '1734295199067.csv', 'status' => 'INVALID', 'ts' => ts, 'responses' => [{'message' => 'INVALID_INPUT'}], 'job_id' => '465ccffc-08ff-48e6-9e9c-ba661f6d7085'},
          {'file_name' => '1734295200015.csv', 'status' => 'IN_PROGRESS', 'ts' => ts, 'responses' => [], 'job_id' => 's1s2ccffc-08ff-48e6-96c-Sa671f6d7085'}
        ],
      '222222222222' =>
        [
          {'file_name' => '1734295202206.csv', 'status' => 'ERROR', 'ts' => ts, 'responses' => [], 'job_id' => '9c584522-3307-467d-a6b0-61f3f8cf0048'},
          {'file_name' => '1734295202315.csv', 'status' => 'COMPLETED', 'ts' => ts, 'responses' => [], 'job_id' => 'i82a82o08-08ff-48e6-96c-Sa671f6d7085'},
          {'file_name' => '1734295202675.csv', 'status' => 'QUEUED', 'ts' => ts, 'responses' => []}
        ],
      '333333333333' =>
        [
          {'file_name' => '1734295202706.csv', 'status' => 'QUEUED', 'ts' => ts, 'responses' => []},
        ]
      },
      's3_base_path' => "co_records_export/1_1/#{uid}/csv_processing_pass0", 'relationship_fields' => {}, 'mandatory_relationship_fields' => {}}
    allow(SidekiqWorker).to receive(:enqueue_at).and_return(SecureRandom.hex)
    allow(File).to receive(:open).and_return(Object.new)
    allow(CloudAdapter::Storage).to receive(:download_object_to_disk).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return(meta.to_json)
    allow(CloudAdapter::Storage).to receive(:store) do |_a, js, _b|
      output << JSON.parse(js)
    end
    allow(BaseRedis).to receive(:get_key) do |key|
      case
      when key.include?('CO_REC_CSV_CON')
        3
      end
    end
    allow(RestClient).to receive(:post) do |url, _a, _b|
      case
      when url.include?('111111111111')
        OpenStruct.new(code: 200, body: {'status' => 'QUEUED'}.to_json)
      when url.include?('333333333333')
        OpenStruct.new(code: 400, body: {'message' => 'INVALID_INPUT'}.to_json)
      end
    end
    allow(RestClient).to receive(:get) do |url, _|
      case
      when url.include?('s1s2ccffc-08ff-48e6-96c-Sa671f6d7085')
        OpenStruct.new(code: 200, body: {'status' => 'COMPLETED'}.to_json)
      when url.include?('9c584522-3307-467d-a6b0-61f3f8cf0048')
        OpenStruct.new(code: 200, body: {'status' => 'IN_PROGRESS'}.to_json)
      end
    end

    test_instance.perform(skp)

    o = output.first
    expect(o).to be_present
    expect(o.dig('csvs', '111111111111', 0, 'status')).to eq('ERROR')
    expect(o.dig('csvs', '111111111111', 1, 'status')).to eq('IN_PROGRESS')
    expect(o.dig('csvs', '111111111111', 2, 'status')).to eq('INVALID')
    expect(o.dig('csvs', '111111111111', 3, 'status')).to eq('COMPLETED')
    expect(o.dig('csvs', '222222222222', 0, 'status')).to eq('IN_PROGRESS')
    expect(o.dig('csvs', '222222222222', 1, 'status')).to eq('COMPLETED')
    expect(o.dig('csvs', '222222222222', 2, 'status')).to eq('QUEUED')
    expect(o.dig('csvs', '333333333333', 0, 'status')).to eq('INVALID')
  end

  it 'should prepare for pass1 post pass0 jobs are non pending' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    uid = SecureRandom.hex
    skp = {import_uid: uid, source_account_id: @account.id, target_account_id: @account.id,
      stage: InstanceManagement::CoRecordsCsvWorker::STAGES[:pass0]}
    ts = DateTime.now.strftime('%Q').to_i
    meta = {'csvs' =>
      {'111111111111' =>
        [
          {'file_name' => '1734295198517.csv', 'status' => 'COMPLETED', 'ts' => ts, 'responses' => [], 'job_id' => '465ccffc-08ff-48e6-9e9c-ba661f6d7085'},
        ],
        '222222222222' =>
        [
          {'file_name' => '1734295198520.csv', 'status' => 'INVALID', 'ts' => ts, 'responses' => [{'message' => 'INVALID_INPUT'}]},
        ]
      },
      's3_base_path' => "co_records_export/1_1/#{uid}/csv_processing_pass0",
      'relationship_fields' => {'222222222222' => ['465ccffc']},
      'mandatory_relationship_fields' => {'222222222222' => ['465ccffc']}}
    allow(test_instance).to receive(:exec_pass1).and_return(true)
    allow(test_instance).to receive(:process_jobs).and_return([meta, []])

    expect_any_instance_of(InstanceManagement::Modules::Utils::CoRecordImporter).to receive(:update_relationship_records).and_return(true)

    test_instance.perform(skp)
  end

  it 'should process pass 1 and mandate unmandated fields' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    uid = SecureRandom.hex
    skp = {import_uid: uid, source_account_id: @account.id, target_account_id: @account.id,
      stage: InstanceManagement::CoRecordsCsvWorker::STAGES[:pass1]}
    output = []
    ts = DateTime.now.strftime('%Q').to_i
    meta = {'csvs' =>
      {'111111111111' =>
        [
          {'file_name' => '1734295200015.csv', 'status' => 'IN_PROGRESS', 'ts' => ts, 'responses' => [], 'job_id' => 's1s2ccffc-08ff-48e6-96c-Sa671f6d7085'}
        ],
        '222222222222' =>
        [
          {'file_name' => '1734296202011.csv', 'status' => 'IN_PROGRESS', 'ts' => ts, 'responses' => [], 'job_id' => '465ccffc-08ff-48e6-9e9c-ba661f6d7085'}
        ],
        '333333333333' =>
        [
          {'file_name' => '1734296202899.csv', 'status' => 'IN_PROGRESS', 'ts' => ts, 'responses' => [], 'job_id' => '9c584522-3307-467d-a6b0-61f3f8cf0048'}
        ],
      },
      's3_base_path' => "co_records_export/1_1/#{uid}/csv_processing_pass1",
      'relationship_fields' => {'111111111111' => ['465ccffc']},
      'mandatory_relationship_fields' => {'111111111111' => ['465ccffc']}}
    allow(test_instance).to receive(:can_retry?).and_return(false)
    allow(File).to receive(:open).and_return(Object.new)
    allow(CloudAdapter::Storage).to receive(:download_object_to_disk).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return(meta.to_json)
    allow(CloudAdapter::Storage).to receive(:store) do |_a, js, _b|
      output << JSON.parse(js)
    end
    allow(BaseRedis).to receive(:get_key) do |key|
      case
      when key.include?('CO_REC_CSV_CON')
        3
      end
    end
    allow(RestClient).to receive(:get) do |url, _|
      case
      when url.include?('9c584522-3307-467d-a6b0-61f3f8cf0048')
        OpenStruct.new(code: 500, body: {'status' => 'LEGO ERROR'}.to_json)
      when url.include?('465ccffc-08ff-48e6-9e9c-ba661f6d7085')
        OpenStruct.new(code: 200, body: {'status' => 'STOPPED'}.to_json)
      when url.include?('s1s2ccffc-08ff-48e6-96c-Sa671f6d7085')
        OpenStruct.new(code: 200, body: {'status' => 'COMPLETED'}.to_json)
      end
    end
    f = OpenStruct.new(required: false, name: '465ccffc')
    le = OpenStruct.new(fields: [f])
    bo = OpenStruct.new(lego_entity: le, id: 111111111111, save: true)
    allow_any_instance_of(Itil::BusinessObject.const_get('ActiveRecord_AssociationRelation')).to receive(:where).and_return([bo])

    test_instance.instance_variable_set(:@source_account_id, 1)
    test_instance.instance_variable_set(:@target_account_id, 2)
    test_instance.instance_variable_set(:@import_uid, 'uid')
    test_instance.instance_variable_set(:@tags, %w[CoRecordsCsvWorker uid])
    test_instance.instance_variable_set(:@csv_files_processing_s3_paths, { s3_csv_processing_pass1_meta: 'dummy_path' })

    test_instance.perform(skp)

    o = output.first
    expect(o).to be_present
    expect(o.dig('csvs', '111111111111', 0, 'status')).to eq('COMPLETED')
    expect(f.required).to eq(true)
  end

  it 'should handle timeout' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    uid = SecureRandom.hex
    skp = {import_uid: uid, source_account_id: @account.id, target_account_id: @account.id,
      stage: InstanceManagement::CoRecordsCsvWorker::STAGES[:pass1]}
    ts = (DateTime.now - 13.hours).strftime('%Q').to_i
    meta = {'csvs' =>
      {'111111111111' =>
        [
          {'file_name' => '1734295200015.csv', 'status' => 'IN_PROGRESS', 'ts' => ts, 'responses' => [], 'job_id' => 's1s2ccffc-08ff-48e6-96c-Sa671f6d7085'}
        ]
      },
      's3_base_path' => "co_records_export/1_1/#{uid}/csv_processing_pass1",
      'relationship_fields' => {'111111111111' => ['465ccffc']},
      'mandatory_relationship_fields' => {'111111111111' => ['465ccffc']}}
    allow(CloudAdapter::Storage).to receive(:read).and_return(meta.to_json)
    allow(BaseRedis).to receive(:get_key) do |key|
      case
      when key.include?('CO_REC_CSV_CON')
        3
      end
    end
    allow(::Utils::TaggedLogger).to receive(:info)

    test_instance.perform(skp)

    expect(::Utils::TaggedLogger).to have_received(:info).with(/job processing timeout/i, any_args).at_least(:once)
    expect(::Utils::TaggedLogger).to have_received(:info).with(/exception args/i, any_args).at_least(:once)
  end

  it 'should mark as error on upsert API failure' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    uid = SecureRandom.hex
    skp = {import_uid: uid, source_account_id: @account.id, target_account_id: @account.id,
      stage: InstanceManagement::CoRecordsCsvWorker::STAGES[:pass1]}
    output = []
    ts = DateTime.now.strftime('%Q').to_i
    meta = {'csvs' =>
      {'111111111111' =>
        [
          {'file_name' => '1734295200015.csv', 'status' => 'QUEUED', 'ts' => ts, 'responses' => []}
        ]
      },
      's3_base_path' => "co_records_export/1_1/#{uid}/csv_processing_pass1",
      'relationship_fields' => {'111111111111' => ['465ccffc']},
      'mandatory_relationship_fields' => {'111111111111' => ['465ccffc']}}
    allow(SidekiqWorker).to receive(:enqueue_at).and_return(SecureRandom.hex)
    allow(File).to receive(:open).and_return(Object.new)
    allow(CloudAdapter::Storage).to receive(:download_object_to_disk).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return(meta.to_json)
    allow(CloudAdapter::Storage).to receive(:store) do |_a, js, _b|
      output << JSON.parse(js)
    end
    allow(BaseRedis).to receive(:get_key) do |key|
      case
      when key.include?('CO_REC_CSV_CON')
        3
      end
    end
    allow(RestClient).to receive(:post) do |url, _a, _b|
      case
      when url.include?('111111111111')
        OpenStruct.new(code: 500, body: {'status' => 'LEGO ERROR'}.to_json)
      end
    end
    test_instance.perform(skp)

    o = output.first
    expect(o).to be_present
    expect(o.dig('csvs', '111111111111', 0, 'status')).to eq('ERROR')
  end

  it 'should handle exceptions on data processing' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    uid = SecureRandom.hex
    skp = {import_uid: uid, source_account_id: @account.id, target_account_id: @account.id,
      stage: Faker::Lorem.characters(number: 5), concurrency: 1}
    ts = DateTime.now.strftime('%Q').to_i
    job = {'file_name' => '1734295200015.csv', 'status' => 'QUEUED', 'ts' => ts, 'responses' => []}
    s3_base_path = "co_records_export/1_1/#{uid}/csv_processing_pass1"
    meta = {'csvs' =>
      {'111111111111' =>
        [
          job
        ]
      },
      's3_base_path' => s3_base_path,
      'relationship_fields' => {'111111111111' => ['465ccffc']},
      'mandatory_relationship_fields' => {'111111111111' => ['465ccffc']}}
    m = Faker::Lorem.characters(number: 20)
    expect do
      test_instance.retry_on_error!(meta) { raise m }
    end.to raise_error(Exception, /#{m}/i)

    test_instance.init(skp.merge(stage: InstanceManagement::CoRecordsCsvWorker::STAGES[:pass0]))
    expect(test_instance.check_concurrency({'1' => 2})).not_to be_present

    expect(test_instance.class.safe_json_parse('{"key1": 132. "key2"').try('[]', 'message')).to be_present
  end

  it 'should handle RestClient exceptions on API invocations' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    uid = SecureRandom.hex
    skp = {import_uid: uid, source_account_id: @account.id, target_account_id: @account.id,
      stage: InstanceManagement::CoRecordsCsvWorker::STAGES[:pass0]}
    output = []
    ts = DateTime.now.strftime('%Q').to_i
    meta = {'csvs' =>
      {'111111111111' =>
        [
          {'file_name' => '1734295200015.csv', 'status' => 'QUEUED', 'ts' => ts, 'responses' => []},
          {'file_name' => '1734295200015.csv', 'status' => 'QUEUED', 'ts' => ts, 'responses' => []}
        ],
      '222222222222' =>
        [
          {'file_name' => '1734295202206.csv', 'status' => 'IN_PROGRESS', 'ts' => ts, 'responses' => [], 'job_id' => '9c584522-3307-467d-a6b0-61f3f8cf0048'},
        ],
      '333333333333' =>
        [
          {'file_name' => '1734296202899.csv', 'status' => 'IN_PROGRESS', 'ts' => ts, 'responses' => [], 'job_id' => '9c584522-3307-467d-a6b0-61f3f8cf0048'}
        ],
      },
      's3_base_path' => "co_records_export/1_1/#{uid}/csv_processing_pass0", 'relationship_fields' => {}, 'mandatory_relationship_fields' => {}}
    allow(SidekiqWorker).to receive(:enqueue_at).and_return(SecureRandom.hex)
    allow(File).to receive(:open).and_return(Object.new)
    allow(CloudAdapter::Storage).to receive(:download_object_to_disk).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return(meta.to_json)
    allow(CloudAdapter::Storage).to receive(:store) do |_a, js, _b|
      output << JSON.parse(js)
    end
    allow(BaseRedis).to receive(:get_key) do |key|
      case
      when key.include?('CO_REC_CSV_CON')
        3
      end
    end
    res = OpenStruct.new(body: {'message' => 'LEGO ERROR'}.to_json, code: 500)
    allow(RestClient).to receive(:post).and_raise(RestClient::ExceptionWithResponse.new(res))
    allow(RestClient).to receive(:get).and_raise(RestClient::ExceptionWithResponse.new(res))

    test_instance.perform(skp)

    o = output.first
    expect(o).to be_present
    expect(o.dig('csvs', '111111111111', 0, 'status')).to eq('ERROR')
    expect(o.dig('csvs', '111111111111', 1, 'status')).to eq('ERROR')
    expect(o.dig('csvs', '222222222222', 0, 'status')).to eq('ERROR')
    expect(o.dig('csvs', '333333333333', 0, 'status')).to eq('ERROR')
  end

  it 'should handle unknown exceptions on API invocations' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    uid = SecureRandom.hex
    skp = {import_uid: uid, source_account_id: @account.id, target_account_id: @account.id,
      stage: InstanceManagement::CoRecordsCsvWorker::STAGES[:pass0]}
    output = []
    ts = DateTime.now.strftime('%Q').to_i
    meta = {'csvs' =>
      {'111111111111' =>
        [
          {'file_name' => '1734295200015.csv', 'status' => 'QUEUED', 'ts' => ts, 'responses' => []},
          {'file_name' => '1734295200015.csv', 'status' => 'QUEUED', 'ts' => ts, 'responses' => []}
        ],
      '222222222222' =>
        [
          {'file_name' => '1734295202206.csv', 'status' => 'IN_PROGRESS', 'ts' => ts, 'responses' => [], 'job_id' => '9c584522-3307-467d-a6b0-61f3f8cf0048'},
        ],
      '333333333333' =>
        [
          {'file_name' => '1734296202899.csv', 'status' => 'IN_PROGRESS', 'ts' => ts, 'responses' => [], 'job_id' => '9c584522-3307-467d-a6b0-61f3f8cf0048'}
        ],
      },
      's3_base_path' => "co_records_export/1_1/#{uid}/csv_processing_pass0", 'relationship_fields' => {}, 'mandatory_relationship_fields' => {}}
    allow(SidekiqWorker).to receive(:enqueue_at).and_return(SecureRandom.hex)
    allow(File).to receive(:open).and_return(Object.new)
    allow(CloudAdapter::Storage).to receive(:download_object_to_disk).and_return(true)
    allow(CloudAdapter::Storage).to receive(:read).and_return(meta.to_json)
    allow(CloudAdapter::Storage).to receive(:store) do |_a, js, _b|
      output << JSON.parse(js)
    end
    allow(BaseRedis).to receive(:get_key) do |key|
      case
      when key.include?('CO_REC_CSV_CON')
        3
      end
    end
    allow(RestClient).to receive(:post).and_raise(RuntimeError)
    allow(RestClient).to receive(:get).and_raise(RuntimeError)

    test_instance.perform(skp)

    o = output.first
    expect(o).to be_present
    expect(o.dig('csvs', '111111111111', 0, 'status')).to eq('ERROR')
    expect(o.dig('csvs', '111111111111', 1, 'status')).to eq('ERROR')
    expect(o.dig('csvs', '222222222222', 0, 'status')).to eq('ERROR')
    expect(o.dig('csvs', '333333333333', 0, 'status')).to eq('ERROR')
  end

  it 'logs relationship fields processing and calls exec_pass1 in exec_pass0 when relationship fields are present' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    allow(test_instance).to receive(:process_jobs).and_return([
      {
        'relationship_fields' => { 'some' => 'field' },
        'mandatory_relationship_fields' => { 'some' => 'field' }
      },
      []
    ])
    allow(test_instance).to receive(:check_incomplete)
    allow(test_instance).to receive(:schedule_next)
    allow(test_instance).to receive(:exec_pass1)
    importer_double = double('Importer', safe_send: true)
    allow(InstanceManagement::Modules::Utils::CoRecordImporter).to receive(:new).and_return(importer_double)
    allow(::Utils::TaggedLogger).to receive(:info)
    test_instance.instance_variable_set(:@source_account_id, 1)
    test_instance.instance_variable_set(:@target_account_id, 2)
    test_instance.instance_variable_set(:@import_uid, 'uid')
    test_instance.instance_variable_set(:@tags, %w[CoRecordsCsvWorker uid])
    test_instance.instance_variable_set(:@csv_files_processing_s3_paths, { s3_csv_processing_pass0_meta: 'dummy_path' })

    test_instance.exec_pass0

    expect(::Utils::TaggedLogger).to have_received(:info).with('message = pass 0 relationship fields processing started', 'checkpoint', *%w[CoRecordsCsvWorker uid])
    expect(::Utils::TaggedLogger).to have_received(:info).with('message = pass 0 relationship fields processing completed and pass 1 started', 'checkpoint', *%w[CoRecordsCsvWorker uid])
    expect(test_instance).to have_received(:exec_pass1)
  end

  it 'logs relationship fields processing and mandates fields in exec_pass1' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    pass_meta = {
      'relationship_fields' => { '1' => ['field1'] },
      'mandatory_relationship_fields' => { '1' => ['field1'] }
    }
    pending_entities = []
    allow(test_instance).to receive(:process_jobs).and_return([pass_meta, pending_entities])
    allow(test_instance).to receive(:update_import_status).and_return(true)
    allow(test_instance).to receive(:check_incomplete)
    allow(test_instance).to receive(:schedule_next)
    allow(::Utils::TaggedLogger).to receive(:info)
    test_instance.instance_variable_set(:@tags, %w[CoRecordsCsvWorker uid])
    test_instance.instance_variable_set(:@source_account_id, 1)
    test_instance.instance_variable_set(:@target_account_id, 2)
    test_instance.instance_variable_set(:@import_uid, 'uid')
    test_instance.instance_variable_set(:@csv_files_processing_s3_paths, { s3_csv_processing_pass1_meta: 'dummy_path' })

    # Mock business object and fields
    field = double('Field', name: 'field1', required: false)
    allow(field).to receive(:required=)
    entity = double('Entity', fields: [field], errors: {}, save: true)
    business_object = double('BusinessObject', id: 1, lego_entity: entity)
    business_objects = [business_object]
    account_double = double('Account', business_objects: double(where: business_objects))
    allow(Account).to receive(:current).and_return(account_double)

    test_instance.exec_pass1

    expect(::Utils::TaggedLogger).to have_received(:info).with('message = pass 1 relationship fields processing started', 'checkpoint', *%w[CoRecordsCsvWorker uid])
    expect(field).to have_received(:required=).with(true)
    expect(entity).to have_received(:save)
    expect(::Utils::TaggedLogger).to have_received(:info).with('message = pass 1 relationship fields processing completed', 'checkpoint', 'end', *%w[CoRecordsCsvWorker uid])
  end

  it 'calls check_timeout! for QUEUED and IN_PROGRESS jobs in check_retry_timeout' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    job_queued = { 'status' => 'QUEUED' }
    job_in_progress = { 'status' => 'IN_PROGRESS' }
    job_error_no_id = { 'status' => 'ERROR', 'job_id' => nil }
    job_error_with_id = { 'status' => 'ERROR', 'job_id' => 'jid' }
    jobs = [job_queued, job_in_progress, job_error_no_id, job_error_with_id]
    pass_meta = { 'csvs' => { 'first_entity' => jobs } }
    allow(test_instance).to receive(:check_timeout!)
    allow(test_instance).to receive(:can_retry?).and_return(true)

    test_instance.check_retry_timeout(pass_meta)

    expect(test_instance).to have_received(:check_timeout!).at_least(:once)
    expect(test_instance).to have_received(:can_retry?).at_least(:once)
    expect(job_error_no_id['status']).to eq('QUEUED')
    expect(job_error_with_id['status']).to eq('ERROR')
  end

  it 'updates job status and logs for errors and completions in check_in_progress' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    test_instance.instance_variable_set(:@tags, %w[CoRecordsCsvWorker uid])
    job_first = { 'status' => 'IN_PROGRESS', 'ts' => DateTime.now.strftime('%Q').to_i, 'responses' => [] }
    job_second = { 'status' => 'IN_PROGRESS', 'ts' => DateTime.now.strftime('%Q').to_i, 'responses' => [] }
    job_third = { 'status' => 'IN_PROGRESS', 'ts' => DateTime.now.strftime('%Q').to_i, 'responses' => [] }
    jobs = [job_first, job_second, job_third]
    pass_meta = { 'csvs' => { 'first_entity' => jobs } }
    allow(test_instance).to receive(:get_upsert_status).and_return([400, { 'message' => 'fail' }], [200, { 'status' => 'COMPLETED' }], [200, { 'status' => 'UNKNOWN' }])
    allow(::Utils::TaggedLogger).to receive(:info)
    allow(DateTime).to receive_message_chain(:now, :strftime).and_return('1234567890')

    test_instance.check_in_progress(pass_meta)

    expect(test_instance).to have_received(:get_upsert_status).at_least(:once)
    expect(::Utils::TaggedLogger).to have_received(:info).at_least(:once)
    expect(jobs[0]['status']).to eq('ERROR')
    expect(jobs[1]['status']).to eq('COMPLETED')
    expect(jobs[2]['status']).to eq('ERROR')
  end

  it 'returns true if in_progress_data is within concurrency limit and no more than one csv per entity' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    test_instance.instance_variable_set(:@concurrency, 3)
    test_instance.instance_variable_set(:@tags, %w[CoRecordsCsvWorker uid])
    in_progress_data = { '1' => 1, '2' => 1 }
    expect(test_instance.check_concurrency(in_progress_data)).to be true
  end

  it 'logs and returns false if in_progress_data exceeds concurrency limit' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    test_instance.instance_variable_set(:@concurrency, 1)
    test_instance.instance_variable_set(:@tags, %w[CoRecordsCsvWorker uid])
    in_progress_data = { '1' => 1, '2' => 1 }
    allow(::Utils::TaggedLogger).to receive(:info)
    expect(test_instance.check_concurrency(in_progress_data)).to be false
    expect(::Utils::TaggedLogger).to have_received(:info).with(/number of csvs in progress exceed the configured limit/, *%w[CoRecordsCsvWorker uid], nrel: 1)
    expect(::Utils::TaggedLogger).to have_received(:info).with(/limit = 1 \| in_progress_data = 2/, *%w[CoRecordsCsvWorker uid])
  end

  it 'logs and returns false if more than one csv is in progress for an entity' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    test_instance.instance_variable_set(:@concurrency, 3)
    test_instance.instance_variable_set(:@tags, %w[CoRecordsCsvWorker uid])
    in_progress_data = { '1' => 2, '2' => 1 }
    allow(::Utils::TaggedLogger).to receive(:info)
    expect(test_instance.check_concurrency(in_progress_data)).to be false
    expect(::Utils::TaggedLogger).to have_received(:info).with(/number of csvs in progress exceed the configured limit/, *%w[CoRecordsCsvWorker uid], nrel: 1)
    expect(::Utils::TaggedLogger).to have_received(:info).with(/limit = 3 \| in_progress_data = 2/, *%w[CoRecordsCsvWorker uid])
  end

  it 'returns entity_ids with jobs in progress, queued, or error with can_retry? in get_pending' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    job1 = { 'status' => 'IN_PROGRESS' }
    job2 = { 'status' => 'QUEUED' }
    job3 = { 'status' => 'ERROR', 'responses' => [] }
    allow(test_instance).to receive(:can_retry?).and_return(true)
    pass_meta = { 'csvs' => { '1' => [job1], '2' => [job2], '3' => [job3] } }
    expect(test_instance.get_pending(pass_meta)).to match_array(%w[1 2 3])
  end

  it 'starts new jobs and updates status/logs for each code path in start_new' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    test_instance.instance_variable_set(:@concurrency, 2)
    test_instance.instance_variable_set(:@tags, %w[CoRecordsCsvWorker uid])
    allow(::Utils::TaggedLogger).to receive(:info)
    allow(DateTime).to receive_message_chain(:now, :strftime).and_return('1234567890')
    allow(test_instance).to receive(:sleep)

    # 200 path
    job_success = { 'status' => 'QUEUED', 'file_name' => 'f.csv', 'responses' => [] }
    jobs_success = [job_success]
    pass_meta_success = { 'csvs' => { 'first_entity' => jobs_success }, 's3_base_path' => '/tmp' }
    in_progress_entities_success = []
    allow(test_instance).to receive(:upsert).and_return([200, { 'job_id' => 'jid' }])
    test_instance.start_new(pass_meta_success, in_progress_entities_success)
    expect(jobs_success[0]['status']).to eq('IN_PROGRESS')
    expect(jobs_success[0]['job_id']).to eq('jid')
    expect(::Utils::TaggedLogger).to have_received(:info).with(/job enqueued/, *%w[CoRecordsCsvWorker uid])

    # 400 path with in progress message
    job_in_progress = { 'status' => 'QUEUED', 'file_name' => 'f.csv', 'responses' => [] }
    jobs_in_progress = [job_in_progress]
    pass_meta_in_progress = { 'csvs' => { 'first_entity' => jobs_in_progress }, 's3_base_path' => '/tmp' }
    in_progress_entities_list = []
    allow(test_instance).to receive(:upsert).and_return([400, { 'message' => 'Another upsert job on the same entity is in progress' }])
    test_instance.start_new(pass_meta_in_progress, in_progress_entities_list)
    expect(in_progress_entities_list).to include('first_entity')

    # 400 path with other error
    job_invalid = { 'status' => 'QUEUED', 'file_name' => 'f.csv', 'responses' => [] }
    jobs_invalid = [job_invalid]
    pass_meta_invalid = { 'csvs' => { 'first_entity' => jobs_invalid }, 's3_base_path' => '/tmp' }
    allow(test_instance).to receive(:upsert).and_return([400, { 'message' => 'Other error' }])
    test_instance.start_new(pass_meta_invalid, [])
    expect(jobs_invalid[0]['status']).to eq('INVALID')
    expect(::Utils::TaggedLogger).to have_received(:info).with(/job enqueue failed with 400/, *%w[CoRecordsCsvWorker uid])

    # other error path (500)
    job_error = { 'status' => 'QUEUED', 'file_name' => 'f.csv', 'responses' => [] }
    jobs_error = [job_error]
    pass_meta_error = { 'csvs' => { 'first_entity' => jobs_error }, 's3_base_path' => '/tmp' }
    allow(test_instance).to receive(:upsert).and_return([500, { 'message' => 'fail' }])
    test_instance.start_new(pass_meta_error, [])
    expect(jobs_error[0]['status']).to eq('ERROR')
    expect(::Utils::TaggedLogger).to have_received(:info).with(/job enqueue failed with 500/, *%w[CoRecordsCsvWorker uid])
  end

  it 'returns jobs with INVALID or ERROR status and logs when jobs are present in check_incomplete' do
    test_instance = InstanceManagement::CoRecordsCsvWorker.new
    test_instance.instance_variable_set(:@tags, %w[CoRecordsCsvWorker uid])
    job1 = { 'status' => 'INVALID' }
    job2 = { 'status' => 'ERROR' }
    job3 = { 'status' => 'COMPLETED' }
    jobs = [job1, job2, job3]
    pass_meta = { 'csvs' => { '1' => jobs } }
    allow(::Utils::TaggedLogger).to receive(:info)
    result = test_instance.check_incomplete(pass_meta)
    expect(result).to eq({ '1' => [job1, job2] })
    expect(::Utils::TaggedLogger).to have_received(:info).with('message = incomplete jobs found', *%w[CoRecordsCsvWorker uid], nrel: 1)
    expect(::Utils::TaggedLogger).to have_received(:info).with(/jobs = /, *%w[CoRecordsCsvWorker uid])
  end

  describe '#update_import_status' do
    let(:worker) { InstanceManagement::CoRecordsCsvWorker.new }
    let(:mock_config_set) { double('ConfigSet') }
    let(:mock_account) { double('Account') }

    before do
      allow(Account).to receive(:current).and_return(mock_account)
      allow(mock_account).to receive(:config_sets).and_return(double('Relation'))
    end

    it 'updates config_set additional_data and returns true when config_set is found' do
      allow(mock_account.config_sets).to receive(:find_by).and_return(mock_config_set)
      allow(mock_config_set).to receive(:presence).and_return(mock_config_set)

      # Mock additional_data to return a hash that can be modified
      additional_data = {}
      allow(mock_config_set).to receive(:additional_data).and_return(additional_data)
      allow(mock_config_set).to receive(:update_columns).with(additional_data: additional_data)

      result = worker.update_import_status('completed')

      expect(additional_data[:co_records_import_status]).to eq('completed')
      expect(mock_config_set).to have_received(:update_columns).with(additional_data: additional_data)
      expect(result).to be true
    end

    it 'returns nil when config_set is not found' do
      allow(mock_account.config_sets).to receive(:find_by).and_return(nil)

      result = worker.update_import_status('completed')
      expect(result).to be_nil
    end
  end
end
