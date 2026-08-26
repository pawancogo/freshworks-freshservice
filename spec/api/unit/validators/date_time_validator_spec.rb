require 'spec_helper'


RSpec.describe DateTimeValidator do
  class DateTimeTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:fr_due_by, :due_by, :due_by_1, :multi_error)
    validates(:multi_error, :data_type => ({ :rules => (Date), :allow_nil => true }))
    validates(:due_by, :fr_due_by, :multi_error, :date_time => ({ :allow_nil => true }))
    validates(:due_by_1, :date_time => ({ :allow_nil => false }))
  end
  it "valid date time" do
    test = DateTimeTestValidation.new
    test.due_by = Time.zone.now.iso8601
    test.fr_due_by = Time.zone.now.iso8601
    test.due_by_1 = Time.zone.now.iso8601
    test.valid?
    expect(test.errors.empty?).to(eq(true))
  end
  it "invalid format" do
    test = DateTimeTestValidation.new
    test.due_by = "test"
    test.fr_due_by = Time.zone.now.iso8601
    test.due_by_1 = nil
    test.valid?
    expect(test.errors.empty?).to(eq(false))
    expect(test.errors.full_messages.include?("Fr due by invalid_date")).to(eq(false))
    expect(test.errors.full_messages).to include(
      "Due by It should be a valid date in the 'combined date and time ISO8601' format",
      "Due by 1 It should be a valid date in the 'combined date and time ISO8601' format"
    )    
  end
  it "attributes multiple error" do
    test = DateTimeTestValidation.new
    test.due_by_1 = Time.zone.now.iso8601
    test.multi_error = "thy"
    expect(test.valid?).to(eq(false))
    expect((test.errors.count == 1)).to(be_truthy)
    expect(test.errors.to_hash).to eq({ multi_error: ['It should be of type Date'] })
  end
  it "valid allow nil" do
    test = DateTimeTestValidation.new
    test.due_by_1 = Time.zone.now.iso8601
    test.due_by = nil
    test.valid?
    expect(test.errors.empty?).to(eq(true))
  end
  it "invalid empty string for allow nil" do
    test = DateTimeTestValidation.new
    test.due_by_1 = Time.zone.now.to_s
    test.due_by = ""
    test.valid?
    expect(test.errors.empty?).to(eq(false))
    expect(test.errors.full_messages).to include(
      "Due by It should be a valid date in the 'combined date and time ISO8601' format",
      "Due by 1 It should be a valid date in the 'combined date and time ISO8601' format"
    )
  end
  it "invalid allow nil" do
    test = DateTimeTestValidation.new
    test.due_by_1 = nil
    test.valid?
    expect(test.errors.empty?).to(eq(false))
    expect(test.errors.full_messages).to(eq(["Due by 1 It should be a valid date in the 'combined date and time ISO8601' format"]))
  end
  class TestFormat < MockTestValidation
    include(ActiveModel::Validations)
    ATTRIBUTES = :attr0, :attr1, :attr2, :attr3, :attr4, :attr5, :attr6, :attr7, :attr8, :attr9, :attr10, :attr11, :attr12, :attr13, :attr14, :attr15, :attr16, :attr17, :attr18, :attr19, :attr20, :attr21, :attr22, :attr23, :attr24, :attr25, :attr26, :attr27, :attr28, :attr29, :attr30, :attr31, :attr32, :attr33, :attr34
    attr_accessor(*ATTRIBUTES, :error_options)
    validates(*ATTRIBUTES, :date_time => true)
  end
  it "invalid format format" do
    date_time_validator = DateTimeValidator.new(:attributes => (TestFormat::ATTRIBUTES))
    test = TestFormat.new
    values = ["2000", "2000-09", "2000-09-30", "2-09-31", "2000-9-31", "2000-09-1", "1992-13-03", "2009-02-29", "2008-02-29", "2009-02-28T", "2009-02-28T03", "2009-02-28T03:00", "2009-02-28T03:50:50", "2009-02-28T03:60:50", "2009-02-28T03:59:60", "2009-02-28T03:59:59+2300", "2009-02-28T03:59:59-2300", "2009-02-28T03:59:59Z", "2009-02-28T03:59:59z", "2009-02-28T03:59:59+2401", "2009-02-28T03:59:59-2401", "2009-02-28T03:59:59-240x", "3rd Feb 2001 04:05:06 PM", "2009-02-28T24:00:00", "2009-02-28T23:00:00-23:59", "2009-02-28T23:00:00-23", "2009-02-28T23:00:00--2359", "2009-02-28T24:00:00++2359", "2009-02-28T24:00:00+2399", "2009-02-28T24:00:00+2400", "2015-280", "2015-W4-3", "20150909", "2015-09-09T0909", "2015-09-09T09:09+0530"]
    values.each_with_index { |value, i| test.send("attr#{i}=", value) }
    expect(test.valid?).to(eq(false))
    errors = ["Attr0 It should be a valid date in the 'combined date and time ISO8601' format", "Attr1 It should be a valid date in the 'combined date and time ISO8601' format", "Attr3 It should be a valid date in the 'combined date and time ISO8601' format", "Attr4 It should be a valid date in the 'combined date and time ISO8601' format", "Attr5 It should be a valid date in the 'combined date and time ISO8601' format", "Attr6 It should be a valid date in the 'combined date and time ISO8601' format", "Attr7 It should be a valid date in the 'combined date and time ISO8601' format", "Attr9 It should be a valid date in the 'combined date and time ISO8601' format", "Attr10 It should be a valid date in the 'combined date and time ISO8601' format", "Attr13 It should be a valid date in the 'combined date and time ISO8601' format", "Attr14 It should be a valid date in the 'combined date and time ISO8601' format", "Attr19 It should be a valid date in the 'combined date and time ISO8601' format", "Attr20 It should be a valid date in the 'combined date and time ISO8601' format", "Attr21 It should be a valid date in the 'combined date and time ISO8601' format", "Attr22 It should be a valid date in the 'combined date and time ISO8601' format", "Attr23 It should be a valid date in the 'combined date and time ISO8601' format", "Attr26 It should be a valid date in the 'combined date and time ISO8601' format", "Attr27 It should be a valid date in the 'combined date and time ISO8601' format", "Attr28 It should be a valid date in the 'combined date and time ISO8601' format", "Attr29 It should be a valid date in the 'combined date and time ISO8601' format", "Attr30 It should be a valid date in the 'combined date and time ISO8601' format", "Attr31 It should be a valid date in the 'combined date and time ISO8601' format", "Attr32 It should be a valid date in the 'combined date and time ISO8601' format", "Attr33 It should be a valid date in the 'combined date and time ISO8601' format"]
    expect(test.errors.full_messages).to(eq(errors))
  end
  it "date comparison with time zones" do
    Time.use_zone('UTC') do
      utc_time = Time.zone.now
      utc_time_string = utc_time.iso8601
      zone_time = (utc_time - 1.second).in_time_zone("Chennai")
      zone_time_string = zone_time.iso8601
      expect((zone_time_string > utc_time_string)).to(be_truthy)
      expect((utc_time > zone_time_string)).to(be_truthy)
      expect((utc_time > zone_time)).to(be_truthy)
    end
  end
  class TestDateFormat < MockTestValidation
    include(ActiveModel::Validations)
    ATTRIBUTES = :attr0, :attr1, :attr2, :attr3, :attr4, :attr5, :attr6, :attr7, :attr8, :attr9, :attr10, :attr11, :attr12, :attr13, :attr14, :attr15, :attr16, :attr17, :attr18, :attr19, :attr20, :attr21, :attr22, :attr23, :attr24, :attr25, :attr26, :attr27, :attr28, :attr29, :attr30, :attr31, :attr32, :attr33, :attr34, :attr35
    attr_accessor(*ATTRIBUTES, :error_options)
    validates(*ATTRIBUTES, :date_time => ({ :only_date => true }))
  end
  it "invalid date format" do
    date_time_validator = DateTimeValidator.new(:attributes => (TestDateFormat::ATTRIBUTES))
    test = TestDateFormat.new
    values = ["2000", "2000-09", "2000-09-30", "2-09-31", "2000-9-31", "2000-09-1", "1992-13-03", "2009-02-29", "2008-02-29", "2009-02-28T", "2009-02-28T03", "2009-02-28T03:00", "2009-02-28T03:50:50", "2009-02-28T03:60:50", "2009-02-28T03:59:60", "2009-02-28T03:59:59+2300", "2009-02-28T03:59:59-2300", "2009-02-28T03:59:59Z", "2009-02-28T03:59:59z", "2009-02-28T03:59:59+2401", "2009-02-28T03:59:59-2401", "2009-02-28T03:59:59-240x", "3rd Feb 2001 04:05:06 PM", "2009-02-28T24:00:00", "2009-02-28T23:00:00-23:59", "2009-02-28T23:00:00-23", "2009-02-28T23:00:00--2359", "2009-02-28T24:00:00++2359", "2009-02-28T24:00:00+2399", "2009-02-28T24:00:00+2400", "2015-280", "2015-W4-3", "20150909", "2015-09-09T0909", "2015-09-09T09:09+0530", "9999-12-31"]
    values.each_with_index { |value, i| test.send("attr#{i}=", value) }
    expect(test.valid?).to(eq(false))
    errors = ["Attr0 It should be a valid date in the 'yyyy-mm-dd' format", "Attr1 It should be a valid date in the 'yyyy-mm-dd' format", "Attr3 It should be a valid date in the 'yyyy-mm-dd' format", "Attr4 It should be a valid date in the 'yyyy-mm-dd' format", "Attr5 It should be a valid date in the 'yyyy-mm-dd' format", "Attr6 It should be a valid date in the 'yyyy-mm-dd' format", "Attr7 It should be a valid date in the 'yyyy-mm-dd' format", "Attr9 It should be a valid date in the 'yyyy-mm-dd' format", "Attr10 It should be a valid date in the 'yyyy-mm-dd' format", "Attr11 It should be a valid date in the 'yyyy-mm-dd' format", "Attr12 It should be a valid date in the 'yyyy-mm-dd' format", "Attr13 It should be a valid date in the 'yyyy-mm-dd' format", "Attr14 It should be a valid date in the 'yyyy-mm-dd' format", "Attr15 It should be a valid date in the 'yyyy-mm-dd' format", "Attr16 It should be a valid date in the 'yyyy-mm-dd' format", "Attr17 It should be a valid date in the 'yyyy-mm-dd' format", "Attr18 It should be a valid date in the 'yyyy-mm-dd' format", "Attr19 It should be a valid date in the 'yyyy-mm-dd' format", "Attr20 It should be a valid date in the 'yyyy-mm-dd' format", "Attr21 It should be a valid date in the 'yyyy-mm-dd' format", "Attr22 It should be a valid date in the 'yyyy-mm-dd' format", "Attr23 It should be a valid date in the 'yyyy-mm-dd' format", "Attr24 It should be a valid date in the 'yyyy-mm-dd' format", "Attr25 It should be a valid date in the 'yyyy-mm-dd' format", "Attr26 It should be a valid date in the 'yyyy-mm-dd' format", "Attr27 It should be a valid date in the 'yyyy-mm-dd' format", "Attr28 It should be a valid date in the 'yyyy-mm-dd' format", "Attr29 It should be a valid date in the 'yyyy-mm-dd' format", "Attr30 It should be a valid date in the 'yyyy-mm-dd' format", "Attr31 It should be a valid date in the 'yyyy-mm-dd' format", "Attr32 It should be a valid date in the 'yyyy-mm-dd' format", "Attr33 It should be a valid date in the 'yyyy-mm-dd' format", "Attr34 It should be a valid date in the 'yyyy-mm-dd' format", "Attr35 It must be before 9999-12-31 and after 0001-01-01"]
    expect(test.errors.full_messages).to(eq(errors))
  end
end
