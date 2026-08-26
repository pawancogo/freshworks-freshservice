#!/usr/bin/env ruby
# frozen_string_literal: true
# TC-key -> title/module/submodules for a FreshRelease test run.
# Usage: FR_TOKEN=... ruby fr_test_run_impact_summary.rb <test_run_id>
#
# Primary API: GET /{project}/test_run_cases?test_run_id=... (same as Impacted-Test-Selection FreshReleaseClient).
# Legacy paths under /test-runs/:id/test_cases often return empty/non-JSON for this org.

require 'json'
require 'net/http'
require 'uri'

def http_get(url, token)
  uri = URI.parse(url)
  req = Net::HTTP::Get.new(uri)
  # Workflow curl uses `Authorization: Token ${FR_TOKEN}`. Some clients use `Token token=${secret}` — try env override.
  req['Authorization'] = if ENV['FR_AUTH_HEADER_PREFIX'] == 'token'
    "Token token=#{token}"
  else
    "Token #{token}"
  end
  req['Content-Type'] = 'application/json'
  req['Accept'] = 'application/json'
  Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https') { |h| h.request(req) }
end

def extract_list(body)
  data = JSON.parse(body)
  return data if data.is_a?(Array)
  %w[test_cases test_case_results items data results executions test_case_executions records].each do |k|
    return data[k] if data[k].is_a?(Array)
  end
  tr = data['test_run']
  return tr['test_cases'] if tr.is_a?(Hash) && tr['test_cases'].is_a?(Array)
  nil
end

def normalize_submodules(subs)
  raw = subs || []
  [raw].flatten.compact.map(&:to_s).reject(&:empty?)
end

def custom_field_hash(entry)
  cf = entry['custom_field'] || {}
  cf = cf.is_a?(Array) ? cf.map { |e| [e['name'], e['value']] }.to_h : cf
  cf.transform_keys(&:to_s)
end

def entry_key(hash_entry, test_case)
  hash_entry['key'] || hash_entry['test_case_key'] || hash_entry['identifier'] || hash_entry['tc_key'] || test_case['key']
end

def entry_title(hash_entry, test_case)
  test_case['title'] || hash_entry['title'] || hash_entry['name']
end

def entry_module(hash_entry, test_case)
  test_case['module'] || hash_entry['module'] || test_case['folder_name'] || hash_entry['section_name']
end

def normalize_entry(entry)
  hash_entry = entry.is_a?(Hash) ? entry.transform_keys(&:to_s) : {}
  test_case = hash_entry['test_case'].is_a?(Hash) ? hash_entry['test_case'].transform_keys(&:to_s) : hash_entry
  key = entry_key(hash_entry, test_case)
  return nil if key.to_s.empty?

  subs = normalize_submodules(test_case['sub_modules'] || hash_entry['sub_modules'] || test_case['submodules'] || [])
  cf = custom_field_hash(hash_entry).merge(custom_field_hash(test_case))
  mod = entry_module(hash_entry, test_case).to_s
  mod = cf['cf_module'].to_s if mod.empty? && cf['cf_module']

  unless subs.any?
    [cf['cf_first_level_submodule'], cf['cf_second_level_submodule']].compact.each do |s|
      subs << s.to_s if s.to_s != ''
    end
  end

  [key.to_s, { 'title' => entry_title(hash_entry, test_case).to_s, 'module' => mod, 'submodules' => subs }]
end

def test_run_cases_page_url(base, run_id, page, first_page_url)
  return first_page_url if page == 1

  "#{base}/test_run_cases?test_run_id=#{run_id}&per_page=250&page=#{page}&include=custom_field,test_case"
end

def merge_test_run_cases_page!(summary, body)
  (body['test_cases'] || []).each do |entry|
    pair = normalize_entry(entry)
    summary[pair[0]] = pair[1] if pair
  end
end

# FreshRelease REST: same path as Impacted-Test-Selection FreshReleaseClient#get_run_cases / get_test_case_details_imp_summary
def fetch_summary_via_test_run_cases(host, project, run_id, token)
  summary = {}
  base = "#{host}/#{project}"
  path = "/test_run_cases?test_run_id=#{run_id}&per_page=250&include=custom_field,test_case"
  url = "#{base}#{path}"
  res = http_get(url, token)

  unless res.is_a?(Net::HTTPSuccess)
    warn "fr_test_run_impact_summary: test_run_cases HTTP #{res.code} url=#{url} body_preview=#{res.body.to_s[0, 500].inspect}"
    return summary
  end

  data = JSON.parse(res.body)
  total_pages = data.dig('meta', 'total_pages')&.to_i || 1

  (1..total_pages).each do |page|
    page_url = test_run_cases_page_url(base, run_id, page, url)
    page_res = (page == 1) ? res : http_get(page_url, token)
    next unless page_res.is_a?(Net::HTTPSuccess)

    body = JSON.parse(page_res.body)
    merge_test_run_cases_page!(summary, body)
  end

  summary
end

run_id = ARGV[0]
abort 'Usage: fr_test_run_impact_summary.rb <test_run_id>' if run_id.to_s.strip.empty?

token = ENV['FR_TOKEN'].to_s
abort 'FR_TOKEN required' if token.empty?

host = ENV.fetch('FR_API_HOST', 'https://freshworks.freshrelease.com').sub(%r{/+\z}, '')
project = ENV.fetch('FR_PROJECT_KEY', 'FS')

templates = [
  "#{host}/#{project}/test-runs/%<id>s/test_cases?page=%<page>s&per_page=100",
  "#{host}/#{project}/test-runs/%<id>s/test-case-results?page=%<page>s&per_page=100",
  "#{host}/#{project}/test_management/test_runs/%<id>s/test_cases?page=%<page>s&per_page=100"
]

summary = fetch_summary_via_test_run_cases(host, project, run_id, token)
warn "fr_test_run_impact_summary: test_run_cases count=#{summary.size}" if ENV['FR_DEBUG']

templates.each do |tpl|
  break unless summary.empty?
  page = 1
  loop do
    url = format(tpl, id: run_id, page: page)
    res = http_get(url, token)
    unless res.is_a?(Net::HTTPSuccess)
      break if page == 1 && summary.empty?
      break
    end
    list = extract_list(res.body)
    break if (list || []).empty?

    list.each do |entry|
      pair = normalize_entry(entry)
      summary[pair[0]] = pair[1] if pair
    end

    meta = JSON.parse(res.body) rescue {}
    total_pages = meta.dig('meta', 'total_pages') || meta['total_pages']
    break if total_pages.is_a?(Integer) && page >= total_pages
    break if list.size < 100
    page += 1
    break if page > 500
  end
  break unless summary.empty?
end

warn 'fr_test_run_impact_summary: empty summary — check test run has test cases, FR_TOKEN, FR_API_HOST, FR_PROJECT_KEY. Set FR_AUTH_HEADER_PREFIX=token if your API expects Token token=...' if summary.empty?

$stdout.puts JSON.pretty_generate(summary)
exit(summary.empty? ? 2 : 0)
