# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AccountIterator do

  it 'should allow params of find in batches in account iterator' do
    args = {find_in_batches: { start: 1, finish: 200, batch_size: 100 }}
    log_output = StringIO.new
    ActiveRecord::Base.logger = Logger.new(log_output)
    AccountIterator.each(args) { |account| }
    logged_queries = log_output.string.split("\n")
    sql_query = logged_queries.find { |line| line.include?("SELECT") }
    expect(sql_query).to include("LIMIT 100")
    accounts_query = "`accounts`.`id` >= #{args[:find_in_batches][:start]} AND `accounts`.`id` <= #{args[:find_in_batches][:finish]}"
    expect(sql_query).to include(accounts_query)
  end

  it 'should also allow batch_size if given in params in root level ' do
    args = { batch_size: 500 }
    log_output = StringIO.new
    ActiveRecord::Base.logger = Logger.new(log_output)
    AccountIterator.each(args) { |account| }
    logged_queries = log_output.string.split("\n")
    sql_query = logged_queries.find { |line| line.include?("SELECT") }
    expect(sql_query).to include("LIMIT 500")
  end

  it 'should take default batch_size value 300 if batch_size not passed in params ' do
    log_output = StringIO.new
    ActiveRecord::Base.logger = Logger.new(log_output)
    AccountIterator.each({}) { |account| }
    logged_queries = log_output.string.split("\n")
    sql_query = logged_queries.find { |line| line.include?("SELECT") }
    expect(sql_query).to include("LIMIT 300")
  end

end
