# frozen_string_literal: true
require 'spec_helper'

describe BulkProcessing::Util do

  context "#BATCH SIZE" do
    it "should return given batch_size" do
      batch_size = 400
      expect(batch_size).to(eq(described_class.find_batch_size(batch_size)))
    end

    it "should return default batch size if the value is more than 500" do
      batch_size = 4000
      expect(described_class::DEFAULT_BATCH_SIZE).to(eq(described_class.find_batch_size(batch_size)))
    end

    it "should return default batch size if the given batch_size is nil" do
      batch_size = nil
      expect(described_class::DEFAULT_BATCH_SIZE).to(eq(described_class.find_batch_size(batch_size)))
    end

    it "should return given batch_size with a string input" do
      batch_size = 400
      expect(batch_size).to(eq(described_class.find_batch_size(batch_size.to_s)))
    end
  end

  context "#find_class_of_relation" do
     it "should return actual_class if it is not nil" do
       actual_class = "String"
       default_class = "Integer"
       expect(actual_class.constantize).to(eq(described_class.find_class_of_relation(actual_class, default_class)))
     end

     it "should return default_class if actual_class is nil" do
       actual_class = nil
       default_class = Integer
       expect(default_class).to(eq(described_class.find_class_of_relation(actual_class, default_class)))
     end

     it "should return default_class in constantize if actual_class is nil for string input" do
       actual_class = nil
       default_class = "Integer"
       expect(default_class.constantize).to(eq(described_class.find_class_of_relation(actual_class, default_class)))
     end
   end

  context "#whitelisted_options" do
    it "should allow only whitelisted_options" do
       options = {exec_method_name: {}, exec_method_relation: {}, select: [], args: {}, with_delay: true, start_id:  1234, random: Faker::Name.name}
       expect(options.except(:random)).to(eq(described_class.get_whitelisted_options(options)))
     end

    it "should return empty hash if the value is empty" do
      expect({}).to(eq(described_class.get_whitelisted_options))
    end
  end

  context "#construct_select_columns" do
    it "should return actual_select if it is not nil" do
       actual_select = %w[account_id name]
       default_select = "table_name.id"
       expect(actual_select).to(eq(described_class.construct_select_columns(actual_select, default_select)))
     end

    it "should return default_select if actual_select is nil" do
      actual_select = nil
      default_select = "table_name.id"
      expect(default_select).to(eq(described_class.construct_select_columns(actual_select, default_select)))
    end
  end

  context "#construct_exec_methods" do
    it "should return exec_method_name if it is not nil" do
       exec_method_name = "to_s"
       class_of_relation = String
       expect({exec_method_name => nil}).to(eq(described_class.construct_exec_methods(exec_method_name, class_of_relation)))
     end

    it "should return nil if exec_method_name is nil" do
      expect(nil).to(eq(described_class.construct_exec_methods(nil, nil)))
    end

    it "should return exec_method_name with params if it is not nil" do
      exec_method_name = "to_s"
      class_of_relation = String
      params = "test"
      expect({exec_method_name => params}).to(eq(described_class.construct_exec_methods(exec_method_name, class_of_relation , params)))
    end

    it "should return empty hash if the exec_method_name is not a part of class_of_relation" do
      exec_method_name = Faker::Name.name
      class_of_relation = String
      params = "test"
      expect({}).to(eq(described_class.construct_exec_methods(exec_method_name, class_of_relation , params)))
    end

    it "should return key value hash if the input is hash" do
      exec_method_name_hash = {"to_s":  "test", "to_i": "test", "sample": Faker::Name.name}
      class_of_relation = String
      expect(exec_method_name_hash.except(:sample)).to(eq(described_class.construct_exec_methods(exec_method_name_hash, class_of_relation , nil)))
    end
  end

  context "#exec_method_relation_exists?" do
    it "should return true if exec_method_relation exists" do
      exec_method_relation = "to_s"
      current_class = String
      expect(true).to(eq(described_class.exec_method_relation_exists?(exec_method_relation, current_class)))
    end

    it "should return false if exec_method_relation does not exists" do
      exec_method_relation = Faker::Name.name
      current_class = Integer
      expect(false).to(eq(described_class.exec_method_relation_exists?(exec_method_relation, current_class)))
    end
  end

end
