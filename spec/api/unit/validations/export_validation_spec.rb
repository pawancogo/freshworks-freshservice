# require 'spec_helper'
# RSpec.describe ExportValidation do
#   include(ExportTestHelper)
#   it "valid" do
#     VALID_DATE_FORMATS.each do |date|
#       new_export = ExportValidation.new(:action => "ticket_activities", :created_at => date)
#       expect(true).to(eq(new_export.valid?))
#     end
#   end
#   it "nil" do
#     new_export = ExportValidation.new(:action => "ticket_activities", :created_at => nil)
#     expect(true).to(eq(new_export.valid?))
#   end
#   it "incorrect format" do
#     INVALID_DATE_FORMATS.each do |date|
#       new_export = ExportValidation.new(:action => "ticket_activities", :created_at => date)
#       expect(false).to(eq(new_export.valid?))
#     end
#   end
# end
