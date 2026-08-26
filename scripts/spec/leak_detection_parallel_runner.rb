#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'fileutils'
require 'shellwords'

manifest_path = ARGV[0]
abort 'Usage: leak_detection_parallel_runner.rb <manifest_path>' if manifest_path.to_s.empty?
abort "Manifest not found: #{manifest_path}" unless File.exist?(manifest_path)

manifest = JSON.parse(File.read(manifest_path))
jobs = Array(manifest['jobs'])
abort "No jobs found in manifest: #{manifest_path}" if jobs.empty?

requested_workers = begin
  Integer(ENV['PARALLEL_COUNT'] || manifest['parallel_count'] || 2)
rescue ArgumentError, TypeError
  2
end

parallel_count = [[requested_workers, jobs.size].min, 1].max

def test_env_number_for(worker_index)
  worker_index.zero? ? '' : (worker_index + 1).to_s
end

def estimated_seconds(job)
  (job['estimated_seconds'] || 0).to_f
end

def queue_paths(manifest_path)
  base_dir = File.dirname(File.expand_path(manifest_path))
  manifest_name = File.basename(manifest_path, File.extname(manifest_path))
  [
    File.join(base_dir, "#{manifest_name}.queue_index"),
    File.join(base_dir, "#{manifest_name}.queue_lock")
  ]
end

def initialize_queue(manifest_path)
  index_path, lock_path = queue_paths(manifest_path)
  File.write(index_path, "0\n")
  FileUtils.touch(lock_path)
  [index_path, lock_path]
end

def next_job_from_queue(jobs, index_path, lock_path)
  File.open(lock_path, File::RDWR | File::CREAT, 0o644) do |lock_file|
    lock_file.flock(File::LOCK_EX)

    current_index = File.exist?(index_path) ? File.read(index_path).to_i : 0
    if current_index >= jobs.size
      lock_file.flock(File::LOCK_UN)
      return nil
    end

    File.write(index_path, "#{current_index + 1}\n")
    lock_file.flock(File::LOCK_UN)
    jobs[current_index]
  end
end

def write_metadata(report_dir, metadata)
  metadata.each do |file_name, content|
    File.write(File.join(report_dir, file_name.to_s), content.to_s)
  end
end

def build_rspec_cmd(job, report_path)
  rspec_args = Array(job['rspec_args']).map(&:to_s)
  spec_files = Array(job['spec_files']).map(&:to_s)

  ['bundle', 'exec', 'rspec', *rspec_args, *spec_files,
   '--format', 'documentation', '--format', 'json', '--out', report_path]
end

def run_job(job, worker_label)
  report_dir = job.fetch('report_dir').to_s
  metadata = job['metadata'].is_a?(Hash) ? job['metadata'] : {}

  FileUtils.mkdir_p(report_dir)
  write_metadata(report_dir, metadata) if metadata.any?

  report_path = File.join(report_dir, 'report.json')
  FileUtils.rm_f(report_path)

  cmd = build_rspec_cmd(job, report_path)
  puts "#{worker_label} RUNNING #{Shellwords.join(cmd)}"
  success = system({ 'DISABLE_SIMPLECOV' => 'true' }, *cmd)
  exit_code = success ? 0 : ($?&.exitstatus || 1)
  File.write(File.join(report_dir, 'run_status.txt'), exit_code.to_s)
rescue StandardError => e
  FileUtils.mkdir_p(report_dir)
  File.write(File.join(report_dir, 'run_status.txt'), '1')
  File.write(File.join(report_dir, 'runner_error.log'), "#{e.class}: #{e.message}\n")
end

jobs = jobs.sort_by { |job| -estimated_seconds(job) }
index_path, lock_path = initialize_queue(manifest_path)

pids = []

parallel_count.times do |worker_index|
  pids << fork do
    env_number = test_env_number_for(worker_index)
    ENV['TEST_ENV_NUMBER'] = env_number
    ENV['PARALLEL_TEST_GROUPS'] = parallel_count.to_s

    worker_label = "[leak-parallel worker #{worker_index + 1}/#{parallel_count} TEST_ENV_NUMBER=#{env_number.inspect}]"
    puts "#{worker_label} starting"

    while (job = next_job_from_queue(jobs, index_path, lock_path))
      run_job(job, worker_label)
    end

    puts "#{worker_label} completed"
    exit! 0
  end
end

pids.each { |pid| Process.wait(pid) }
FileUtils.rm_f(index_path)
FileUtils.rm_f(lock_path)
